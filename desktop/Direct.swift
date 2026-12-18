import Foundation

struct ResponseText {
    var text = ""
    var finished = false

    mutating func parse(_ data: Data, event:Bool) throws {
        guard let row = try JSONSerialization.jsonObject(with:data) as? [String:Any] else { throw RouteError("返回内容格式不正确。") }
        let type = row["type"] as? String ?? ""
        if row["error"] is [String:Any] || ["error","response.failed","response.incomplete"].contains(type) {
            throw RouteError("服务端未能完成请求，请检查模型和额度。")
        }
        if let choice = (row["choices"] as? [[String:Any]])?.first {
            let message = choice[event ? "delta" : "message"] as? [String:Any]
            text += message?["content"] as? String ?? ""
            if let reason = choice["finish_reason"] as? String {
                guard reason == "stop" else { throw RouteError("回答提前结束，请缩短原文或调整模型。") }
                finished = true
            }
        } else if type == "response.output_text.delta" {
            text += row["delta"] as? String ?? ""
        } else if !event || type == "response.completed" {
            let response = row["response"] as? [String:Any] ?? row
            if let status = response["status"] as? String, status != "completed" { throw RouteError("回答不完整。") }
            if text.isEmpty {
                let output = response["output"] as? [[String:Any]] ?? []
                for item in output {
                    for part in item["content"] as? [[String:Any]] ?? [] where part["type"] as? String == "output_text" {
                        text += part["text"] as? String ?? ""
                    }
                }
            }
            finished = true
        }
        if !event { finished = true }
    }
    func result() throws -> String {
        guard finished, !text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { throw RouteError("没有收到完整回答，请检查接口协议或关闭流式输出重试。") }
        return text
    }
}

final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session:URLSession, task:URLSessionTask, willPerformHTTPRedirection response:HTTPURLResponse,
                    newRequest request:URLRequest, completionHandler:@escaping (URLRequest?)->Void) {
        completionHandler(nil)
    }
}

final class Direct {
    var job:Task<Void,Never>?
    func stop() { job?.cancel(); job = nil }
    func run(_ req:URLRequest, limit:Double, emit:@escaping(String,String)->Void) {
        stop()
        job = Task { @MainActor in
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForResource = limit
            config.httpShouldSetCookies = false
            config.urlCredentialStorage = nil
            config.urlCache = nil
            let session = URLSession(configuration:config,delegate:NoRedirect(),delegateQueue:nil)
            defer { session.invalidateAndCancel() }
            do {
                let (bytes,response) = try await session.bytes(for:req)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                guard (200..<300).contains(code) else {
                    let hint = [401:"请检查密钥",403:"请检查访问权限",404:"请检查地址与模型",429:"请检查限流与额度"][code] ?? "请检查接口配置"
                    throw RouteError("HTTP \(code)，\(hint)。")
                }
                var state = ResponseText()
                if response.mimeType == "text/event-stream" {
                    var last = Date.distantPast
                    for try await line in bytes.lines where line.hasPrefix("data:") {
                        try Task.checkCancellation()
                        let value = String(line.dropFirst(5)).trimmingCharacters(in:.whitespaces)
                        if value == "[DONE]" { state.finished = true; break }
                        if value.isEmpty { continue }
                        try state.parse(Data(value.utf8),event:true)
                        if state.finished { break }
                        if !state.text.isEmpty && Date().timeIntervalSince(last) > 0.05 {
                            emit("partial",state.text)
                            last = Date()
                        }
                    }
                } else {
                    var data = Data()
                    for try await byte in bytes {
                        if data.count >= 4_000_000 { throw RouteError("返回内容过大。") }
                        data.append(byte)
                    }
                    try state.parse(data,event:false)
                }
                try Task.checkCancellation()
                emit("done",try state.result())
            } catch {
                if !Task.isCancelled {
                    emit("error",(error as? URLError)?.code == .timedOut ? "等待超时，请重试。" : (error as? RouteError)?.message ?? "请求失败，请检查网络、地址、协议和流式设置。")
                }
            }
        }
    }
}
