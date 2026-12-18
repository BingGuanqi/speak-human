import Foundation

// Native Messaging uses a native-endian UInt32 followed by exactly that many bytes.
func readBytes(_ count:Int) -> Data? {
    var data = Data()
    while data.count < count {
        guard let part = try? FileHandle.standardInput.read(upToCount:count-data.count), !part.isEmpty else { return nil }
        data.append(part)
    }
    return data
}

func deliver() -> Bool {
    guard let prefix = readBytes(4) else { return false }
    let count = Int(prefix.withUnsafeBytes { $0.loadUnaligned(as:UInt32.self) })
    guard (1...150000).contains(count), let data = readBytes(count),
          let body = try? JSONSerialization.jsonObject(with:data) as? [String:String],
          let text = body["text"], text.utf16.count <= 24000,
          !text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { return false }
    let test = CommandLine.arguments.contains("--self-test")
    let name = "app.speakhuman.selection.\(getuid())" + (test ? ".test" : "")
    for i in 0..<80 {
        if let port = CFMessagePortCreateRemote(nil,name as CFString) {
            var reply:Unmanaged<CFData>?
            let code = CFMessagePortSendRequest(port,1,Data(text.utf8) as CFData,1,3,CFRunLoopMode.defaultMode.rawValue,&reply)
            return code == 0 && reply?.takeRetainedValue() as Data? == Data("ok".utf8)
        }
        if i == 0 && !test {
            let open = Process()
            open.executableURL = URL(fileURLWithPath:"/usr/bin/open")
            open.arguments = [Bundle.main.executableURL!.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().path]
            open.standardInput = FileHandle.nullDevice
            open.standardOutput = FileHandle.nullDevice
            do { try open.run() } catch { return false }
        }
        Thread.sleep(forTimeInterval:0.1)
    }
    return false
}
let response = Data((deliver() ? "{\"ok\":true}" : "{\"ok\":false}").utf8)
var count = UInt32(response.count)
FileHandle.standardOutput.write(Data(bytes:&count,count:4)+response)
