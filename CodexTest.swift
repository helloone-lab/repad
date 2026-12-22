import Foundation
@main struct Check {
 static func main() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
    defer {try? FileManager.default.removeItem(at:folder)}
    let monitor = CodexMonitor(folder:folder)
    let now = Date()
    func set(_ name:String,_ type:String) throws {
        let ts = ISO8601DateFormatter().string(from:now)
        let row = "{\"type\":\"event_msg\",\"timestamp\":\"\(ts)\",\"payload\":{\"type\":\"\(type)\"}}\n"
        try (row + String(repeating:" ",count:71000)).write(to:folder.appendingPathComponent("rollout-\(name).jsonl"),atomically:true,encoding:.utf8)
    }
    assert(monitor.read()=="Codex 空闲")
    try set("a","task_started")
    assert(monitor.read()=="Codex 工作中")
    assert(monitor.read(now:now.addingTimeInterval(610))=="Codex 状态未知")
    try set("b","task_started")
    assert(monitor.read()=="Codex 工作中 ×2")
    try set("b","task_complete")
    assert(monitor.read()=="Codex 工作中")
    try set("a","task_complete")
    assert(monitor.read()=="Codex 已完成")
    assert(monitor.read(now:now.addingTimeInterval(125))=="Codex 空闲")
    print("OK · 本机实时状态",CodexMonitor().read())
 }
}
