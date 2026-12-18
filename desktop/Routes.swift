import Foundation
import Security

struct RouteError: LocalizedError {
    let message: String
    init(_ message:String) { self.message = message }
    var errorDescription: String? { message }
}

struct Route: Codable {
    var id = "codex"
    var name = "Codex"
    var model = ""
    var url = ""
    var kind = "https"
    var stream = true
    var keyed = false

    // Optional so existing v0.2 routes and their Keychain IDs decode unchanged.
    var models: [String]?
    var custom: Bool { !["codex","claude","agy"].contains(id) }
    var choices: [String] { models ?? [model] }
    static let builtins = [Route(),Route(id:"claude",name:"Claude Code",kind:"claude"),Route(id:"agy",name:"AGY",kind:"agy")]
    var args: [String] {
        var args = model.isEmpty ? [] : ["--model",model]
        if kind == "https" {
            args += ["-c","model_provider=\"sh_https\"","-c","model_providers.sh_https={name=\"OpenAI\",wire_api=\"responses\",requires_openai_auth=true,supports_websockets=false}"]
        }
        return args
    }

    func endpoint() throws -> URL {
        guard let c = URLComponents(string:url), let host = c.host, !host.isEmpty,
              c.user == nil, c.password == nil, c.query == nil, c.fragment == nil,
              c.scheme == "https" || (c.scheme == "http" && ["localhost","127.0.0.1","[::1]","::1"].contains(host)),
              let base = c.url else { throw RouteError("请填写 HTTPS 地址或本机 HTTP 地址，不要包含凭据、查询参数或片段。") }
        let path = kind == "responses" ? "responses" : "chat/completions"
        let trimmed = base.path.trimmingCharacters(in:CharacterSet(charactersIn:"/"))
        if trimmed == path || trimmed.hasSuffix("/"+path) { return base }
        return base.appendingPathComponent(path)
    }

    func request(_ prompt:String, key:String) throws -> URLRequest {
        var req = URLRequest(url:try endpoint(),timeoutInterval:90)
        req.httpMethod = "POST"
        req.setValue("application/json",forHTTPHeaderField:"Content-Type")
        if !key.isEmpty { req.setValue("Bearer "+key,forHTTPHeaderField:"Authorization") }
        var body:[String:Any] = ["model":model,"stream":stream]
        if kind == "responses" { body["input"] = prompt }
        else { body["messages"] = [["role":"user","content":prompt]] }
        req.httpBody = try JSONSerialization.data(withJSONObject:body)
        return req
    }
}

enum Vault {
    static func query(_ id:String) -> [String:Any] {
        [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:"app.speakhuman.route",
         kSecAttrAccount as String:id]
    }
    static func read(_ route:Route) throws -> String {
        if !route.keyed { return "" }
        var q = query(route.id)
        q[kSecReturnData as String] = true
        var data:CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary,&data) == errSecSuccess,
              let bytes = data as? Data, let key = String(data:bytes,encoding:.utf8) else {
            throw RouteError("无法读取钥匙串，请重新输入密钥。")
        }
        return key
    }
    static func write(_ id:String, key:String) throws {
        var q = query(id)
        let status: OSStatus
        if key.isEmpty {
            status = SecItemDelete(q as CFDictionary)
            if status == errSecItemNotFound { return }
        } else {
            let value = [kSecValueData as String:Data(key.utf8)]
            let updated = SecItemUpdate(q as CFDictionary,value as CFDictionary)
            if updated == errSecItemNotFound {
                q[kSecValueData as String] = Data(key.utf8)
                status = SecItemAdd(q as CFDictionary,nil)
            } else { status = updated }
        }
        if status != errSecSuccess { throw RouteError("钥匙串写入失败，设置未保存。") }
    }
}

final class Routes {
    let defaults:UserDefaults
    var items:[Route]
    var selected:String
    init(_ defaults:UserDefaults = .standard) {
        self.defaults = defaults
        items = (try? JSONDecoder().decode([Route].self,from:defaults.data(forKey:"routes") ?? Data())) ?? [Route()]
        for r in Route.builtins where !items.contains(where:{$0.id == r.id}) { items.append(r) }
        let stored = defaults.string(forKey:"route") ?? "codex"
        selected = items.contains(where:{$0.id == stored}) ? stored : "codex"
    }
    func get(_ id:String) throws -> Route {
        guard let route = items.first(where:{$0.id == id}) else { throw RouteError("找不到线路，请重新选择。") }
        return route
    }
    func save(_ m:[String:Any]) throws {
        func field(_ k:String) -> String { (m[k] as? String ?? "").trimmingCharacters(in:.whitespacesAndNewlines) }
        let id = field("route")
        let old = id == "new" ? Route(id:UUID().uuidString) : try get(id)
        var r = old
        let list = field("model").components(separatedBy:CharacterSet(charactersIn:",，\n")).map {
            $0.trimmingCharacters(in:.whitespacesAndNewlines)
        }.filter{!$0.isEmpty}
        guard list.count <= 40, Set(list).count == list.count,
              list.allSatisfy({$0.count <= 200 && !$0.hasPrefix("-") && !$0.contains(where:{$0.isWhitespace || $0.isNewline})}) else {
            throw RouteError("请填写不重复的模型 ID，用逗号分隔，最多 40 个。")
        }
        r.models = list.isEmpty ? nil : list
        r.model = list.contains(old.model) ? old.model : list.first ?? ""
        r.kind = field("kind")

        if r.custom {
            r.url = field("url")
            r.name = field("name")
            r.stream = m["stream"] as? Bool ?? true
            guard !r.model.isEmpty, !r.name.isEmpty, r.name.count <= 40, ["chat","responses"].contains(r.kind) else { throw RouteError("请填写线路名称、协议和模型 ID。") }
            guard !items.contains(where:{$0.name == r.name && $0.id != r.id}) else { throw RouteError("线路名已存在。") }
            _ = try r.endpoint()
            let key = field("key")
            if !key.isEmpty || (m["forget"] as? Bool == true && old.keyed) {
                guard !key.contains(where:{$0.isWhitespace}) else { throw RouteError("密钥中不应有空格或换行。") }
                try Vault.write(r.id,key:key)
                r.keyed = !key.isEmpty
            } else if old.keyed && old.url != r.url {
                throw RouteError("更换地址时请重新输入密钥或勾选删除，旧密钥不会自动转发。")
            }
        } else {
            let valid = ["codex":["https","auto"],"claude":["claude","claudeLocal"],"agy":["agy"]]
            guard valid[id]?.contains(r.kind) == true else { throw RouteError("无效的订阅通道。") }
        }
        if let i = items.firstIndex(where:{$0.id == r.id}) { items[i] = r } else { items.append(r) }
        try select(r.id)
    }
    func select(_ id:String, model:String? = nil) throws {
        guard let index = items.firstIndex(where:{$0.id == id}) else { throw RouteError("无效线路。") }
        if let model = model {
            guard items[index].choices.contains(model) else { throw RouteError("该模型未配置，请重新选择。") }
            items[index].model = model
        }
        selected = id
        defaults.set(try JSONEncoder().encode(items),forKey:"routes")
        defaults.set(selected,forKey:"route")
    }
    func remove(_ id:String) throws {
        let r = try get(id)
        guard r.custom else { return }
        if r.keyed { try Vault.write(id,key:"") }
        items.removeAll{$0.id == id}
        try select(selected == id ? "codex" : selected)
    }
}
