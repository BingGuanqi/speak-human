import AppKit

// Codex owns the stdio connection. No launch agent, login item or listening socket.
signal(SIGPIPE, SIG_IGN)
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let base = Bundle.main.executableURL!.deletingLastPathComponent()
let skill = try String(contentsOf:base.appendingPathComponent("skills/speak-human/SKILL.md"),encoding:.utf8)
let host = NSWorkspace.shared.urlForApplication(withBundleIdentifier:"com.openai.codex")
let cli = [host?.appendingPathComponent("Contents/Resources/codex-cli/bin/codex"),
           host?.appendingPathComponent("Contents/Resources/codex"),
           URL(fileURLWithPath:"/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex"),
           URL(fileURLWithPath:"/Applications/Codex.app/Contents/Resources/codex")]
    .compactMap{$0}.first{FileManager.default.isExecutableFile(atPath:$0.path)}

final class Explanation: NSObject, NSWindowDelegate {
    let panel = NSPanel(contentRect:NSRect(x:0,y:0,width:490,height:250),
                        styleMask:[.titled,.closable,.resizable],backing:.buffered,defer:false)
    let scroll = NSTextView.scrollableTextView()
    var engine:Engine?
    var generation = 0
    override init(){
        super.init()
        panel.title = "说人话 · Codex"
        panel.level = .floating
        panel.collectionBehavior = [.moveToActiveSpace,.fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.minSize = NSSize(width:320,height:150)
        panel.delegate = self
        scroll.frame = panel.contentView!.bounds
        scroll.autoresizingMask = [.width,.height]
        panel.contentView!.addSubview(scroll)
        let text = scroll.documentView as! NSTextView
        text.isEditable = false
        text.font = .systemFont(ofSize:16)
        text.textContainerInset = NSSize(width:16,height:15)
        panel.center()
    }
    func render(_ value:String) {
        let view = scroll.documentView as! NSTextView
        view.string = value
        view.scrollToBeginningOfDocument(nil)
    }
    func show(_ value:String) {
        cancel()
        render(value)
        panel.orderFrontRegardless()
    }
    func cancel(){
        generation += 1
        engine?.stop()
        engine = nil
    }
    func windowWillClose(_ notification:Notification) { cancel(); render("") }
    func explain(_ text:String) {
        guard let cli else { show("未找到 Codex 自带的命令行工具，请检查桌面版安装。"); return }
        guard !text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty, text.utf16.count <= 24000 else {
            show("请选择 1 到 24,000 个字符。"); return
        }
        show("正在用 Codex 解释…")
        let token = generation
        engine = Engine(executable:cli,skill:skill)
        engine?.run(Request(text:text,mode:0,reader:0)) { [weak self] action,value in
            guard let self, self.generation == token else { return }
            self.render(value)
        }
    }
}
let result = Explanation()
var bubble: SelectionBubble?
// One UI owner per user, even when several Codex conversations are active.
let lockURL = FileManager.default.temporaryDirectory.appendingPathComponent("speak-human-codex.lock")
let fd = open(lockURL.path,O_CREAT|O_RDWR|O_NOFOLLOW,0o600)
func acquire() {
    guard bubble == nil, fd >= 0, flock(fd,LOCK_EX|LOCK_NB) == 0 else { return }
    let item = SelectionBubble(submit:result.explain,error:result.show)
    item.startPlugin()
    bubble = item
}
var timer:Timer?
func reply(_ request:[String:Any]) {
    guard let id = request["id"], let method = request["method"] as? String else { return }
    var response:[String:Any] = ["id":id,"jsonrpc":"2.0"]
    switch method {
    case "initialize":
        response["result"] = ["protocolVersion":"2025-06-18","capabilities":["tools":[String:String]()],
                              "serverInfo":["name":"speak-human-selection","version":"0.4.0"]]
        if timer == nil {
            acquire()
            timer = Timer.scheduledTimer(withTimeInterval:2,repeats:true){ _ in acquire() }
        }
    case "resources/list": response["result"] = ["resources":[String]()]
    case "resources/templates/list": response["result"] = ["resourceTemplates":[String]()]
    case "ping": response["result"] = [String:String]()
    case "tools/list":
        response["result"] = ["tools":[["name":"selection_status","description":"查看本机 Codex 划词按钮和辅助功能授权状态，不读取选区。",
            "inputSchema":["type":"object","properties":[String:String](),"additionalProperties":false]]]]
    case "tools/call" where (request["params"] as? [String:Any])?["name"] as? String == "selection_status":
        let status = "monitor=\(bubble?.monitoring == true) owner=\(bubble != nil) accessibility=\(AXIsProcessTrusted()) codex=\(cli != nil)"
        response["result"] = ["content":[["type":"text","text":status]]]
    default: response["error"] = ["code":-32601,"message":"Method not found"]
    }
    if var data = try? JSONSerialization.data(withJSONObject:response) {
        data.append(10)
        FileHandle.standardOutput.write(data)
    }
}
DispatchQueue.global().async {
    while let line = readLine() {
        guard let message = try? JSONSerialization.jsonObject(with:Data(line.utf8)) as? [String:Any] else { continue }
        DispatchQueue.main.sync { reply(message) }
    }
    DispatchQueue.main.async { result.cancel(); app.terminate(nil) }
}
app.run()
