import Foundation
import Darwin

typealias JSON = [String: Any]
func textResult(_ text: String, error: Bool = false) -> JSON {
    return ["content": [["type": "text", "text": text]], "isError": error]
}
struct LocalError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { return message }
}

// One owner, private directory, same-user peer verification. No TCP listener.
final class LocalIPC {
    private let directory = "/tmp/codex-legacy-\(getuid())"
    private var listener: Int32 = -1
    private var lockFD: Int32 = -1
    private let queue = DispatchQueue(label: "legacy.ipc")
    private var socketPath: String { directory + "/control.sock" }
    private let handler: (String, JSON) -> JSON
    init(handler: @escaping (String, JSON) -> JSON) { self.handler = handler }

    func start() throws {
        if mkdir(directory, 0o700) != 0 && errno != EEXIST { throw LocalError("No se pudo crear IPC: \(errno)") }
        var info = stat()
        guard lstat(directory, &info) == 0, (info.st_mode & mode_t(S_IFMT)) == mode_t(S_IFDIR),
              info.st_uid == getuid(), (info.st_mode & 0o077) == 0 else { throw LocalError("Directorio IPC inseguro") }
        lockFD = open(directory + "/owner.lock", O_CREAT | O_RDWR | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard lockFD >= 0 else { throw LocalError("No se pudo abrir el lock IPC") }
        guard flock(lockFD, LOCK_EX | LOCK_NB) == 0 else {
            close(lockFD); lockFD = -1; throw LocalError("La aplicación ya está abierta")
        }
        if lstat(socketPath, &info) == 0 {
            guard (info.st_mode & mode_t(S_IFMT)) == mode_t(S_IFSOCK), info.st_uid == getuid() else { throw LocalError("Endpoint IPC inesperado") }
            unlink(socketPath)
        }
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw LocalError("No se pudo crear socket") }
        _ = fcntl(fd, F_SETFD, FD_CLOEXEC)
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
        let bytes = Array(socketPath.utf8CString)
        guard bytes.count <= MemoryLayout.size(ofValue: address.sun_path) else { close(fd); throw LocalError("Ruta IPC demasiado larga") }
        withUnsafeMutableBytes(of: &address.sun_path) { destination in
            for i in 0..<bytes.count { destination[i] = UInt8(bitPattern: bytes[i]) }
        }
        let result = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard result == 0, chmod(socketPath, 0o600) == 0, listen(fd, 4) == 0 else {
            close(fd); unlink(socketPath); throw LocalError("No se pudo iniciar el socket: \(errno)")
        }
        listener = fd
        queue.async { [weak self] in self?.acceptLoop(fd) }
    }

    func stop() {
        if listener >= 0 { shutdown(listener, SHUT_RDWR); close(listener); listener = -1; unlink(socketPath) }
        if lockFD >= 0 { close(lockFD); lockFD = -1 }
    }

    private func acceptLoop(_ fd: Int32) {
        while true {
            let client = accept(fd, nil, nil)
            if client < 0 { if errno == EINTR { continue }; return }
            _ = fcntl(client, F_SETFD, FD_CLOEXEC)
            serve(client)
            close(client)
        }
    }
    private func serve(_ fd: Int32) {
        var uid: uid_t = 0; var gid: gid_t = 0
        guard getpeereid(fd, &uid, &gid) == 0, uid == getuid() else { return }
        var one: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout<Int32>.size))
        var timeout = timeval(tv_sec: 5, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        var buffer = [UInt8](repeating: 0, count: 4096)
        var data = Data(); let limit = 65536
        while data.count < limit {
            let count = buffer.withUnsafeMutableBytes { read(fd, $0.baseAddress, $0.count) }
            if count <= 0 { return }
            data.append(contentsOf: buffer.prefix(count))
            if let end = data.firstIndex(of: 10) {
                data = Data(data.prefix(upTo: end)); break
            }
        }
        guard data.count < limit, let object = try? JSONSerialization.jsonObject(with: data),
              let request = object as? JSON, let name = request["name"] as? String,
              let args = request["arguments"] as? JSON else { return }
        let result = DispatchQueue.main.sync { handler(name, args) }
        guard var output = try? JSONSerialization.data(withJSONObject: result) else { return }
        output.append(10)
        output.withUnsafeBytes { bytes in
            guard let base = bytes.baseAddress else { return }
            var offset = 0
            while offset < bytes.count {
                let n = write(fd, base.advanced(by: offset), bytes.count - offset)
                if n <= 0 { break }; offset += n
            }
        }
    }
}
