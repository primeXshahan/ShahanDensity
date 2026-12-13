import Foundation

// Single append-only log: in-app Status tab reads it, Share sends it.
// File lives in the app's own Documents, so it survives relaunch.
final class AppLog {
    static let shared = AppLog()

    private let queue = DispatchQueue(label: "shahan.log", qos: .utility)
    private let url: URL

    private init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        url = docs.appendingPathComponent("ShahanDensity.log")
        if !FileManager.default.fileExists(atPath: url.path) {
            FileManager.default.createFile(atPath: url.path, contents: nil)
        }
    }

    var fileURL: URL { url }

    func line(_ msg: String) {
        let ts = ISO8601DateFormatter().string(from: Date())
        let out = "[\(ts)] \(msg)\n"
        queue.async {
            guard let h = try? FileHandle(forWritingTo: self.url) else { return }
            defer { try? h.close() }
            _ = h.seekToEndOfFile()
            h.write(out.data(using: .utf8) ?? Data())
        }
    }

    // Tail only — the Status tab shows the last n lines, never the whole file.
    func tail(_ n: Int = 80) -> String {
        guard let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .utf8) else { return "" }
        let lines = text.split(separator: "\n", omittingEmptySubsequences: true)
        return lines.suffix(n).joined(separator: "\n")
    }

    func sizeString() -> String {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let bytes = attrs[.size] as? Int64 else { return "?" }
        if bytes < 1024 { return "\(bytes) B" }
        return String(format: "%.1f KB", Double(bytes) / 1024.0)
    }

    func clear() {
        try? "".write(to: url, atomically: true, encoding: .utf8)
    }
}
