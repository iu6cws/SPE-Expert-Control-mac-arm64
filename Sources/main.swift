// SPE Expert Control - guscio nativo macOS.
// Apre la porta seriale USB dell'amplificatore e passa i byte all'interfaccia (Resources/index.html),
// dove risiedono protocollo e grafica.
import Cocoa
import WebKit
import Darwin

// costanti ioctl non esportate verso Swift
private let kTIOCEXCL: UInt = 0x2000740d
private let kTIOCMBIS: UInt = 0x8004746c
private let kTIOCMBIC: UInt = 0x8004746b
private let kTIOCM_DTR: Int32 = 0x2
private let kTIOCM_RTS: Int32 = 0x4

final class SerialPort {
    private var fd: Int32 = -1
    private var source: DispatchSourceRead?
    private let queue = DispatchQueue(label: "spe.serial")
    var onData: ((Data) -> Void)?
    var onClosed: ((String) -> Void)?

    static func list() -> [String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: "/dev")) ?? []
        return names
            .filter { $0.hasPrefix("cu.") && !$0.contains("Bluetooth") && !$0.contains("debug-console") }
            .sorted()
            .map { "/dev/" + $0 }
    }

    /// Restituisce nil se riuscito, altrimenti il messaggio di errore.
    func openPort(path: String, baud: Int) -> String? {
        closePort()
        let f = Darwin.open(path, O_RDWR | O_NOCTTY | O_NONBLOCK)
        if f < 0 { return String(cString: strerror(errno)) }
        _ = ioctl(f, kTIOCEXCL)

        var t = termios()
        if tcgetattr(f, &t) != 0 {
            let e = String(cString: strerror(errno)); Darwin.close(f); return e
        }
        cfmakeraw(&t)
        cfsetspeed(&t, speed_t(baud))
        t.c_cflag |= tcflag_t(CS8 | CREAD | CLOCAL)
        t.c_cflag &= ~tcflag_t(PARENB | CSTOPB | CCTS_OFLOW | CRTS_IFLOW | HUPCL)
        withUnsafeMutableBytes(of: &t.c_cc) { p in
            p[Int(VMIN)] = 0
            p[Int(VTIME)] = 0
        }
        if tcsetattr(f, TCSANOW, &t) != 0 {
            let e = String(cString: strerror(errno)); Darwin.close(f); return e
        }
        // le linee DTR/RTS comandano l'accensione: restano basse, si usano solo col tasto ON
        var bits: Int32 = kTIOCM_DTR | kTIOCM_RTS
        _ = ioctl(f, kTIOCMBIC, &bits)
        tcflush(f, TCIOFLUSH)

        fd = f
        let src = DispatchSource.makeReadSource(fileDescriptor: f, queue: queue)
        src.setEventHandler { [weak self] in
            var buf = [UInt8](repeating: 0, count: 4096)
            let n = Darwin.read(f, &buf, buf.count)
            if n > 0 {
                let d = Data(buf[0..<n])
                DispatchQueue.main.async { self?.onData?(d) }
            } else if n == 0 || (errno != EAGAIN && errno != EINTR) {
                DispatchQueue.main.async { self?.lost() }
            }
        }
        src.setCancelHandler { Darwin.close(f) }
        source = src
        src.resume()
        return nil
    }

    private func lost() {
        guard fd >= 0 else { return }
        closePort()
        onClosed?("Porta scollegata")
    }

    func closePort() {
        guard fd >= 0 else { return }
        fd = -1
        source?.cancel()      // il cancel handler chiude il descrittore
        source = nil
    }

    func write(_ data: Data) {
        let f = fd
        guard f >= 0 else { return }
        queue.async {
            data.withUnsafeBytes { raw in
                guard let base = raw.baseAddress else { return }
                var off = 0
                var tries = 0
                while off < raw.count && tries < 50 {
                    let n = Darwin.write(f, base + off, raw.count - off)
                    if n > 0 { off += n } else { tries += 1; usleep(2000) }
                }
            }
        }
    }

    func setLines(dtr: Bool, rts: Bool) {
        guard fd >= 0 else { return }
        var d: Int32 = kTIOCM_DTR
        _ = ioctl(fd, dtr ? kTIOCMBIS : kTIOCMBIC, &d)
        var r: Int32 = kTIOCM_RTS
        _ = ioctl(fd, rts ? kTIOCMBIS : kTIOCMBIC, &r)
    }
}

/// Pagina "Buy me a Coffee" di IU6CWS (offerta volontaria).
private let kofiURL = URL(string: "https://ko-fi.com/iu6cws")!

final class AppDelegate: NSObject, NSApplicationDelegate, WKScriptMessageHandler {
    private var window: NSWindow!
    private var web: WKWebView!
    private let serial = SerialPort()
    // stato dei menu Lingua e Modello: lo comunica l'interfaccia web
    private var lang = Locale.preferredLanguages.first?.hasPrefix("it") == true ? "it" : "en"
    private var model = "auto"
    private var autoTitle = "Auto"
    private var models: [[String]] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()

        let cfg = WKWebViewConfiguration()
        cfg.userContentController.add(self, name: "spe")
        // lingua e modello scelti l'ultima volta
        var prefs: [String: String] = [:]
        if let l = UserDefaults.standard.string(forKey: "lang") { prefs["lang"] = l; lang = l }
        if let m = UserDefaults.standard.string(forKey: "model") { prefs["model"] = m; model = m }
        if let d = try? JSONSerialization.data(withJSONObject: prefs), let s = String(data: d, encoding: .utf8) {
            cfg.userContentController.addUserScript(WKUserScript(source: "window.speInit = \(s);",
                injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        let rect = NSRect(x: 0, y: 0, width: 1260, height: 518)
        web = WKWebView(frame: rect, configuration: cfg)

        window = NSWindow(contentRect: rect,
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.title = "SPE Expert Control"
        window.backgroundColor = .black
        window.contentMinSize = NSSize(width: 760, height: 330)
        window.contentView = web
        window.center()
        window.setFrameAutosaveName("SPEExpertMain")
        window.makeKeyAndOrderFront(nil)

        serial.onData = { [weak self] d in
            self?.emit(["ev": "data", "b64": d.base64EncodedString()])
        }
        serial.onClosed = { [weak self] reason in
            self?.emit(["ev": "closed", "reason": reason])
        }

        if let url = Bundle.main.url(forResource: "index", withExtension: "html") {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        } else {
            web.loadHTMLString("<body style='background:#111;color:#ccc;font:16px sans-serif'>index.html mancante nel bundle</body>", baseURL: nil)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ notification: Notification) { serial.closePort() }

    private func emit(_ obj: [String: Any]) {
        guard let d = try? JSONSerialization.data(withJSONObject: obj),
              let s = String(data: d, encoding: .utf8) else { return }
        web.evaluateJavaScript("window.speNative.emit(\(s))", completionHandler: nil)
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let m = message.body as? [String: Any], let cmd = m["cmd"] as? String else { return }
        switch cmd {
        case "list":
            emit(["ev": "ports", "ports": SerialPort.list()])
        case "open":
            let path = m["path"] as? String ?? ""
            let baud = (m["baud"] as? NSNumber)?.intValue ?? 115200
            if let err = serial.openPort(path: path, baud: baud) {
                emit(["ev": "open", "ok": false, "error": err])
            } else {
                emit(["ev": "open", "ok": true])
            }
        case "ui":
            lang = m["lang"] as? String ?? lang
            model = m["model"] as? String ?? model
            autoTitle = m["auto"] as? String ?? autoTitle
            models = m["models"] as? [[String]] ?? models
            UserDefaults.standard.set(lang, forKey: "lang")
            UserDefaults.standard.set(model, forKey: "model")
            buildMenu()
        case "kofi":
            NSWorkspace.shared.open(kofiURL)
        case "close":
            serial.closePort()
        case "write":
            if let b64 = m["b64"] as? String, let d = Data(base64Encoded: b64) { serial.write(d) }
        case "lines":
            serial.setLines(dtr: (m["dtr"] as? NSNumber)?.boolValue ?? false,
                            rts: (m["rts"] as? NSNumber)?.boolValue ?? false)
        default:
            break
        }
    }

    @objc private func openKofi(_ sender: Any?) { NSWorkspace.shared.open(kofiURL) }

    @objc private func pickLang(_ sender: NSMenuItem) { emit(["ev": "lang", "value": sender.representedObject as? String ?? "en"]) }
    @objc private func pickModel(_ sender: NSMenuItem) { emit(["ev": "model", "value": sender.representedObject as? String ?? "auto"]) }

    private func choiceMenu(_ title: String, _ items: [[String]], current: String, action: Selector) -> NSMenuItem {
        let menu = NSMenu(title: title)
        for it in items where it.count == 2 {
            let mi = NSMenuItem(title: it[1], action: action, keyEquivalent: "")
            mi.target = self
            mi.representedObject = it[0]
            mi.state = it[0] == current ? .on : .off
            menu.addItem(mi)
        }
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = menu
        return item
    }

    private func buildMenu() {
        let en = lang != "it"
        let main = NSMenu()
        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu()
        let coffee = appMenu.addItem(withTitle: "☕ Buy me a Coffee…", action: #selector(openKofi(_:)), keyEquivalent: "")
        coffee.target = self
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: en ? "Hide SPE Expert Control" : "Nascondi SPE Expert Control", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: en ? "Quit SPE Expert Control" : "Esci da SPE Expert Control", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        main.addItem(choiceMenu(en ? "Model" : "Modello", [["auto", autoTitle]] + models,
                                current: model, action: #selector(pickModel(_:))))
        main.addItem(choiceMenu(en ? "Language" : "Lingua", [["it", "Italiano"], ["en", "English"]],
                                current: lang, action: #selector(pickLang(_:))))

        let winItem = NSMenuItem()
        main.addItem(winItem)
        let winMenu = NSMenu(title: en ? "Window" : "Finestra")
        winMenu.addItem(withTitle: en ? "Minimize" : "Contrai", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        winMenu.addItem(withTitle: en ? "Close" : "Chiudi", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        winItem.submenu = winMenu
        NSApp.mainMenu = main
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
