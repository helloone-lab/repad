import Foundation

// Only the event envelope is decoded. Never send transcript fields to the client.
final class CodexMonitor {
    private struct Event: Decodable {
        struct Payload: Decodable { let type: String }
        let type: String
        let payload: Payload
        let timestamp: Date
    }
    private struct Snapshot {
        let modified: Date
        let size: Int
        let event: Event?
    }
    private let decoder = JSONDecoder()
    private var cache = [URL: Snapshot]()
    private let folder: URL
    init(folder: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex/sessions")) {
        self.folder = folder
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let seconds = ISO8601DateFormatter()
        decoder.dateDecodingStrategy = .custom { d in
            let value = try d.singleValueContainer().decode(String.self)
            if let date = iso.date(from:value) ?? seconds.date(from:value) { return date }
            throw CocoaError(.fileReadCorruptFile)
        }
    }
    private func latest(_ url: URL, size: Int) -> Event? {
        guard let file = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? file.close() }
        // Scan backwards so even long sessions usually need just one block.
        var end = size
        var suffix = Data()
        while end > max(0,size-8388608) {
            let start = max(0,end-65536)
            do {
                try file.seek(toOffset: UInt64(start))
                guard var block = try file.read(upToCount:end-start) else {break}
                block.append(suffix)
                let lines = block.split(separator:10,omittingEmptySubsequences:false)
                for line in lines.dropFirst(start == 0 ? 0 : 1).reversed() {
                    guard line.range(of:Data("event_msg".utf8)) != nil,
                          let e = try? decoder.decode(Event.self,from:line),
                          e.type == "event_msg",
                          ["task_started","task_complete","turn_aborted","task_failed"].contains(e.payload.type) else {continue}
                    return e
                }
                suffix = Data(lines[0])
                end = start
            } catch {break}
        }
        return nil
    }

    func read(now: Date = Date()) -> String {
        let keys: Set<URLResourceKey> = [.contentModificationDateKey,.fileSizeKey,.isRegularFileKey,.isSymbolicLinkKey]
        guard let files = FileManager.default.enumerator(at:folder,includingPropertiesForKeys:Array(keys),options:[.skipsHiddenFiles]),
              FileManager.default.isReadableFile(atPath:folder.path) else {return "Codex 未接入"}
        var recent = [URL:Snapshot]()
        var running = 0
        var last: Event?
        for case let url as URL in files where url.pathExtension == "jsonl" && url.lastPathComponent.hasPrefix("rollout-") {
            guard let info = try? url.resourceValues(forKeys:keys), info.isRegularFile == true, info.isSymbolicLink != true,
                  let modified = info.contentModificationDate, now.timeIntervalSince(modified)<3600,
                  let size = info.fileSize else {continue}
            let snapshot: Snapshot
            if let old = cache[url], old.modified == modified && old.size == size {
                snapshot = old
            } else {
                snapshot = Snapshot(modified:modified,size:size,event:latest(url,size:size))
            }
            recent[url] = snapshot
            guard let e = snapshot.event else {continue}
            if e.payload.type == "task_started" && now.timeIntervalSince(modified)<600 {running += 1}
            if e.timestamp > (last?.timestamp ?? .distantPast) {last = e}
        }
        cache = recent
        if running > 0 { return running == 1 ? "Codex 工作中" : "Codex 工作中 ×\(running)" }
        guard let e = last else {return "Codex 空闲"}
        if e.payload.type == "task_started" {return "Codex 状态未知"}
        guard now.timeIntervalSince(e.timestamp)<120 else {return "Codex 空闲"}
        switch e.payload.type {
        case "task_complete": return "Codex 已完成"
        case "turn_aborted": return "Codex 已中断"
        default: return "Codex 失败"
        }
    }
}

final class HarnessMonitor {
    private var cache = [URL:(Date,String)]()
    private let decoder = JSONDecoder()
    private struct Event: Decodable { let type:String }
    private func event(_ url:URL) -> String {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath:"/opt/homebrew/bin/zstd")
        process.arguments = ["-dc",url.path]
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {try process.run()} catch {return ""}
        let bytes = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        for line in bytes.split(separator:10).reversed() {
            guard let e = try? decoder.decode(Event.self,from:line) else {continue}
            if ["turn/start","turn/end","turn/abort","turn/error"].contains(e.type) {return e.type}
        }
        return ""
    }
    func read(now:Date = Date()) -> String {
        let fm = FileManager.default
        let folder = fm.homeDirectoryForCurrentUser.appendingPathComponent(".dsh/sessions")
        guard fm.isExecutableFile(atPath:"/opt/homebrew/bin/zstd"),
              let files = fm.enumerator(at:folder,includingPropertiesForKeys:[.contentModificationDateKey]) else {return "未接入"}
        var current = [URL:(Date,String)]()
        var running = 0
        var newest = Date.distantPast
        var result = "空闲"
        for case let url as URL in files where url.lastPathComponent=="session.v4.jsonl.zstd" {
            guard let info = try? url.resourceValues(forKeys:[.contentModificationDateKey,.isSymbolicLinkKey,.fileSizeKey]),
                info.isSymbolicLink == false, let date = info.contentModificationDate, now.timeIntervalSince(date)<3600 else {continue}
            let state = cache[url]?.0 == date ? cache[url]!.1 : ((info.fileSize ?? 0)<16000000 ? event(url) : "")
            current[url]=(date,state)
            let age = now.timeIntervalSince(date)
            if state=="turn/start" && age<600 {running += 1}
            if date>newest {
                newest=date
                switch state {
                case "turn/end": result = age<120 ? "已结束" : "空闲"
                case "turn/abort","turn/error":result = age<120 ? "已中断" : "空闲"
                default: result="状态未知"
                }
            }
        }
        cache=current
        return running>0 ? (running==1 ? "工作中" : "工作中 ×\(running)") : result
    }
}
