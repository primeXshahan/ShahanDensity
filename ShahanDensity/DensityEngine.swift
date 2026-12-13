import Foundation
import UIKit

enum WriteMethod: String, CaseIterable, Identifiable {
    case auto = "Auto"
    case direct = "Direct"
    case mdc = "MDC"
    var id: String { rawValue }
}

enum ApplyOutcome {
    case success(via: String, w: Int, h: Int)
    case failure(String)
}

struct ProbeResult {
    let direct: String
    let mdc: String
}

final class DensityEngine {
    static let targetPath = "/var/mobile/Library/Preferences/com.apple.iokit.IOMobileGraphicsFamily.plist"
    static let defaultW = 750
    static let defaultH = 1334
    static let minScale = 0.8
    static let maxScale = 1.3

    // Panel output stays 750x1334. Canvas = panel pixels / UI scale factor.
    // s = 1.00 -> 750x1334 (system default), s > 1 -> bigger UI, s < 1 -> smaller UI, more fits on screen.
    // Same file Apple's Settings > Display & Brightness > Display Zoom toggle writes.
    static func canvas(for scale: Double) -> (w: Int, h: Int) {
        let s = min(max(scale, minScale), maxScale)
        func evenFloor(_ v: Double) -> Int {
            let r = Int(v.rounded())
            return r % 2 == 0 ? r : r - 1
        }
        return (evenFloor(Double(defaultW) / s), evenFloor(Double(defaultH) / s))
    }

    static func currentCanvas() -> (w: Int, h: Int)? {
        guard let dict = loadDict(),
              let w = dict["canvas_width"] as? Int,
              let h = dict["canvas_height"] as? Int else { return nil }
        return (w, h)
    }

    private static func loadDict() -> [String: Any]? {
        guard let data = FileManager.default.contents(atPath: targetPath),
              let obj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let dict = obj as? [String: Any] else { return nil }
        return dict
    }

    static func versionString() -> String {
        UIDevice.current.systemVersion
    }

    // CVE-2022-46689 window: 15.0-15.7.1 and 16.0-16.1.2. Apple shipped the fix in 15.7.2 / 16.2.
    static func mdcVulnerable() -> Bool {
        let parts = versionString().split(separator: ".").compactMap { Int($0) }
        guard let major = parts.first else { return false }
        let minor = parts.count > 1 ? parts[1] : 0
        let patch = parts.count > 2 ? parts[2] : 0
        if major == 15 { return minor < 7 || (minor == 7 && patch <= 1) }
        if major == 16 { return minor == 0 || (minor == 1 && patch <= 2) }
        return false
    }

    static func probe() -> ProbeResult {
        let direct: String
        let fd = open(targetPath, O_WRONLY | O_CLOEXEC)
        if fd >= 0 {
            close(fd)
            direct = "OK — write access / লেখা সম্ভব"
        } else if errno == ENOENT {
            direct = "file missing — toggle Display Zoom once / ফাইল নেই — Display Zoom একবার চালু করুন"
        } else {
            direct = "denied (errno \(errno)) / অনুমতি নেই"
        }

        let mdc: String
        if mdcVulnerable() {
            mdc = "vulnerable — CVE-2022-46689 / ভঙ্গুর"
        } else {
            mdc = "patched on iOS \(versionString()) (fix: 15.7.2 / 16.2) / প্যাচ করা"
        }
        return ProbeResult(direct: direct, mdc: mdc)
    }

    static func apply(scale: Double, method: WriteMethod) -> ApplyOutcome {
        let (w, h) = canvas(for: scale)
        switch method {
        case .direct:
            return direct(w: w, h: h)
        case .mdc:
            return mdcWrite(w: w, h: h)
        case .auto:
            var failures: [String] = []
            let d = direct(w: w, h: h)
            if case .success = d { return d }
            if case .failure(let m) = d { failures.append("Direct: \(m)") }
            if mdcVulnerable() {
                let r = mdcWrite(w: w, h: h)
                if case .success = r { return r }
                if case .failure(let m) = r { failures.append("MDC: \(m)") }
            } else {
                failures.append("MDC: patched on iOS \(versionString()) — CVE-2022-46689 fixed in 15.7.2 / 16.2")
            }
            return .failure(failures.joined(separator: "\n"))
        }
    }

    private static func direct(w: Int, h: Int) -> ApplyOutcome {
        var dict = loadDict() ?? [:]
        dict["canvas_width"] = w
        dict["canvas_height"] = h
        do {
            let data = try PropertyListSerialization.data(fromPropertyList: dict, format: .xml, options: 0)
            try data.write(to: URL(fileURLWithPath: targetPath), options: .atomic)
        } catch {
            return .failure("write failed: \(error.localizedDescription) / লেখা ব্যর্থ")
        }
        return verify(w: w, h: h, via: "direct")
    }

    private static func mdcWrite(w: Int, h: Int) -> ApplyOutcome {
        switch MDCWriter.writeCanvas(w: w, h: h) {
        case .failure(let err):
            return .failure(err.message)
        case .success:
            return verify(w: w, h: h, via: "MDC")
        }
    }

    private static func verify(w: Int, h: Int, via: String) -> ApplyOutcome {
        guard let got = currentCanvas(), got.w == w, got.h == h else {
            let back = currentCanvas().map { "\($0.w)x\($0.h)" } ?? "nothing"
            return .failure("verify failed: wanted \(w)x\(h), read back \(back) / যাচাই ব্যর্থ")
        }
        return .success(via: via, w: w, h: h)
    }
}
