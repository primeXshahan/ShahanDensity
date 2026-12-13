import Foundation

enum MDCError: Error {
    case open(Int32)
    case fstat(Int32)
    case emptyFile
    case serialize
    case tooBig(needed: Int, size: Int)
    case race(offset: Int)

    var message: String {
        switch self {
        case .open(let e):
            return "open failed (errno \(e)) — sandbox blocks the target? / ফাইল খোলা যায়নি"
        case .fstat(let e):
            return "fstat failed (errno \(e)) / ফাইল পড়া ব্যর্থ"
        case .emptyFile:
            return "target file empty — toggle Display Zoom once / ফাইল খালি — Display Zoom একবার চালু করুন"
        case .serialize:
            return "plist serialize failed / সিরিয়ালাইজ ব্যর্থ"
        case .tooBig(let n, let s):
            return "new plist \(n)B > file \(s)B — MDC cannot grow files, toggle Display Zoom to regenerate / নতুন প্লিস্ট বড়"
        case .race(let o):
            return "race failed at offset \(o) — device patched? / রেস ব্যর্থ"
        }
    }
}

// CVE-2022-46689 write path. Constraints: target file must already exist, new
// content must fit inside the original length (pad with spaces, XML tolerates
// trailing whitespace), chunks are page-sized at page-aligned offsets.
enum MDCWriter {
    static let pageSize = 0x4000

    static func writeCanvas(w: Int, h: Int) -> Result<Void, MDCError> {
        let path = DensityEngine.targetPath
        let fd = open(path, O_RDONLY | O_CLOEXEC)
        guard fd >= 0 else { return .failure(.open(errno)) }
        defer { close(fd) }

        var st = stat()
        guard fstat(fd, &st) == 0 else { return .failure(.fstat(errno)) }
        let size = Int(st.st_size)
        guard size > 0 else { return .failure(.emptyFile) }

        var dict: [String: Any] = [:]
        if let data = FileManager.default.contents(atPath: path),
           let obj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
           let existing = obj as? [String: Any] {
            dict = existing
        }
        dict["canvas_width"] = w
        dict["canvas_height"] = h

        guard var payload = try? PropertyListSerialization.data(fromPropertyList: dict, format: .xml, options: 0) else {
            return .failure(.serialize)
        }
        if payload.count > size {
            return .failure(.tooBig(needed: payload.count, size: size))
        }
        if payload.count < size {
            payload.append(Data(repeating: 0x20, count: size - payload.count))
        }

        var offset = 0
        while offset < payload.count {
            let len = min(pageSize, payload.count - offset)
            let ok = payload.withUnsafeBytes { (buf: UnsafeRawBufferPointer) -> Bool in
                guard let base = buf.baseAddress else { return false }
                return unaligned_copy_switch_race(fd, off_t(offset), base + offset, len)
            }
            if !ok {
                return .failure(.race(offset: offset))
            }
            offset += len
        }
        return .success(())
    }
}
