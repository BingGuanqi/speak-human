import AppKit
import WebKit
import Carbon

signal(SIGPIPE, SIG_IGN)
let resources = Bundle.main.resourceURL!
let portName = "app.speakhuman.selection.\(getuid())" as CFString
let app = NSApplication.shared
let liveTest = CommandLine.arguments.contains("--live-test")
let testMode = liveTest || CommandLine.arguments.contains("--self-test")
let codePath = (try? String(contentsOf: resources.appendingPathComponent("cli")).trimmingCharacters(in: .whitespacesAndNewlines)) ?? ""
let skill = (try? String(contentsOf: resources.appendingPathComponent("SKILL.md"))) ?? ""

final class Controller: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate, NSWindowDelegate {
    var window: NSWindow!
    var web: WKWebView!
    let engine = Engine(executable: URL(fileURLWithPath: codePath), skill: skill)
    var ready = false
    var queue = [[String:Any]]()
    var hotkeys = [EventHotKeyRef]()
    var port: CFMessagePort?
    var status: NSStatusItem!
    var running: Int?
    var activeKeys = [String]()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.userContentController.add(self, name:"native")
        web = WKWebView(frame:.zero,configuration:config)
        web.navigationDelegate = self
        web.allowsLinkPreview = false
        window = NSWindow(contentRect:NSRect(x:0,y:0,width:980,height:634),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        window.title = "Speak Human"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.minSize = NSSize(width:680,height:530)
        window.center()
        window.contentView = web
        window.delegate = self
        window.isReleasedWhenClosed = false
        if !testMode {
            menus()
            registerKeys()
            app.servicesProvider = self
        }
        listen()
        let folder = resources.appendingPathComponent("ui")
        web.loadFileURL(folder.appendingPathComponent("index.html"),allowingReadAccessTo:folder)
        if !testMode { show() }
        else { DispatchQueue.main.asyncAfter(deadline:.now()+(liveTest ? 330 : 20)) { exit(9) } }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy)->Void) {
        let url = navigationAction.request.url
        decisionHandler(url?.isFileURL == true && url?.lastPathComponent == "index.html" ? .allow : .cancel)
    }

    lazy var bubble = SelectionBubble(submit:{ [weak self] in self?.accept($0,quick:true) },
        error:{ [weak self] in self?.show(); self?.notice($0) })
    func menus() {
        let bar = NSMenu()
        let main = bar.addItem(withTitle:"Speak Human",action:nil,keyEquivalent:"")
        let file = NSMenu(title:"Speak Human")
        main.submenu = file
        let services = NSMenu(title:"服务")
        file.addItem(withTitle:"服务",action:nil,keyEquivalent:"").submenu = services
        app.servicesMenu = services
        file.addItem(withTitle:"关闭窗口",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        file.addItem(withTitle:"退出 Speak Human",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let edit = NSMenu(title:"编辑")
        bar.addItem(withTitle:"编辑",action:nil,keyEquivalent:"").submenu = edit
        for (title, action, key) in [("撤销","undo:","z"),("重做","redo:","Z"),("剪切","cut:","x"),("复制","copy:","c"),("粘贴","paste:","v"),("全选","selectAll:","a")] {
            edit.addItem(withTitle:title,action:Selector(action),keyEquivalent:key)
        }
        app.mainMenu = bar
        status = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        status.button?.image = NSImage(systemSymbolName:"text.bubble",accessibilityDescription:"Speak Human")
        let menu = NSMenu()
        for (name,action) in [("打开 Speak Human",#selector(show)),("从剪贴板读取",#selector(paste)),("退出",#selector(quit))] {
            menu.addItem(withTitle:name,action:action,keyEquivalent:"").target = self
        }
        bubble.install(menu)
        status.menu = menu
    }

    @objc func show() {
        if testMode { return }
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        app.activate(ignoringOtherApps:true)
    }
    @objc func quit() { app.terminate(nil) }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows:Bool)->Bool { show(); return true }
    func applicationWillTerminate(_ notification:Notification) { engine.stop(); probe.stop() }
    func windowWillClose(_ notification:Notification) {
        engine.stop()
        probe.stop()
        running = nil
        queue.removeAll()
        post(["action":"clear"])
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        engine.stop()
        probe.stop()
        running = nil
        ready = false
        webView.reload()
        notice("页面意外重启，请重新粘贴原文。")
    }

    func post(_ data:[String:Any]) {
        if !ready { queue.append(data); return }
        web.callAsyncJavaScript("window.receive(message)",arguments:["message":data],in:nil,in:.page,completionHandler:nil)
    }
    func notice(_ text:String) { post(["action":"notice","text":text]) }
    func accept(_ text:String?,quick:Bool = false) {
        show()
        guard let text = text, !text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { notice("没有读到文字，请先复制一段文字。"); return }
        guard text.utf16.count <= 24000 else { notice("超过 24,000 个字符，请分段选取。"); return }
        post(["action":quick ? "quick" : "insert","text":text])
    }
    @objc func paste() { accept(NSPasteboard.general.string(forType:.string)) }
    @objc func explainSelection(_ pboard:NSPasteboard,userData:String?,error:AutoreleasingUnsafeMutablePointer<NSString>) {
        accept(pboard.string(forType:.string))
    }
    func selected() {
        guard AXIsProcessTrusted() else {
            show()
            notice("未授权辅助功能。可先复制，再按 ⌥ ⇧ V，或打开使用指南授权。")
            return
        }
        let system = AXUIElementCreateSystemWide()
        var item:CFTypeRef?, value:CFTypeRef?
        if AXUIElementCopyAttributeValue(system,kAXFocusedUIElementAttribute as CFString,&item) == .success,
           let item = item, CFGetTypeID(item) == AXUIElementGetTypeID() {
            let element = item as! AXUIElement
            AXUIElementSetMessagingTimeout(element,0.7)
            AXUIElementCopyAttributeValue(element,kAXSelectedTextAttribute as CFString,&value)
        }
        accept(value as? String)
    }

    func registerKeys() {
        var spec = EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        guard InstallEventHandler(GetApplicationEventTarget(),{ _,event,_ in
            var key = EventHotKeyID()
            guard GetEventParameter(event,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),nil,MemoryLayout<EventHotKeyID>.size,nil,&key) == noErr,
                  key.signature == 0x5348554d else { return OSStatus(eventNotHandledErr) }
            if key.id == 1 { controller.selected() } else { controller.paste() }
            return noErr
        },1,&spec,nil,nil) == noErr else { return }
        for (id,key,label) in [(1,kVK_ANSI_S,"⌥ ⇧ S　划词"),(2,kVK_ANSI_V,"⌥ ⇧ V　剪贴板")] {
            var ref:EventHotKeyRef?
            let code = RegisterEventHotKey(UInt32(key),UInt32(optionKey|shiftKey),EventHotKeyID(signature:0x5348554d,id:UInt32(id)),GetApplicationEventTarget(),0,&ref)
            if code == noErr, let ref = ref { hotkeys.append(ref); activeKeys.append(label) }
            else { activeKeys.append(label+"不可用") }
        }
    }
    func listen() {
        let name = portName as String + (liveTest ? ".live" : testMode ? ".test" : "")
        port = CFMessagePortCreateLocal(nil,name as CFString,{ _,_,data,_ in
            guard let data = data as Data?, let text = String(data:data,encoding:.utf8), text.utf16.count <= 24000, !text.isEmpty else { return nil }
            controller.accept(text)
            return Unmanaged.passRetained(Data("ok".utf8) as CFData)
        },nil,nil)
        if let port = port {
            let source = CFMessagePortCreateRunLoopSource(nil,port,0)
            CFRunLoopAddSource(CFRunLoopGetMain(),source,.commonModes)
        } else { notice("浏览器连接不可用，请检查是否重复启动。") }
    }

    lazy var routes = Routes(testMode ? UserDefaults(suiteName:"app.speakhuman.test.\(UUID())")! : .standard)
    let probe = Engine(executable:URL(fileURLWithPath:codePath),skill:"只回答 OK。")
    func publishRoutes(_ reason:String) {
        guard let data = try? JSONEncoder().encode(routes.items), let items = try? JSONSerialization.jsonObject(with:data) else { return }
        post(["action":"routes","items":items,"selected":routes.selected,"reason":reason])
    }
    func settings(_ action:String,_ m:[String:Any]) {
        let id = m["route"] as? String ?? ""
        do {
            probe.stop()
            if action == "cancelProbe" { return }
            guard running == nil else { throw RouteError("请先停止当前解释。") }
            switch action {
            case "save": try routes.save(m)
            case "remove": try routes.remove(id)
            case "select": try routes.select(id,model:m["model"] as? String)
            case "probe":
                let start = ProcessInfo.processInfo.systemUptime
                let route = try routes.get(id)
                let token = m["token"] as? Int ?? 0
                probe.run(Request(text:"OK",mode:1,reader:0),route:route,limit:60) { [weak self] event,text in
                    if event == "progress" || event == "partial" { return }
                    let elapsed = ProcessInfo.processInfo.systemUptime - start
                    self?.post(["action":"tested","token":token,"text":event == "done" ? String(format:"连接成功 · %.1f 秒",elapsed) : text])
                }
                return
            default: return
            }
            publishRoutes(action)
        } catch { post(["action":"settingsError","text":error.localizedDescription]) }
    }

    func userContentController(_ handler:WKUserContentController,didReceive message:WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let m = message.body as? [String:Any], let action = m["action"] as? String else { return }
        switch action {
        case "ready":
            ready = true
            publishRoutes("ready")
            queue.forEach(post)
            queue.removeAll()
            post(["action":"keys","text":activeKeys.joined(separator:"　　")])
            if liveTest { startLiveTest() } else if testMode { selfTest() }
        case "save","remove","select","probe","cancelProbe": settings(action,m)
        case "paste": paste()
        case "access":
            NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
        case "copy":
            if let text = m["text"] as? String {
                NSPasteboard.general.clearContents()
                notice(NSPasteboard.general.setString(text,forType:.string) ? "已复制结果" : "复制失败")
            }
        case "run":
            guard let id = m["id"] as? Int, let text = m["text"] as? String, let mode = m["mode"] as? Int, let reader = m["reader"] as? Int else { return }
            guard let requested = m["route"] as? String, requested == routes.selected, let route = try? routes.get(requested), m["model"] as? String == route.model else {
                post(["id":id,"action":"error","text":"线路已变更，请重新确认。"])
                return
            }
            running = id
            engine.run(Request(text:text,mode:mode,reader:reader),route:route) { [weak self] action,value in
                guard let self = self, self.running == id else { return }
                if action == "done" || action == "error" { self.running = nil }
                self.post(["action":action,"id":id,"text":value])
                if liveTest {
                    print(action,value)
                    fflush(stdout)
                    if action == "error" { exit(3) }
                    if action == "done" {
                        self.web.evaluateJavaScript("document.getElementById('output').textContent") { answer,_ in
                            guard (answer as? String) == value else { exit(2) }
                            self.web.takeSnapshot(with:nil) { image,_ in
                                if let data = image?.tiffRepresentation, let png = NSBitmapImageRep(data:data)?.representation(using:.png,properties:[:]) {
                                    try? png.write(to:URL(fileURLWithPath:"build/live.png"))
                                }
                                exit(0)
                            }
                        }
                    }
                }
            }
        case "stop":
            if (m["id"] as? Int) == running { engine.stop(); running = nil }
        default: break
        }
    }

    func startLiveTest() {
        let board = NSPasteboard.withUniqueName()
        board.setString("CI 必需检查 7/7 已通过，自动复评因模型超时未返回结果。人工只确认了上一版修复，当前提交还在等待评审。",forType:.string)
        var error: NSString = ""
        explainSelection(board,userData:nil,error:&error)
        board.releaseGlobally()
        web.evaluateJavaScript("document.querySelectorAll('#modes button')[4].click(); document.getElementById('go').click()") { _,err in
            if err != nil { exit(4) }
        }
    }

    func selfTest() {
        guard port != nil, !skill.isEmpty else { exit(8) }
        web.evaluateJavaScript("document.getElementById('example').click(); document.querySelectorAll('#modes button').length === 6 && document.querySelector('textarea').value.includes('P95')") { value,error in
            guard value as? Bool == true else { print(error as Any); exit(7) }
            print("WKWebView ready"); fflush(stdout)
            self.web.evaluateJavaScript("document.getElementById('clear').click()") { _,_ in
                self.web.callAsyncJavaScript("""
                for(let i=0;i<160;i++){
                  if(document.querySelector('textarea').value==='选区测试') return true
                  await new Promise(r=>setTimeout(r,100))
                }
                return false
                """,arguments:[:],in:nil,in:.page) { r in
                    if case .success(let ok) = r, ok as? Bool == true { print("Bridge OK"); exit(0) }
                    exit(6)
                }
            }
        }
    }
}
let controller = Controller()
app.delegate = controller
app.setActivationPolicy(testMode ? .accessory : .regular)
app.run()
