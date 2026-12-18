import AppKit
@main struct LiveSelection {
    static func main() throws {
        let path = NSWorkspace.shared.urlForApplication(withBundleIdentifier:"com.openai.codex")!
            .appendingPathComponent("Contents/Resources/codex-cli/bin/codex")
        let skill = try String(contentsOfFile:"plugins/speak-human/skills/speak-human/SKILL.md",encoding:.utf8)
        let engine = Engine(executable:path,skill:skill)
        engine.run(Request(text:"发布检查全部通过，尚未执行生产部署。现在用户能用了吗？",mode:0,reader:0),limit:90) { event,text in
            if event == "done" || event == "error" {
                print(event,text)
                exit(event == "done" && !text.isEmpty ? 0 : 1)
            }
        }
        withExtendedLifetime(engine) { RunLoop.main.run() }
    }
}
