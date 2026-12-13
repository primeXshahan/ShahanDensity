import Foundation

// Camera boost: writes Free Fire's sensitivity straight into the game's own
// preferences plist. Display size / resolution is never touched here.
//
// Keys and the 1.0 ceiling come from the game's own il2cpp dump
// (COW.GameSettingData, dumpffios.cs.txt):
//   MAX_SENSITIVITY              = 1
//   SensitivitySettingKey        = "Sensitivity"
//   Sensitivity1PSettingKey      = "Sensitivity1P"
//   AuxAimSensitivitySettingKey  = "AuxAimSensitivity"
//   ScopeSensitivitySettingKeyPrefix = "ScopeSensitivity_"  (GetScopeSensitivity(int x))
//   DEFAULT_1xSCOPE_SENSE = 0.8, 2x = 0.7, 4x = 0.6, 8x = 0.5

struct SensKey: Identifiable {
    let id: String        // exact plist key
    let label: String     // EN
    let labelBn: String   // BN
    let ceiling: Double
    var value: Double = 0
}

struct FoundGame {
    let bundle: String
    let label: String
    let url: URL
    let container: String   // UUID, for the log
}

// Everything the scan saw, so a miss can be diagnosed instead of guessed at.
struct ScanReport {
    var rootsTried: [String] = []
    var rootError: String = ""
    var containersSeen = 0
    var prefsSeen = 0
    var matched: [FoundGame] = []
    var allBundleIds: [String] = []   // everything found, so the user can pick manually
    var notes: [String] = []

    var summary: String {
        var s = "roots=\(rootsTried.count) containers=\(containersSeen) prefs=\(prefsSeen) matched=\(matched.count)"
        if !rootError.isEmpty { s += " | ROOT ERR: \(rootError)" }
        if matched.isEmpty && !allBundleIds.isEmpty {
            s += " | no auto-match, \(allBundleIds.count) bundle id(s) seen — pick manually"
        }
        return s
    }
}

enum CameraBoost {

    static let keys: [SensKey] = [
        SensKey(id: "Sensitivity",         label: "General",        labelBn: "সাধারণ",     ceiling: 1.0),
        SensKey(id: "Sensitivity1P",       label: "First person",   labelBn: "ফার্স্ট পার্সন", ceiling: 1.0),
        SensKey(id: "AuxAimSensitivity",   label: "Aux aim",        labelBn: "অক্স এইম",   ceiling: 1.0),
        SensKey(id: "ScopeSensitivity_1",  label: "1x scope",       labelBn: "১এক্স স্কোপ", ceiling: 1.0),
        SensKey(id: "ScopeSensitivity_1x", label: "1x scope (alt)", labelBn: "১এক্স (বিকল্প)", ceiling: 1.0),
        SensKey(id: "ScopeSensitivity_2",  label: "2x scope",       labelBn: "২এক্স স্কোপ", ceiling: 1.0),
        SensKey(id: "ScopeSensitivity_2x", label: "2x scope (alt)", labelBn: "২এক্স (বিকল্প)", ceiling: 1.0),
        SensKey(id: "ScopeSensitivity_4",  label: "4x scope",       labelBn: "৪এক্স স্কোপ", ceiling: 1.0),
        SensKey(id: "ScopeSensitivity_4x", label: "4x scope (alt)", labelBn: "৪এক্স (বিকল্প)", ceiling: 1.0),
        SensKey(id: "ScopeSensitivity_8",  label: "8x scope",       labelBn: "৮এক্স স্কোপ", ceiling: 1.0),
        SensKey(id: "ScopeSensitivity_8x", label: "8x scope (alt)", labelBn: "৮এক্স (বিকল্প)", ceiling: 1.0),
        // SensiSettingPreset is deliberately absent: it is a preset index, not a
        // sensitivity. Bumping it would swap the player's whole preset.
    ]

    static let knownBundles: [String: String] = [
        "com.dts.freefiremax":   "Free Fire MAX",
        "com.dts.freefireth":    "Free Fire TH",
        "com.dts.freefire":      "Free Fire",
        "com.dts.freefireru":    "Free Fire RU",
        "com.garena.game.kgtw":  "Free Fire (Garena)",
        "com.garena.game.kgidn": "Free Fire (Garena ID)",
        "com.garena.game.kgmys": "Free Fire (Garena MY)",
        "com.garena.game.kgvn":  "Free Fire (Garena VN)",
    ]

    // Roots actually worth reading on iOS 15.
    static let dataRoot = "/var/mobile/Containers/Data/Application"
    static let bundleRoot = "/var/containers/Bundle/Application"
    static let globalPrefs = "/var/mobile/Library/Preferences"
    static let maxContainers = 500

    static func isGameBundle(_ id: String) -> Bool {
        let l = id.lowercased()
        if knownBundles.keys.contains(where: { l.contains($0) }) { return true }
        return l.contains("freefire") || l.contains("free_fire") || l.contains("garena.game.kg")
    }

    static func label(for bundle: String) -> String {
        if let k = knownBundles[bundle] { return k }
        let l = bundle.lowercased()
        if l.contains("freefire") { return "Free Fire" }
        if l.contains("garena")   { return "Garena app" }
        return bundle
    }

    // Identity by content: the game's own sensitivity keys. Filename matching
    // misses regional and repackaged bundle ids; this does not.
    static func looksLikeGamePrefs(_ dict: [String: Any]) -> Bool {
        for k in ["Sensitivity", "Sensitivity1P", "AuxAimSensitivity"] where dict[k] != nil {
            return true
        }
        return dict.keys.contains { $0.hasPrefix("ScopeSensitivity_") }
    }

    // Non-sensitivity switches the game exposes as PlayerPrefs. Each has its own
    // value on purpose — these are toggles, not a 0...1 range, so "MAX all"
    // must never touch them.
    struct PerfKey {
        let id: String
        let label: String
        let labelBn: String
        let value: Int
    }

    static let perfKeys: [PerfKey] = [
        PerfKey(id: "HighFPS",          label: "High FPS",         labelBn: "হাই এফপিএস",   value: 1),
        PerfKey(id: "SmoothHighFrame",  label: "Smooth high frame", labelBn: "স্মুথ ফ্রেম",  value: 1),
        PerfKey(id: "ShowShadow",       label: "Shadows off",      labelBn: "শ্যাডু বন্ধ",   value: 0),
        PerfKey(id: "AimAssist",        label: "Aim assist",       labelBn: "এইম অ্যাসিস্ট", value: 1),
        // NotchScreen is deliberately absent: iPhone 7 has no notch, and forcing
        // it on shifts the HUD anchors.
    ]

    // Broad, verbose scan. A miss must come back with counts, not silence.
    static func scan() -> ScanReport {
        var rep = ScanReport()
        let fm = FileManager.default

        // ---- pass 1: every preferences file in every app container ----
        rep.rootsTried.append(dataRoot)
        let uuids: [String]
        do {
            uuids = try fm.contentsOfDirectory(atPath: dataRoot)
            rep.containersSeen = uuids.count
        } catch {
            rep.rootError = "list \(dataRoot) -> errno \(errno) \(String(cString: strerror(errno)))"
            rep.notes.append("no-sandbox entitlement missing? install the FULL ipa")
            return rep
        }

        // Bounded on three axes: container count, file count, and total bytes.
        // A prefs plist is a few KB, so 512 KB is already generous — this keeps a
        // boot scan under a second and off the main thread either way.
        var contentParsed = 0
        var contentBytes: Int64 = 0
        let contentCap = 600
        let byteCap: Int64 = 32 * 1024 * 1024

        for uuid in uuids.prefix(maxContainers) {
            let prefDir = "\(dataRoot)/\(uuid)/Library/Preferences"
            guard let entries = try? fm.contentsOfDirectory(atPath: prefDir) else { continue }
            for e in entries {
                guard e.lowercased().hasSuffix(".plist") else { continue }
                rep.prefsSeen += 1
                let stem = String(e.dropLast(6))
                let path = prefDir + "/" + e
                if isGameBundle(stem) {
                    rep.matched.append(FoundGame(bundle: stem,
                                                 label: label(for: stem),
                                                 url: URL(fileURLWithPath: path),
                                                 container: uuid))
                    continue
                }
                if !stem.isEmpty { rep.allBundleIds.append(stem) }

                // The filename did not name the game. Ask the file what it is:
                // a regional bundle id we do not recognise still carries the
                // game's own sensitivity keys. This is the match that a
                // filename-only scan silently misses.
                guard contentParsed < contentCap, contentBytes < byteCap,
                      let attrs = try? fm.attributesOfItem(atPath: path),
                      let sz = attrs[.size] as? Int64, sz > 0, sz < 512_000,
                      let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
                      let obj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
                      let dict = obj as? [String: Any] else { continue }
                contentParsed += 1
                contentBytes += sz
                if looksLikeGamePrefs(dict) {
                    rep.matched.append(FoundGame(bundle: stem,
                                                 label: label(for: stem) + " (content match)",
                                                 url: URL(fileURLWithPath: path),
                                                 container: uuid))
                    rep.notes.append("content match: \(e)")
                }
            }
        }
        if contentParsed > 0 {
            rep.notes.append("content-parsed \(contentParsed) plist(s), \(contentBytes / 1024) KB")
        }

        // ---- pass 2: the shared /var/mobile/Library/Preferences dir ----
        rep.rootsTried.append(globalPrefs)
        if let entries = try? fm.contentsOfDirectory(atPath: globalPrefs) {
            for e in entries where e.lowercased().hasSuffix(".plist") {
                rep.prefsSeen += 1
                let stem = String(e.dropLast(6))
                if isGameBundle(stem) && !rep.matched.contains(where: { $0.bundle == stem }) {
                    rep.matched.append(FoundGame(bundle: stem,
                                                 label: label(for: stem),
                                                 url: URL(fileURLWithPath: globalPrefs + "/" + e),
                                                 container: "(shared)"))
                }
            }
        }

        // ---- pass 3: if still nothing, ask the .app bundles what they are called ----
        // Catches a game whose bundle id we do not recognise: we learn its real
        // id from its own Info.plist, then go back for its preferences.
        if rep.matched.isEmpty {
            rep.rootsTried.append(bundleRoot)
            if let apps = try? fm.contentsOfDirectory(atPath: bundleRoot) {
                for uuid in apps.prefix(maxContainers) {
                    guard let names = try? fm.contentsOfDirectory(atPath: "\(bundleRoot)/\(uuid)") else { continue }
                    for n in names where n.hasSuffix(".app") {
                        let infoPath = "\(bundleRoot)/\(uuid)/\(n)/Info.plist"
                        guard let data = try? Data(contentsOf: URL(fileURLWithPath: infoPath)),
                              let obj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
                              let dict = obj as? [String: Any],
                              let bid = dict["CFBundleIdentifier"] as? String else { continue }
                        let appName = (dict["CFBundleDisplayName"] as? String) ?? (dict["CFBundleName"] as? String) ?? n
                        let named = isGameBundle(bid) || appName.lowercased().contains("free fire")
                        guard named else { continue }
                        rep.notes.append("found .app '\(appName)' id=\(bid)")
                        // now locate its preferences by exact id
                        if let u2 = uuids.first(where: { u in
                            fm.fileExists(atPath: "\(dataRoot)/\(u)/Library/Preferences/\(bid).plist")
                        }) {
                            let p = "\(dataRoot)/\(u2)/Library/Preferences/\(bid).plist"
                            rep.matched.append(FoundGame(bundle: bid,
                                                         label: label(for: bid),
                                                         url: URL(fileURLWithPath: p),
                                                         container: u2))
                        }
                    }
                }
            }
        }

        rep.allBundleIds = Array(Set(rep.allBundleIds)).sorted()
        return rep
    }

    static func readValues(_ url: URL) -> [String: SensKey] {
        guard let data = try? Data(contentsOf: url),
              let obj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let dict = obj as? [String: Any] else { return [:] }
        var out: [String: SensKey] = [:]
        for k in keys {
            var entry = k
            if let n = dict[k.id] as? NSNumber {
                entry.value = n.doubleValue
            } else if let s = dict[k.id] as? String, let d = Double(s) {
                entry.value = d
            } else {
                continue
            }
            out[k.id] = entry
        }
        return out
    }

    // Generic reader for the perf toggles: same plist, different id list.
    static func readIds(_ url: URL, ids: [String]) -> [String: Double] {
        guard let data = try? Data(contentsOf: url),
              let obj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let dict = obj as? [String: Any] else { return [:] }
        var out: [String: Double] = [:]
        for id in ids {
            if let n = dict[id] as? NSNumber { out[id] = n.doubleValue }
            else if let s = dict[id] as? String, let d = Double(s) { out[id] = d }
        }
        return out
    }

    // Proves the whole path in one shot: open the game's plist, add a key, read
    // it back, then restore the file byte-for-byte as it was. Without this a
    // scan that found nothing and a write that silently failed look identical.
    static let probeKey = "ShahanDensityProbe"

    static func probeWrite(url: URL) -> String {
        guard let data = try? Data(contentsOf: url),
              let obj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              var dict = obj as? [String: Any] else {
            return "✗ cannot read game plist / গেম প্রিফ পড়া যায়নি"
        }
        let original = dict[probeKey]
        dict[probeKey] = NSNumber(value: 4242)
        guard let out = try? PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0) else {
            return "✗ serialize failed / সিরিয়ালাইজ ব্যর্থ"
        }
        do {
            try out.write(to: url, options: .atomic)
        } catch {
            return "✗ write denied: \(error.localizedDescription) / লেখা নিষিদ্ধ"
        }

        let ok: Bool
        if let back = try? Data(contentsOf: url),
           let bobj = try? PropertyListSerialization.propertyList(from: back, options: [], format: nil),
           let bdict = bobj as? [String: Any],
           let got = (bdict[probeKey] as? NSNumber)?.intValue {
            ok = (got == 4242)
        } else {
            ok = false
        }
        guard ok else {
            return "✗ wrote but read back wrong / লেখা পড়ে মিলছে না"
        }

        // Restore — the probe must leave no trace behind.
        if let original = original { dict[probeKey] = original } else { dict.removeValue(forKey: probeKey) }
        if let restore = try? PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0) {
            try? restore.write(to: url, options: .atomic)
        }
        return "✓ write + read-back OK on \(url.lastPathComponent) / লেখা-পড়া কাজ করে"
    }

    enum WriteError: Error {
        case unreadable
        case notWritable
        case serialize
        var message: String {
            switch self {
            case .unreadable:  return "cannot read game prefs / গেম প্রিফ পড়া যায়নি"
            case .notWritable: return "no write access — install the FULL ipa (no-sandbox) / লেখা নেই — FULL আইপিএ বসান"
            case .serialize:   return "plist serialize failed / সিরিয়ালাইজ ব্যর্থ"
            }
        }
    }

    static func write(url: URL, values: [String: Double]) throws {
        guard let data = try? Data(contentsOf: url),
              let obj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              var dict = obj as? [String: Any] else { throw WriteError.unreadable }

        for (k, v) in values {
            // Preserve the on-disk type: a string stays a string, and a number
            // keeps its width. Unity reads these through CFPreferences — a bool
            // rewritten as a 64-bit int does not round-trip the same way.
            if let s = dict[k] as? String {
                // %g keeps the game's own "0.8" / "1" style instead of forcing decimals.
                dict[k] = s.contains(".") ? String(format: "%.4f", v) : String(format: "%g", v)
                continue
            }
            if let n = dict[k] as? NSNumber {
                switch String(cString: n.objCType) {
                case "c", "B":                 dict[k] = NSNumber(value: v != 0)
                case "s", "i", "l", "q", "Q":  dict[k] = NSNumber(value: Int64(v.rounded()))
                default:                       dict[k] = NSNumber(value: v)
                }
                continue
            }
            dict[k] = NSNumber(value: v)
        }

        guard let out = try? PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0)
        else { throw WriteError.serialize }

        do {
            try out.write(to: url, options: .atomic)
        } catch {
            throw WriteError.notWritable
        }

        // Read back — "wrote it" and "it stuck" are different claims.
        guard let check = try? Data(contentsOf: url),
              let backObj = try? PropertyListSerialization.propertyList(from: check, options: [], format: nil),
              let back = backObj as? [String: Any] else { throw WriteError.serialize }
        for (k, v) in values {
            let got = (back[k] as? NSNumber)?.doubleValue ?? (back[k] as? String).flatMap(Double.init)
            guard let got = got, abs(got - v) < 0.01 else { throw WriteError.notWritable }
        }
    }

    // Free Fire reads prefs on launch, so a live copy would just overwrite us on save.
    static func killGame() -> [String] {
        let names = ["com.dts.freefiremax", "com.dts.freefireth", "com.dts.freefire",
                     "com.garena.game.kgtw", "com.garena.game.kgidn", "FreeFire", "freefire"]
        var killed: [String] = []
        for n in names where kill_process(n) == 0 {
            killed.append(n)
        }
        return killed
    }
}
