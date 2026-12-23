import Cocoa
import WebKit

let port = 8765
let projectDir: String = {
    let exe = Bundle.main.bundlePath
    if let s = try? String(contentsOfFile: exe + "/Contents/Resources/projectdir.txt", encoding: .utf8) {
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    return FileManager.default.currentDirectoryPath
}()

final class AppDelegate: NSObject, NSApplicationDelegate, WKUIDelegate, WKNavigationDelegate, WKDownloadDelegate {
    var window: NSWindow!
    var web: WKWebView!
    var server: Process?
    let url = URL(string: "http://localhost:\(port)/")!

    func applicationDidFinishLaunching(_ n: Notification) {
        buildMenu()
        let cfg = WKWebViewConfiguration()
        web = WKWebView(frame: .zero, configuration: cfg)
        web.uiDelegate = self; web.navigationDelegate = self
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1500, height: 920),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.title = "論文コメントエディタ"
        window.contentView = web
        window.center(); window.setFrameAutosaveName("main")
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        web.loadHTMLString("<body style='font-family:-apple-system;color:#888;display:flex;height:100vh;align-items:center;justify-content:center'>起動中…</body>", baseURL: nil)
        startServerIfNeeded { [weak self] in
            guard let self = self else { return }
            self.web.load(URLRequest(url: self.url))
        }
    }

    func ping() -> Bool {
        var ok = false
        let sem = DispatchSemaphore(value: 0)
        var req = URLRequest(url: url.appendingPathComponent("ping")); req.timeoutInterval = 0.5
        URLSession.shared.dataTask(with: req) { d, _, _ in
            ok = (d.flatMap { String(data: $0, encoding: .utf8) } == "ok"); sem.signal()
        }.resume()
        sem.wait(); return ok
    }

    func startServerIfNeeded(_ done: @escaping () -> Void) {
        DispatchQueue.global().async {
            if !self.ping() {
                let p = Process()
                let py = ["/opt/homebrew/bin/python3", "/usr/local/bin/python3", "/usr/bin/python3"]
                    .first { FileManager.default.isExecutableFile(atPath: $0) } ?? "/usr/bin/python3"
                p.executableURL = URL(fileURLWithPath: py)
                p.arguments = [projectDir + "/serve.py"]
                p.currentDirectoryURL = URL(fileURLWithPath: projectDir)
                var env = ProcessInfo.processInfo.environment
                env["NOBROWSER"] = "1"; env["PORT"] = String(port)
                env["PATH"] = (env["PATH"] ?? "") + ":/opt/homebrew/bin:/usr/local/bin:" + NSHomeDirectory() + "/.local/bin"
                p.environment = env
                p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
                do { try p.run(); self.server = p } catch {
                    DispatchQueue.main.async { self.alert("サーバーを起動できません: \(error)") }; return
                }
            }
            for _ in 0..<50 { if self.ping() { break }; Thread.sleep(forTimeInterval: 0.2) }
            DispatchQueue.main.async(execute: done)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ n: Notification) { server?.terminate() }

    func alert(_ msg: String) { let a = NSAlert(); a.messageText = msg; a.runModal() }

    // JS alert/confirm
    func webView(_ w: WKWebView, runJavaScriptAlertPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo, completionHandler c: @escaping () -> Void) { alert(m); c() }
    func webView(_ w: WKWebView, runJavaScriptConfirmPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo, completionHandler c: @escaping (Bool) -> Void) {
        let a = NSAlert(); a.messageText = m; a.addButton(withTitle: "OK"); a.addButton(withTitle: "キャンセル"); c(a.runModal() == .alertFirstButtonReturn)
    }
    // <input type=file>
    func webView(_ w: WKWebView, runOpenPanelWith p: WKOpenPanelParameters, initiatedByFrame f: WKFrameInfo, completionHandler c: @escaping ([URL]?) -> Void) {
        let o = NSOpenPanel(); o.allowsMultipleSelection = p.allowsMultipleSelection
        o.begin { r in c(r == .OK ? o.urls : nil) }
    }
    // ダウンロード（.md保存）
    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(a.shouldPerformDownload ? .download : .allow)
    }
    func webView(_ w: WKWebView, navigationAction a: WKNavigationAction, didBecome d: WKDownload) { d.delegate = self }
    func download(_ d: WKDownload, decideDestinationUsing r: URLResponse, suggestedFilename s: String, completionHandler c: @escaping (URL?) -> Void) {
        let sp = NSSavePanel(); sp.nameFieldStringValue = s
        sp.begin { res in c(res == .OK ? sp.url : nil) }
    }

    func buildMenu() {
        let main = NSMenu()
        func add(_ title: String, _ items: [(String, Selector, String)]) {
            let it = NSMenuItem(); main.addItem(it)
            let m = NSMenu(title: title); it.submenu = m
            for (t, s, k) in items { m.addItem(withTitle: t, action: s, keyEquivalent: k) }
        }
        add("App", [("終了", #selector(NSApplication.terminate(_:)), "q")])
        add("編集", [("取り消す", Selector(("undo:")), "z"), ("やり直す", Selector(("redo:")), "Z"),
                    ("カット", #selector(NSText.cut(_:)), "x"), ("コピー", #selector(NSText.copy(_:)), "c"),
                    ("ペースト", #selector(NSText.paste(_:)), "v"), ("すべてを選択", #selector(NSText.selectAll(_:)), "a")])
        NSApp.mainMenu = main
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
