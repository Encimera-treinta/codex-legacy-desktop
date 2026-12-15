import importlib.util
import json
import os
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import threading
import unittest
from unittest.mock import patch

BRIDGE = Path(__file__).resolve().parents[1] / 'Bridge' / 'mcp_bridge.py'
spec = importlib.util.spec_from_file_location('bridge', BRIDGE)
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

class BridgeTests(unittest.TestCase):
    def request(self, method, params=None):
        return m.dispatch({'jsonrpc':'2.0','id':1,'method':method,'params':params or {}})

    def test_handshake(self):
        result = self.request('initialize', {'protocolVersion':'2025-03-26'})['result']
        self.assertEqual(result['protocolVersion'], '2025-03-26')
        self.assertIn('tools', result['capabilities'])

    def test_tools_and_validation(self):
        names = [t['name'] for t in self.request('tools/list')['result']['tools']]
        self.assertEqual(len(names), 11)
        self.assertIn('screenshot', names)
        for bad in ({'x':1001,'y':0}, {'x':True,'y':0}, {'x':0}, {'x':0,'y':0,'extra':1}):
            with self.assertRaises(ValueError): m.validate('click', bad)
        m.validate('click', {'x':500,'y':250,'count':2})

    def test_native_image_round_trip(self):
        with tempfile.TemporaryDirectory() as folder:
            os.chmod(folder,0o700)
            path = os.path.join(folder,'control.sock')
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as server:
                server.bind(path); os.chmod(path,0o600); server.listen(1)
                response = {'content':[{'type':'text','text':'normalized'}, {'type':'image','mimeType':'image/jpeg','data':'/9j/2Q=='}], 'isError':False}
                seen=[]
                def fake():
                    conn,_=server.accept()
                    with conn:
                        with conn.makefile('rb') as f: seen.append(json.loads(f.readline()))
                        conn.sendall((json.dumps(response)+'\n').encode())
                thread=threading.Thread(target=fake,daemon=True); thread.start()
                with patch.object(m,'socket_path',return_value=path):
                    actual=self.request('tools/call',{'name':'screenshot','arguments':{}})['result']
                thread.join(timeout=1)
                self.assertEqual(actual,response)
                self.assertEqual(seen,[{'name':'screenshot','arguments':{}}])

    def test_missing_app_fails_closed(self):
        with patch.object(m,'socket_path',return_value='/nonexistent-legacy/socket'):
            response=self.request('tools/call',{'name':'screenshot'})['result']
        self.assertTrue(response['isError'])

    def test_unsafe_socket_directory_rejected(self):
        with tempfile.TemporaryDirectory() as folder:
            os.chmod(folder,0o755)
            path=os.path.join(folder,'control.sock')
            with socket.socket(socket.AF_UNIX,socket.SOCK_STREAM) as s:
                s.bind(path); os.chmod(path,0o600)
                with patch.object(m,'socket_path',return_value=path):
                    self.assertTrue(self.request('tools/call',{'name':'status'})['result']['isError'])

    def test_notifications_and_invalid_methods(self):
        self.assertIsNone(m.dispatch({'jsonrpc':'2.0','method':'notifications/initialized'}))
        self.assertEqual(self.request('unknown')['error']['code'],-32601)

    def test_stdio_process(self):
        lines=[{'jsonrpc':'2.0','id':1,'method':'initialize','params':{'protocolVersion':'2024-11-05'}}, {'jsonrpc':'2.0','method':'notifications/initialized'}, {'jsonrpc':'2.0','id':2,'method':'tools/list'}]
        proc=subprocess.run([sys.executable,str(BRIDGE)],input='\n'.join(map(json.dumps,lines))+'\n',text=True,capture_output=True,timeout=5,check=True)
        replies=[json.loads(l) for l in proc.stdout.splitlines()]
        self.assertEqual([r['id'] for r in replies],[1,2]); self.assertEqual(proc.stderr,'')

if __name__=='__main__': unittest.main()
