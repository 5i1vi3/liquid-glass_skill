// Drives a real WKWebView with real mouse and key events, and photographs its window.
//   swiftc -O webview.swift -o /tmp/webview && /tmp/webview steps.json
// steps.json is a list. Points are page pixels from the top left. "wait" (seconds) can be added to any step.
//   {"do":"size","w":1000,"h":800}                  {"do":"load","url":"file:///...","wait":1}
//   {"do":"click","at":[x,y]}                        "move", "down", "drag" and "up" take "at" too
//   {"do":"key","k":"Down"}                          Up Left Right Enter Escape Tab S-Tab Space Home End, or a letter
//   {"do":"js","name":"events","code":"return 1"}    prints the result; may await
//   {"do":"shot","rect":[x,y,w,h],"to":"a.png"}      the window as shown. "snap" uses takeSnapshot, which gets filters wrong
// Page errors and console output are printed. The window stays off screen. Uses private calls: for testing only.
import AppKit
import WebKit
final class Win: NSWindow { override var canBecomeKey: Bool { true }; override var isKeyWindow: Bool { true }; override var isMainWindow: Bool { true } }
final class D: NSObject, NSApplicationDelegate, WKNavigationDelegate, WKScriptMessageHandler {
  var win: Win!, web: WKWebView!, steps: [[String: Any]] = [], loaded: (() -> Void)?
  func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) { print("console:", m.body) }
  func webView(_ w: WKWebView, didFinish n: WKNavigation!) { loaded?(); loaded = nil }
  func applicationDidFinishLaunching(_ n: Notification) {
    steps = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))) as! [[String: Any]]
    let c = WKWebViewConfiguration()
    c.userContentController.add(self, name: "log")
    c.userContentController.addUserScript(WKUserScript(source: "addEventListener('error',e=>webkit.messageHandlers.log.postMessage('ERR '+e.message+' '+e.lineno));for(const k of ['log','warn','error']){const o=console[k];console[k]=(...a)=>{webkit.messageHandlers.log.postMessage(a.map(String).join(' '));o(...a)}}", injectionTime: .atDocumentStart, forMainFrameOnly: true))
    c.preferences.setValue(true, forKey: "developerExtrasEnabled")
    let r = NSRect(x: 0, y: 0, width: 1000, height: 800)
    win = Win(contentRect: r, styleMask: [.borderless], backing: .buffered, defer: false)
    web = WKWebView(frame: r, configuration: c); web.navigationDelegate = self
    let sel = NSSelectorFromString("_setWindowOcclusionDetectionEnabled:")
    if web.responds(to: sel) { typealias F = @convention(c) (AnyObject, Selector, Bool) -> Void; unsafeBitCast(web.method(for: sel), to: F.self)(web, sel, false) }
    win.contentView = web; win.level = .init(rawValue: -2000); win.setFrameOrigin(NSPoint(x: -3000, y: 0)); win.orderBack(nil)
    win.makeFirstResponder(web); next()
  }
  func after(_ s: Double) { DispatchQueue.main.asyncAfter(deadline: .now() + s) { self.next() } }
  func mouse(_ t: NSEvent.EventType, _ p: [Double]) {
    let e = NSEvent.mouseEvent(with: t, location: NSPoint(x: p[0], y: web.bounds.height - p[1]), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: win.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
    switch t { case .leftMouseDown: web.mouseDown(with: e); case .leftMouseUp: web.mouseUp(with: e); case .leftMouseDragged: web.mouseDragged(with: e); default: let m = NSSelectorFromString("_simulateMouseMove:"); if web.responds(to: m) { web.perform(m, with: e) } else { web.mouseMoved(with: e) } }   // a window in the back gets no plain hover
  }
  func key(_ k: String) {
    let m: [String: (String, UInt16)] = ["Down": ("\u{F701}", 125), "Up": ("\u{F700}", 126), "Left": ("\u{F702}", 123), "Right": ("\u{F703}", 124), "Enter": ("\r", 36), "Escape": ("\u{1b}", 53), "Tab": ("\t", 48), "Space": (" ", 49), "Home": ("\u{F729}", 115), "End": ("\u{F72B}", 119)]
    let shift = k.hasPrefix("S-"), n = shift ? String(k.dropFirst(2)) : k
    let (ch, code) = m[n] ?? (n, 0)
    var f: NSEvent.ModifierFlags = shift ? .shift : []; if ch.unicodeScalars.first!.value >= 0xF700 { f.insert([.function, .numericPad]) }
    for t in [NSEvent.EventType.keyDown, .keyUp] {
      let e = NSEvent.keyEvent(with: t, location: .zero, modifierFlags: f, timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: win.windowNumber, context: nil, characters: shift && n == "Tab" ? "\u{19}" : ch, charactersIgnoringModifiers: shift && n == "Tab" ? "\u{19}" : ch, isARepeat: false, keyCode: code)!
      t == .keyDown ? web.keyDown(with: e) : web.keyUp(with: e)
    }
  }
  func next() {
    guard !steps.isEmpty else { fflush(stdout); exit(0) }
    let s = steps.removeFirst(), k = s["do"] as! String, w = s["wait"] as? Double ?? 0.05
    switch k {
    case "load": loaded = { self.after(w) }; let u = URL(string: s["url"] as! String)!
      if u.isFileURL { web.loadFileURL(u, allowingReadAccessTo: URL(fileURLWithPath: s["root"] as? String ?? "/")) } else { web.load(URLRequest(url: u)) }
    case "size": win.setContentSize(NSSize(width: s["w"] as! Double, height: s["h"] as! Double)); after(w)
    case "wait": after(s["s"] as! Double)
    case "js": web.callAsyncJavaScript(s["code"] as! String, arguments: [:], in: nil, in: .page) { r in
      switch r { case .success(let v): print(s["name"] as? String ?? "js", "→", v); case .failure(let e): print("JSFAIL", (e as NSError).userInfo) }; self.after(w) }
    case "move": mouse(.mouseMoved, s["at"] as! [Double]); after(w)
    case "down": mouse(.leftMouseDown, s["at"] as! [Double]); after(w)
    case "drag": mouse(.leftMouseDragged, s["at"] as! [Double]); after(w)
    case "up": mouse(.leftMouseUp, s["at"] as! [Double]); after(w)
    case "click": let p = s["at"] as! [Double]; mouse(.mouseMoved, p); mouse(.leftMouseDown, p); DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { self.mouse(.leftMouseUp, p); self.after(w) }
    case "key": key(s["k"] as! String); after(w)
    case "snap": let c = WKSnapshotConfiguration(); if let r = s["rect"] as? [Double] { c.rect = NSRect(x: r[0], y: r[1], width: r[2], height: r[3]) }
      web.takeSnapshot(with: c) { i, e in
        if let i, let t = i.tiffRepresentation, let b = NSBitmapImageRep(data: t) { try! b.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: s["to"] as! String)); print("snap", s["to"]!, b.pixelsWide, b.pixelsHigh) } else { print("snapfail", e as Any) }
        self.after(w) }
    case "shot":   // what the window server really shows
      typealias F = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
      let f = unsafeBitCast(dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage"), to: F.self)
      if let i = f(.null, 8, UInt32(win.windowNumber), 1)?.takeRetainedValue() {
        var o = i; if let r = s["rect"] as? [Double] { let z = Double(i.width) / web.bounds.width; o = i.cropping(to: CGRect(x: r[0]*z, y: r[1]*z, width: r[2]*z, height: r[3]*z))! }
        try! NSBitmapImageRep(cgImage: o).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: s["to"] as! String)); print("shot", s["to"]!, o.width, o.height)
      } else { print("shotfail") }; after(w)
    default: print("?", k); after(0) }
  }
}
let app = NSApplication.shared; app.setActivationPolicy(.accessory); let d = D(); app.delegate = d; app.run()
