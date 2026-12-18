import Foundation
@main enum RouteTests {
    static func main() throws {
        let suite = "app.speakhuman.tests."+UUID().uuidString
        let db = UserDefaults(suiteName:suite)!
        defer { db.removePersistentDomain(forName:suite) }
        let routes = Routes(db)
        precondition(routes.items.map(\.id) == ["codex","claude","agy"])
        try routes.save(["route":"claude","kind":"claude","model":"sonnet, opus"])
        try routes.select("claude",model:"opus")
        let saved = try Routes(db).get("claude")
        precondition(saved.args == ["--model","opus"] && saved.choices == ["sonnet","opus"])
        precondition((try? routes.select("claude",model:"injected")) == nil)
        precondition((try? routes.save(["route":"agy","kind":"claude"])) == nil)
        precondition((try? routes.save(["route":"agy","kind":"agy","model":"--help"])) == nil)
        let base = CommandLine.arguments[1]
        if CommandLine.arguments.contains("--test-keychain") {
            let id = UUID().uuidString
            let route = Route(id:id,keyed:true)
            defer { try? Vault.write(id,key:"") }
            try Vault.write(id,key:"synthetic-test")
            let read = try Vault.read(route)
            precondition(read == "synthetic-test")
            try Vault.write(id,key:"")
            precondition((try? Vault.read(route)) == nil)
            print("PASS temporary keychain item")
        }
        let entry:[String:Any] = ["route":"new","kind":"chat","model":"my-model","name":"本机","url":base+"/v1"]
        try routes.save(entry)
        let id = routes.selected
        let chat = try Routes(db).get(id)
        let request = try chat.request("hello",key:"unit-test")
        precondition(request.url!.absoluteString == base+"/v1/chat/completions")
        precondition(request.value(forHTTPHeaderField:"Authorization") == "Bearer unit-test")
        for invalid in ["http://example.org/v1","https://key@example.org","https://x?token=demo","file:///tmp/a",""] {
            var route = chat
            route.url = invalid
            precondition((try? route.endpoint()) == nil)
        }
        try routes.save(["route":"codex","kind":"auto","model":"unit"])
        let cli = try routes.get("codex")
        precondition(cli.args == ["--model","unit"])
        try routes.select(id)
        try routes.remove(id)
        precondition(Routes(db).selected == "codex")
        var responses = chat
        responses.kind = "responses"
        responses.url += "/responses"
        let url = try responses.endpoint()
        precondition(url.absoluteString == base+"/v1/responses")
        var cases = [(chat,"done","你好"),(responses,"done","你好")]
        for path in ["plain","unauthorized","redirect","broken","truncated","slow","cancel"] {
            var route = chat
            route.url = base+"/"+path
            route.stream = path != "plain"
            cases.append((route,path=="plain" ? "done":"error",["plain":"正常","unauthorized":"401","redirect":"302","slow":"超时","cancel":"正常"][path] ?? ""))
        }
        let engine = Engine(executable:URL(fileURLWithPath:"/unused"),skill:"RULE")
        let input = Request(text:"测试",mode:0,reader:0)
        var i = 0
        func next() {
            if i == cases.count {
                db.removePersistentDomain(forName:suite)
                print("PASS routes, protocols, incremental chunks, failures, redirect refusal, timeout, cancel")
                exit(0)
            }
            let (route,event,expected) = cases[i]
            var partial = false
            if route.url.hasSuffix("/cancel") {
                engine.run(input,route:route){_,_ in fatalError("stale")}
                engine.stop()
                i += 1
                next()
                return
            }
            engine.run(input,route:route,limit:0.35){ action,value in
                if action == "partial" { partial = true; return }
                precondition(action == event && (expected.isEmpty || value.contains(expected)), "case \(i) \(action) \(value)")
                if i < 2 { precondition(partial) }
                i += 1
                next()
            }
        }
        next()
        DispatchQueue.main.asyncAfter(deadline:.now()+10){exit(2)}
        dispatchMain()
    }
}
