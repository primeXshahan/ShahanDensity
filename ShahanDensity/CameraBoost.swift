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

        for uuid in uuids.prefix(maxContainers) {
            let prefDir = "\(dataRoot)/\(uuid)/Library/Preferences"
            guard let entries = try? fm.contentsOfDirectory(atPath: prefDir) else { continue }
            for e in entries {
                guard e.lowercased().hasSuffix(".plist") else { continue }
                rep.prefsSeen += 1
                let stem = String(e.dropLast(6))
                let hit = isGameBundle(stem)
                if hit {
                    rep.matched.append(FoundGame(bundle: stem,
                                                 label: label(for: stem),
                                                 url: URL(fileURLWithPath: prefDir + "/" + e),
                                                 container: uuid))
                } else if !stem.isEmpty {
                    rep.allBundleIds.append(stem)
                }
            }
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
            // Preserve the on-disk type: a string stays a string, a number stays a number.
            if let s = dict[k] as? String {
                // %g keeps the game's own "0.8" / "1" style instead of forcing decimals.
                dict[k] = s.contains(".") ? String(format: "%.4f", v) : String(format: "%g", v)
            } else {
                dict[k] = NSNumber(value: v)
            }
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
