import AppKit
import Foundation
import ApplicationServices
import Darwin

final class DesktopApp: NSObject, NSApplicationDelegate {
    private let engine = MacControl(), codex = CodexClient()
    private var ipc: LocalIPC?
    private var window: NSWindow!
    private var statusItem: NSStatusItem!
    private var modeLabel = NSTextField(labelWithString: "Desactivado")
    private var permissionLabel = NSTextField(labelWithString: "Permisos")
    private var connectionLabel = NSTextField(labelWithString: "Codex desconectado")
    private var ipcLabel = NSTextField(labelWithString: "MCP iniciando…")
    private var executable = NSTextField(string: "")
    private var directory = NSTextField(string: NSHomeDirectory())
    private var message = NSTextView()
    private var transcript = NSTextView()
    private var activity = NSTextView()
    private var imageView = NSImageView()
    private var sendButton: NSButton!
    private var timer: Timer?
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var floating = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        setupMenu(); setupWindow()
        engine.changed = { [weak self] in self?.refresh() }
        engine.log = { [weak self] text in self?.appendActivity(text) }
        engine.preview = { [weak self] image in self?.imageView.image = image }
        engine.approve = { [weak self] details in self?.approve(details, restoreFocus: true) ?? false }
        codex.onText = { [weak self] text in self?.appendChat(text) }
        codex.onStatus = { [weak self] text in self?.connectionLabel.stringValue = text }
        codex.onBusy = { [weak self] busy in self?.sendButton.isEnabled = !busy }
        codex.onApproval = { [weak self] details in self?.approve(details, restoreFocus: false) ?? false }
        ipc = LocalIPC { [weak self] name, args in self?.engine.handle(name, args) ?? textResult("App cerrada", error:true) }
        do { try ipc?.start(); ipcLabel.stringValue = "MCP local · listo" }
        catch { ipcLabel.stringValue = "MCP: \(error.localizedDescription)" }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.engine.tick() }
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if self?.isStopShortcut(event) == true { DispatchQueue.main.async { self?.stop() } }
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if self?.isStopShortcut(event) == true { self?.stop(); return nil }; return event
        }
        showWindow(); refresh()
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillTerminate(_ notification: Notification) {
        engine.arm(.off); codex.disconnect(); ipc?.stop(); timer?.invalidate()
        if let monitor = globalMonitor { NSEvent.removeMonitor(monitor) }
        if let monitor = localMonitor { NSEvent.removeMonitor(monitor) }
    }
    private func isStopShortcut(_ event: NSEvent) -> Bool {
        event.keyCode == 53 && event.modifierFlags.contains([.command,.shift])
    }
    private func button(_ name: String, _ action: Selector) -> NSButton {
        let b = NSButton(title:name,target:self,action:action); b.bezelStyle = .rounded; return b
    }
    private func label(_ text: String, size: CGFloat = 12, bold: Bool = false) -> NSTextField {
        let label = NSTextField(labelWithString:text); label.font = bold ? .systemFont(ofSize:size,weight:.semibold) : .systemFont(ofSize:size)
        label.lineBreakMode = .byTruncatingTail; return label
    }
    private func stack(_ views: [NSView], vertical: Bool = true, spacing: CGFloat = 8) -> NSStackView {
        let v = NSStackView(views:views); v.orientation = vertical ? .vertical : .horizontal; v.alignment = vertical ? .leading : .centerY; v.spacing = spacing; return v
    }
    private func scroll(_ text: NSTextView, editable: Bool = false) -> NSScrollView {
        let s = NSScrollView(); s.hasVerticalScroller = true; s.borderType = .bezelBorder
        text.isEditable = editable; text.isRichText = false; text.isSelectable = true; text.font = .systemFont(ofSize:13); text.textContainerInset = NSSize(width:8,height:8)
        text.isVerticallyResizable = true; text.isHorizontallyResizable = false; text.autoresizingMask = [.width]
        text.textContainer?.widthTracksTextView = true; text.minSize = .zero; text.maxSize = NSSize(width:CGFloat.greatestFiniteMagnitude,height:CGFloat.greatestFiniteMagnitude)
        s.documentView = text; return s
    }
    private func setupWindow() {
        window = NSWindow(contentRect:NSRect(x:0,y:0,width:1120,height:720), styleMask:[.titled,.closable,.miniaturizable,.resizable], backing:.buffered,defer:false)
        window.title = "Codex Legacy Desktop"; window.minSize = NSSize(width:850,height:620); window.center(); window.isReleasedWhenClosed = false
        let root = NSView(); window.contentView = root
        let title = label("Codex Legacy Desktop",size:23,bold:true)
        let subtitle = label("macOS Big Sur · Intel · Agente local",size:12); subtitle.textColor = .secondaryLabelColor
        let header = stack([title,subtitle],spacing:3)
        executable.stringValue = UserDefaults.standard.string(forKey:"codexExecutable") ?? ["/usr/local/bin/codex", "/usr/local/share/npm/bin/codex", NSHomeDirectory()+"/.local/bin/codex", NSHomeDirectory()+"/.cargo/bin/codex"].first(where: { FileManager.default.isExecutableFile(atPath:$0) }) ?? ""
        executable.placeholderString = "/ruta/absoluta/codex"; directory.stringValue = UserDefaults.standard.string(forKey:"codexDirectory") ?? NSHomeDirectory()
        directory.placeholderString = "Carpeta de trabajo"
        let connect = stack([label("Codex"),executable,button("Conectar",#selector(connectCodex)),button("Desconectar",#selector(disconnectCodex))],vertical:false)
        executable.setContentHuggingPriority(.defaultLow,for:.horizontal)
        let folder = stack([label("Carpeta"),directory,button("Elegir…",#selector(pickFolder)),button("Nuevo chat",#selector(newChat))],vertical:false)
        directory.setContentHuggingPriority(.defaultLow,for:.horizontal)
        let chat = scroll(transcript); let editor = scroll(message,editable:true)
        editor.heightAnchor.constraint(equalToConstant:88).isActive = true
        sendButton = button("Enviar a Codex",#selector(send)); let chatBar = stack([sendButton,button("Detener",#selector(stop)),button("Ocultar ventana",#selector(hideWindow))],vertical:false)
        let chatPanel = stack([label("Conversación",size:15,bold:true),connect,folder,connectionLabel,chat,editor,chatBar])
        for v in [connect,folder,chat,editor] { v.widthAnchor.constraint(equalTo:chatPanel.widthAnchor).isActive = true }
        chat.setContentHuggingPriority(.defaultLow,for:.vertical); chat.setContentCompressionResistancePriority(.defaultLow,for:.vertical)
        imageView.imageScaling = .scaleProportionallyUpOrDown; imageView.imageAlignment = .alignCenter; imageView.wantsLayer = true; imageView.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.10).cgColor
        imageView.heightAnchor.constraint(equalToConstant:180).isActive = true
        let logScroll = scroll(activity); activity.font = .monospacedSystemFont(ofSize:11,weight:.regular)
        let side = stack([label("Control del Mac",size:16,bold:true),ipcLabel,modeLabel,permissionLabel,
                          stack([button("Permiso pantalla",#selector(screenPermission)),button("Accesibilidad",#selector(accessPermission))],vertical:false),
                          stack([button("Observar",#selector(observe)),button("Asistido",#selector(assist))],vertical:false),
                          stack([button("Control 10 min",#selector(armControl)),button("PARAR",#selector(stop))],vertical:false),
                          label("Vista local · bajo demanda",bold:true),imageView,button("Actualizar vista",#selector(preview)),
                          label("Actividad · sin contenido capturado",bold:true),logScroll,button("Ventana flotante",#selector(toggleFloat))])
        side.widthAnchor.constraint(equalToConstant:300).isActive = true
        for v in [imageView,logScroll] { v.widthAnchor.constraint(equalTo:side.widthAnchor).isActive = true }
        logScroll.setContentHuggingPriority(.defaultLow,for:.vertical); logScroll.setContentCompressionResistancePriority(.defaultLow,for:.vertical)
        let body = stack([chatPanel,side],vertical:false,spacing:18); body.alignment = .top
        chatPanel.heightAnchor.constraint(equalTo:body.heightAnchor).isActive = true; side.heightAnchor.constraint(equalTo:body.heightAnchor).isActive = true
        let overall = stack([header,body],spacing:16); overall.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(overall)
        NSLayoutConstraint.activate([overall.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:20),overall.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-20),overall.topAnchor.constraint(equalTo:root.topAnchor,constant:16),overall.bottomAnchor.constraint(equalTo:root.bottomAnchor,constant:-16),body.widthAnchor.constraint(equalTo:overall.widthAnchor)])
        transcript.string = "Bienvenido. Ejecuta Scripts/register-mcp.sh una vez, después conecta Codex. Para usar el CLI externo, abre esta aplicación y habilita un modo. Las capturas son bajo demanda.\n"
        message.string = ""
    }
    private func setupMenu() {
        let menubar = NSMenu(), appItem = NSMenuItem(); menubar.addItem(appItem); let appMenu = NSMenu()
        let quit = NSMenuItem(title:"Salir de Codex Legacy Desktop",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q"); appMenu.addItem(quit); appItem.submenu = appMenu; NSApp.mainMenu = menubar
        statusItem = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        statusItem.button?.title = "Codex · OFF"
        let menu = NSMenu()
        for (name, action) in [("Abrir panel",#selector(showWindow)),("DETENER CONTROL",#selector(stop)),("Salir",#selector(quitApp))] {
            let item = NSMenuItem(title:name,action:action,keyEquivalent:""); item.target = self; menu.addItem(item)
        }
        statusItem.menu = menu
    }
    private func refresh() {
        modeLabel.stringValue = engine.description; permissionLabel.stringValue = engine.permissionStatus()
        statusItem.button?.title = engine.mode == .off ? "Codex · OFF" : (engine.mode == .view ? "Codex · VISTA" : "Codex · ACTIVO")
        modeLabel.textColor = engine.mode == .off ? .secondaryLabelColor : .systemOrange
    }
    private func appendChat(_ text: String) {
        transcript.textStorage?.append(NSAttributedString(string:text,attributes:[.font:NSFont.systemFont(ofSize:13),.foregroundColor:NSColor.labelColor])); transcript.scrollRangeToVisible(NSRange(location:transcript.string.utf16.count,length:0))
    }
    private func appendActivity(_ text: String) {
        let f = DateFormatter(); f.dateFormat = "HH:mm:ss"
        activity.string += "\(f.string(from:Date())) \(text)\n"
        if activity.string.count > 18000 { activity.string = String(activity.string.suffix(12000)) }
        activity.scrollRangeToVisible(NSRange(location:activity.string.utf16.count,length:0))
    }
    private func approve(_ details: String, restoreFocus: Bool) -> Bool {
        let previous = NSWorkspace.shared.frontmostApplication
        let alert = NSAlert(); alert.messageText = "¿Autorizar esta acción?"; alert.informativeText = details; alert.alertStyle = .warning
        alert.addButton(withTitle:"Rechazar"); alert.addButton(withTitle:"Autorizar una vez")
        NSApp.activate(ignoringOtherApps:true)
        let ok = alert.runModal() == .alertSecondButtonReturn
        if restoreFocus, let app = previous, app.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            _ = app.activate(options:[.activateIgnoringOtherApps]); Thread.sleep(forTimeInterval:0.15)
            return ok && NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier
        }
        return ok
    }
    private func askMode(_ mode: MacControl.Mode) {
        let alert = NSAlert(); alert.messageText = "Activar \(mode.rawValue) durante 10 minutos"
        if mode == .view { alert.informativeText = "Codex podrá ver capturas y etiquetas de aplicaciones. Cierra ventanas privadas. Las capturas solicitadas pueden enviarse al servicio de Codex." }
        else if mode == .assisted { alert.informativeText = "Codex podrá observar tu pantalla y solicitar autorización para cada acción. Mantén visible el indicador. Detén desde la barra de menús." }
        else { alert.informativeText = "Codex podrá realizar clics, arrastres y escritura sin confirmar cada acción. No es posible detectar de forma fiable todas las operaciones sensibles. Úsalo solo con una tarea concreta y supervisada; cierra ventanas privadas. Puedes detener desde el menú Codex." }
        alert.addButton(withTitle:"Cancelar"); alert.addButton(withTitle:"Activar")
        if alert.runModal() == .alertSecondButtonReturn { engine.arm(mode); if mode != .view { NSApp.hide(nil) } }
    }
    @objc private func showWindow() { window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps:true) }
    @objc private func hideWindow() { NSApp.hide(nil) }
    @objc private func quitApp() { NSApp.terminate(nil) }
    @objc private func observe() { askMode(.view) }
    @objc private func assist() { askMode(.assisted) }
    @objc private func armControl() { askMode(.control) }
    @objc private func stop() { engine.arm(.off); imageView.image = nil; codex.interrupt(); appendActivity("PARADA · herramientas de Mac bloqueadas") }
    @objc private func screenPermission() { engine.requestScreen(); refresh() }
    @objc private func accessPermission() { engine.requestAccessibility(); refresh() }
    @objc private func preview() {
        do { let (_,data) = try engine.captureImage(); imageView.image = NSImage(data:data); appendActivity("Vista local actualizada") }
        catch { appendActivity(error.localizedDescription) }
    }
    @objc private func toggleFloat() { floating.toggle(); window.level = floating ? .floating : .normal }
    @objc private func connectCodex() {
        do { try codex.connect(executable:executable.stringValue,directory:directory.stringValue); UserDefaults.standard.set(executable.stringValue,forKey:"codexExecutable"); UserDefaults.standard.set(directory.stringValue,forKey:"codexDirectory") }
        catch { connectionLabel.stringValue = error.localizedDescription }
    }
    @objc private func disconnectCodex() { codex.disconnect(); engine.arm(.off); connectionLabel.stringValue = "Codex desconectado" }
    @objc private func pickFolder() { let p = NSOpenPanel(); p.canChooseFiles = false; p.canChooseDirectories = true; p.allowsMultipleSelection = false; if p.runModal() == .OK, let url = p.url { directory.stringValue = url.path } }
    @objc private func newChat() { guard sendButton.isEnabled else { return }; codex.newConversation(); transcript.string = "Nueva conversación.\n" }
    @objc private func send() { let text = message.string; if !text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty { codex.send(text); if !sendButton.isEnabled { message.string = ""; if engine.mode != .off { NSApp.hide(nil) } } } }
}

let app = NSApplication.shared
let delegate = DesktopApp()
app.delegate = delegate
app.run()
