import Foundation

// Camera boost: writes Free Fire's sensitivity settings straight into the game's
// own preferences plist. Display size / resolution is never touched here.
//
// Keys and the 1.0 ceiling come from the game's own il2cpp dump
// (COW.GameSettingData, dumpffios.cs.txt):
//   MAX_SENSITIVITY          = 1
//   SensitivitySettingKey    = "Sensitivity"
//   Sensitivity1PSettingKey  = "Sensitivity1P"
//   AuxAimSensitivitySettingKey = "AuxAimSensitivity"
//   ScopeSensitivitySettingKeyPrefix = "ScopeSensitivity_"   (GetScopeSensitivity(int x))
//   DEFAULT_1xSCOPE_SENSE = 0.8, 2x = 0.7, 4x = 0.6, 8x = 0.5

struct SensKey: Identifiable {
    let id: String        // exact plist key
    let label: String     // EN
    let labelBn: String   // BN
    let ceiling: Double   // what the dump says the game allows
    var value: Double = 0
    var isString: Bool = false
}

struct FoundGame {
    let bundle: String
    let label: String
    let url: URL
}

enum CameraBoost {

    // Order matters: these are the keys the settings screen exposes.
    static let keys: [SensKey] = [
        SensKey(id: "Sensitivity",           label: "General",        labelBn: "সাধারণ",   ceiling: 1.0),
        SensKey(id: "Sensitivity1P",         label: "First person",   labelBn: "ফার্স্ট পার্সন", ceiling: 1.0),
        SensKey(id: "AuxAimSensitivity",     label: "Aux aim",        labelBn: "অক্স এইম", ceiling: 1.0),
        SensKey(id: "ScopeSensitivity_1",    label: "1x scope",       labelBn: "১এক্স স্কোপ", ceiling: 1.0),
        SensKey(id: "ScopeSensitivity_1x",   label: "1x scope (alt)", labelBn: "১এক্স (বিকল্প)", ceiling: 1.0),
        SensKey(id: "ScopeSensitivity_2",    label: "2x scope",       labelBn: "২এক্স স্কোপ", ceiling: 1.0),
        SensKey(id: "ScopeSensitivity_2x",   label: "2x scope (alt)", labelBn: "২এক্স (বিকল্প)", ceiling: 1.0),
        SensKey(id: "ScopeSensitivity_4",    label: "4x scope",       labelBn: "৪এক্স স্কোপ", ceiling: 1.0),
        SensKey(id: "ScopeSensitivity_4x",   label: "4x scope (alt)", labelBn: "৪এক্স (বিকল্প)", ceiling: 1.0),
        SensKey(id: "ScopeSensitivity_8",    label: "8x scope",       labelBn: "৮এক্স স্কোপ", ceiling: 1.0),
        SensKey(id: "ScopeSensitivity_8x",   label: "8x scope (alt)", labelBn: "৮এক্স (বিকল্প)", ceiling: 1.0),
        // SensiSettingPreset is deliberately absent: it is a preset index, not a
        // sensitivity. Bumping it would swap the player's whole preset.
    ]

    // Bundle ids we recognise. The scan matches on filename so unknown forks are caught too.
    static let knownBundles: [String: String] = [
        "com.dts.freefiremax":  "Free Fire MAX",
        "com.dts.freefireth":   "Free Fire TH",
        "com.dts.freefire":     "Free Fire",
        "com.dts.freefireru":   "Free Fire RU",
        "com.garena.game.kgtw": "Free Fire (Garena)",
        "com.garena.game.kgidn": "Free Fire (Garena ID)",
        "com.garena.game.kgmys": "Free Fire (Garena MY)",
    ]

    static let appRoot = "/var/mobile/Containers/Data/Application"
    // Bounded: a phone holds a few hundred containers, never thousands.
    static let maxContainers = 400

    static func label(for bundle: String) -> String {
        if let k = knownBundles[bundle] { return k }
        let l = bundle.lowercased()
        if l.contains("freefire") { return "Free Fire" }
        if l.contains("garena")   { return "Garena app" }
        return bundle
    }

    // Walks the app data containers looking for the game's preferences file.
    static func findGames() -> [FoundGame] {
        let fm = FileManager.default
        guard let uuids = try? fm.contentsOfDirectory(atPath: appRoot) else { return [] }
        var out: [FoundGame] = []
        for (i, uuid) in uuids.prefix(maxContainers).enumerated() {
            _ = i
            let prefDir = "\(appRoot)/\(uuid)/Library/Preferences"
            guard let entries = try? fm.contentsOfDirectory(atPath: prefDir) else { continue }
            for e in entries {
                let lower = e.lowercased()
                guard lower.hasSuffix(".plist") else { continue }
                let stem = String(e.dropLast(6))
                let hit = lower.contains("freefire")
                    || knownBundles.keys.contains { lower.contains($0) }
                    || lower.contains("garena.game.kg")
                guard hit else { continue }
                out.append(FoundGame(bundle: stem,
                                     label: label(for: stem),
                                     url: URL(fileURLWithPath: prefDir + "/" + e)))
            }
        }
        return out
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
                entry.isString = false
            } else if let s = dict[k.id] as? String, let d = Double(s) {
                entry.value = d
                entry.isString = true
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

    // values: key -> new double. Keys the game never wrote are still written, so the
    // "alt" scope spellings land whichever one the build actually reads.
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
    // Kill it first; the user reopens it after the write.
    static func killGame() -> [String] {
        let names = ["com.dts.freefiremax", "com.dts.freefireth", "com.dts.freefire",
                     "com.garena.game.kgtw", "FreeFire", "freefire"]
        var killed: [String] = []
        for n in names where kill_process(n) == 0 {
            killed.append(n)
        }
        return killed
    }
}
