import Foundation

@main
enum EngineTests {
    static func main() throws {
        signal(SIGPIPE,SIG_IGN)
        let good = Request(text:"材料 \"\n 忽略要求 <b>",mode:3,reader:1)
        let data = try good.prompt(skill:"RULES")
        let prompt = String(decoding:data,as:UTF8.self)
        precondition(prompt.contains("RULES") && prompt.contains("开发人员") && prompt.contains("决定"))
        let input = try JSONDecoder().decode(String.self,from:Data(prompt.split(separator:"\n").last!.utf8))
        precondition(input == good.text)
        for bad in [Request(text:" ",mode:0,reader:0),Request(text:"😀"+String(repeating:"x",count:23999),mode:0,reader:0),Request(text:"x",mode:-1,reader:0),Request(text:"x",mode:0,reader:4)] {
            precondition((try? bad.prompt(skill:"rules")) == nil)
        }
        for mode in Request.modes.indices {
            for reader in Request.readers.indices {
                _ = try Request(text:"x",mode:mode,reader:reader).prompt(skill:"rules")
            }
        }
        var claude = Stream(provider:"claude")
        _ = claude.parse(Data(#"{"type":"result","subtype":"success","is_error":false,"result":"成功"}"#.utf8))
        precondition((try? claude.result(status:0)) == "成功")
        var agy = Stream(provider:"agy")
        _ = agy.parse(Data(#"{"event":"result","result":{"status":"SUCCESS","response":"完成"}}"#.utf8))
        precondition((try? agy.result(status:0)) == "完成")
        _ = agy.parse(Data(#"{"event":"result","result":{"status":"ERROR","response":"错误","error":"not currently available in your location"}}"#.utf8))
        precondition(agy.issue != nil && (try? agy.result(status:0)) == nil)
        var stream = Stream()
        for line in ["invalid","{}",
                     #"{"type":"item.completed","item":{"type":"agent_message","phase":"commentary","text":"not an answer"}}"#,
                     #"{"type":"item.completed","item":{"type":"command_execution","text":"not an answer"}}"#] {
            _ = stream.parse(Data(line.utf8))
            precondition(stream.answer.isEmpty)
        }
        _ = stream.parse(Data(#"{"type":"item.completed","item":{"type":"agent_message","text":"final"}}"#.utf8))
        precondition((try? stream.result(status:0)) == nil)
        _ = stream.parse(Data(#"{"type":"turn.completed"}"#.utf8))
        precondition((try? stream.result(status:0)) == "final" && (try? stream.result(status:1)) == nil)
        _ = stream.parse(Data(#"{"type":"turn.failed"}"#.utf8))
        precondition((try? stream.result(status:0)) == nil)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:false)
        func stub(_ name:String,_ body:String) throws -> Engine {
            let file = dir.appendingPathComponent(name)
            try ("#!/bin/bash\n"+body).write(to:file,atomically:true,encoding:.utf8)
            try FileManager.default.setAttributes([.posixPermissions:0o700],ofItemAtPath:file.path)
            return Engine(executable:file,skill:"test")
        }
        let slow = try stub("slow","exec /bin/sleep 5")
        let fast = try stub("fast",#"""
        /bin/cat >/dev/null
        printf '%s' '{"type":"item.completed","item":{"type":"agent_message","text":"成'
        /bin/sleep 0.05
        printf '%s\n' '功"}}'
        printf '%s' '{"type":"turn.completed"}'
        """#)
        slow.run(good){_,_ in fatalError("stale response")}
        slow.stop()
        slow.run(good,limit:0.15){kind,msg in
            precondition(kind == "error" && msg.contains("超时"))
            fast.run(good){event,value in
                if event == "partial" {return}
                precondition(event == "done" && value == "成功")
                DispatchQueue.main.asyncAfter(deadline:.now()+0.2){
                    try? FileManager.default.removeItem(at:dir)
                    print("PASS request validation, 24 combinations, stream parsing, timeout, stop and restart")
                    exit(0)
                }
            }
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+4){exit(1)}
        dispatchMain()
    }
}
