import SwiftUI

enum Tab: String, CaseIterable {
    case camera  = "Camera"
    case display = "Display"
    case status  = "Status"
}

struct ContentView: View {
    @State private var tab: Tab = .camera

    // shared log across tabs
    @State private var log: String = ""
    @State private var statusLine: String = "Ready / প্রস্তুত"

    // camera tab
    @State private var games: [FoundGame] = []
    @State private var selected: Int = 0
    @State private var values: [String: Double] = [:]
    @State private var ceilings: [String: Double] = [:]
    @State private var camBusy = false
    @State private var camStatus = "Scanning for Free Fire… / খোঁজা হচ্ছে…"

    // display tab
    @State private var scale: Double = 1.0
    @State private var method: WriteMethod = .auto
    @State private var busy = false
    @State private var dispStatus = "Checking… / যাচাই হচ্ছে…"
    @State private var probeDirect = "—"
    @State private var probeMDC = "—"
    @State private var currentText = "—"

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Color(red: 0.04, green: 0.05, blue: 0.07).ignoresSafeArea()
                switch tab {
                case .camera:  cameraTab
                case .display: displayTab
                case .status:  statusTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            tabBar
        }
        .preferredColorScheme(.dark)
        .onAppear(perform: boot)
    }

    // MARK: - chrome

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(Tab.allCases, id: \.self) { t in
                Button {
                    tab = t
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: icon(t))
                            .font(.system(size: 17, weight: .semibold))
                        Text(title(t))
                            .font(.system(size: 10, weight: .medium))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .foregroundColor(tab == t ? Color(red: 0.35, green: 0.85, blue: 1.0)
                                              : Color(red: 0.45, green: 0.48, blue: 0.55))
                    .background(tab == t ? Color(red: 0.10, green: 0.16, blue: 0.20)
                                         : Color(red: 0.07, green: 0.08, blue: 0.10))
                }
                .buttonStyle(.plain)
            }
        }
        .background(Color(red: 0.06, green: 0.07, blue: 0.09))
    }

    private func icon(_ t: Tab) -> String {
        switch t {
        case .camera:  return "camera.viewfinder"
        case .display: return "rectangle.3.group"
        case .status:  return "stethoscope"
        }
    }

    private func title(_ t: Tab) -> String {
        switch t {
        case .camera:  return "Camera"
        case .display: return "Display"
        case .status:  return "Status"
        }
    }

    private var brand: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Shahan Density")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Spacer()
                Text("v1.1")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(Color(red: 0.4, green: 0.5, blue: 0.6))
            }
            Text("শাহান ডেনসিটি — ক্যামেরা স্পিড ও ডিসপ্লে ঘনত্ব")
                .font(.system(size: 12))
                .foregroundColor(Color(red: 0.4, green: 0.8, blue: 1.0))
        }
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color(red: 0.10, green: 0.11, blue: 0.13))
                    .overlay(RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.white.opacity(0.06), lineWidth: 1))
            )
    }

    private func label(_ t: String) -> some View {
        Text(t)
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(Color(red: 0.55, green: 0.6, blue: 0.7))
    }

    // MARK: - CAMERA

    private var cameraTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                brand

                card {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            label("In-game sensitivity / ইন-গেম সেনসিটিভিটি")
                            Spacer()
                            Button("Rescan / আবার") { scan() }
                                .font(.system(size: 11, weight: .semibold))
                                .buttonStyle(.bordered)
                                .tint(.cyan)
                        }
                        if games.isEmpty {
                            Text("Free Fire পাওয়া যায়নি। গেমটা একবার খুলে বন্ধ করুন, তারপর Rescan.\nFree Fire not found — launch it once, quit, then Rescan.")
                                .font(.system(size: 12))
                                .foregroundColor(Color(red: 1.0, green: 0.6, blue: 0.4))
                                .lineSpacing(4)
                        } else {
                            Picker("", selection: $selected) {
                                ForEach(Array(games.enumerated()), id: \.offset) { i, g in
                                    Text(g.label).tag(i)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(.cyan)
                            Text(games[safe: selected]?.bundle ?? "")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(.gray)
                        }
                    }
                }

                if !games.isEmpty {
                    card {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                label("Values / মান")
                                Spacer()
                                Text(String(format: "ceiling %.1f (MAX_SENSITIVITY)", ceilingNow))
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(Color(red: 0.6, green: 0.65, blue: 0.75))
                            }

                            ForEach(Array(displayKeys.enumerated()), id: \.element.id) { _, k in
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack {
                                        Text("\(k.label) / \(k.labelBn)")
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundColor(.white)
                                        Spacer()
                                        Text(String(format: "%.2f", values[k.id] ?? 0))
                                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                                            .foregroundColor(colorFor(values[k.id] ?? 0, k.ceiling))
                                    }
                                    Slider(value: Binding(
                                        get: { values[k.id] ?? 0 },
                                        set: { values[k.id] = $0 }
                                    ), in: 0...max(2.0, k.ceiling), step: 0.01)
                                    .tint(colorFor(values[k.id] ?? 0, k.ceiling))
                                }
                            }

                            Text("0.00 → 1.00 is the game's own range. Above 1.00 the dump says it clamps (MAX_SENSITIVITY = 1) — try it anyway, harmless if ignored.\n১.০০ ছাড়া গেম ক্ল্যাম্প করতে পারে — তারও উপরে দিলে ক্ষতি নেই।")
                                .font(.system(size: 11))
                                .foregroundColor(Color(red: 0.55, green: 0.6, blue: 0.7))
                                .lineSpacing(3)
                        }
                    }

                    card {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                action("MAX all / সব ম্যাক্স", .green) { preset(1.0) }
                                action("Restore dump defaults / ডিফল্ট", .gray) { presetDefaults() }
                            }
                            HStack(spacing: 8) {
                                action("Apply / প্রয়োগ", .blue) { applySens() }
                                action("Quit Free Fire / বন্ধ", .orange) { quitGame() }
                            }
                            Text(camStatus)
                                .font(.system(size: 12))
                                .foregroundColor(statusColor(camStatus))
                                .lineSpacing(3)
                        }
                    }
                }

                dragBoostCard

                Color.clear.frame(height: 6)
            }
            .padding(16)
        }
    }

    private var dragBoostCard: some View {
        card {
            VStack(alignment: .leading, spacing: 8) {
                label("Drag boost — optional / ড্র্যাগ বুস্ট — ঐচ্ছিক")
                HStack {
                    Text("Drag / ড্র্যাগ")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white)
                    Spacer()
                    Text(dragBoostText)
                        .font(.system(size: 17, weight: .bold, design: .monospaced))
                        .foregroundColor(dragBoostColor)
                }
                Text("This one changes on-screen size — that is the trade. Move it and the panel stays 750×1334, but icons/text shrink or grow.\nএটা পর্দার সাইজ বদলায় — ওটাই বিনিময়। প্যানেল ৭৫০×১৩৩৪ থাকে, আইকন/টেক্সট ছোট-বড় হয়।")
                    .font(.system(size: 11))
                    .foregroundColor(Color(red: 0.55, green: 0.6, blue: 0.7))
                    .lineSpacing(3)
                Text(previewText)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(Color(red: 0.4, green: 1.0, blue: 0.6))
            }
        }
    }

    // MARK: - DISPLAY

    private var displayTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                brand

                card {
                    VStack(alignment: .leading, spacing: 6) {
                        label("Current canvas / বর্তমান ক্যানভাস")
                        Text(currentText)
                            .font(.system(size: 20, weight: .semibold, design: .monospaced))
                            .foregroundColor(.white)
                        Text("panel stays 750×1334 / প্যানেল অপরিবর্তিত")
                            .font(.system(size: 11))
                            .foregroundColor(.gray)
                    }
                }

                card {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            label("Scale / স্কেল")
                            Spacer()
                            Text(String(format: "%.2f×", scale))
                                .font(.system(size: 24, weight: .bold, design: .monospaced))
                                .foregroundColor(scaleColor)
                        }
                        Slider(value: $scale, in: DensityEngine.minScale...DensityEngine.maxScale, step: 0.01)
                            .tint(scaleColor)
                        HStack(alignment: .top) {
                            Text("0.80× — ছোট আইকন,\nবেশি আইটেম")
                            Spacer()
                            Text("1.30× — বড় আইকন,\nকম আইটেম")
                                .multilineTextAlignment(.trailing)
                        }
                        .font(.system(size: 11))
                        .foregroundColor(.gray)
                        Text(previewText)
                            .font(.system(size: 13, design: .monospaced))
                            .foregroundColor(Color(red: 0.4, green: 1.0, blue: 0.6))
                    }
                }

                card {
                    VStack(alignment: .leading, spacing: 8) {
                        label("Write method / লেখার পদ্ধতি")
                        Picker("", selection: $method) {
                            Text("Auto / অটো").tag(WriteMethod.auto)
                            Text("Direct / সরাসরি").tag(WriteMethod.direct)
                            Text("MDC").tag(WriteMethod.mdc)
                        }
                        .pickerStyle(.segmented)
                    }
                }

                VStack(spacing: 10) {
                    bigButton("Apply / প্রয়োগ", .blue) { applyScale(scale) }
                    HStack(spacing: 10) {
                        outlineButton("Respring\nরিসপ্রিং", .orange) { respring() }
                        outlineButton("Reset to Default\nডিফল্টে ফিরুন", .red) { reset() }
                    }
                }
                .disabled(busy)

                card {
                    VStack(alignment: .leading, spacing: 6) {
                        label("Status / স্ট্যাটাস")
                        Text(dispStatus)
                            .font(.system(size: 12))
                            .foregroundColor(statusColor(dispStatus))
                            .lineSpacing(3)
                    }
                }

                Color.clear.frame(height: 6)
            }
            .padding(16)
        }
    }

    // MARK: - STATUS

    private var statusTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                brand

                card {
                    VStack(alignment: .leading, spacing: 6) {
                        label("Probe / পরীক্ষা")
                        row("iOS", DensityEngine.versionString())
                        row("Direct", probeDirect)
                        row("MDC", probeMDC)
                        row("Camera path", camStatusShort)
                        Divider().background(Color.white.opacity(0.15))
                        Text(statusLine)
                            .font(.system(size: 12))
                            .foregroundColor(statusColor(statusLine))
                            .lineSpacing(3)
                    }
                }

                card {
                    VStack(alignment: .leading, spacing: 6) {
                        label("Log / লগ")
                        Text(log.isEmpty ? "—" : log)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(Color(red: 0.65, green: 0.7, blue: 0.78))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .lineLimit(20)
                            .lineSpacing(3)
                    }
                }

                card {
                    VStack(alignment: .leading, spacing: 6) {
                        label("What ships / যা আছে")
                        Text("• Sensitivity writer — no size change, size untouched\n  সেনসিটিভিটি লেখা — সাইজ বদলায় না\n• Drag boost — canvas, size does change\n  ড্র্যাগ বুস্ট — ক্যানভাস, সাইজ বদলায়\n• Display zoom density — Apply / Respring / Reset\n  ডিসপ্লে জুম ঘনত্ব")
                            .font(.system(size: 11))
                            .foregroundColor(Color(red: 0.6, green: 0.65, blue: 0.75))
                            .lineSpacing(4)
                    }
                }

                Color.clear.frame(height: 6)
            }
            .padding(16)
        }
    }

    // MARK: - pieces

    private func row(_ k: String, _ v: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("\(k):")
                .font(.system(size: 12, design: .monospaced))
                .foregroundColor(.gray)
            Text(v)
                .font(.system(size: 12, design: .monospaced))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func action(_ t: String, _ c: Color, _ fn: @escaping () -> Void) -> some View {
        Button(action: fn) {
            Text(t)
                .font(.system(size: 12, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
        }
        .buttonStyle(.bordered)
        .tint(c)
        .disabled(camBusy)
    }

    private func bigButton(_ t: String, _ c: Color, _ fn: @escaping () -> Void) -> some View {
        Button(action: fn) {
            Text(t)
                .font(.system(size: 17, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
        }
        .buttonStyle(.borderedProminent)
        .tint(c)
    }

    private func outlineButton(_ t: String, _ c: Color, _ fn: @escaping () -> Void) -> some View {
        Button(action: fn) {
            Text(t)
                .font(.system(size: 13, weight: .medium))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
        }
        .buttonStyle(.bordered)
        .tint(c)
    }

    // MARK: - derived

    private var displayKeys: [SensKey] {
        CameraBoost.keys.filter { values[$0.id] != nil }
    }

    private var ceilingNow: Double {
        displayKeys.first?.ceiling ?? 1.0
    }

    private var camStatusShort: String {
        games.isEmpty ? "no game found" : "\(games.count) found"
    }

    private func colorFor(_ v: Double, _ cap: Double) -> Color {
        if v > cap + 0.001 { return Color(red: 1.0, green: 0.5, blue: 0.3) }
        if v >= cap - 0.001 { return Color(red: 0.4, green: 1.0, blue: 0.6) }
        if v <= 0.001 { return Color(red: 0.5, green: 0.55, blue: 0.65) }
        return .white
    }

    private var dragBoostPct: Double {
        let c = DensityEngine.canvas(for: scale)
        return (Double(c.w) / Double(DensityEngine.defaultW)) - 1.0
    }

    private var dragBoostText: String {
        let p = dragBoostPct * 100
        return String(format: "%+.0f%%", p)
    }

    private var dragBoostColor: Color {
        if dragBoostPct > 0.02 { return Color(red: 0.4, green: 1.0, blue: 0.6) }
        if dragBoostPct < -0.02 { return Color(red: 1.0, green: 0.6, blue: 0.3) }
        return .white
    }

    private var scaleColor: Color {
        if scale < 0.995 { return Color(red: 0.4, green: 1.0, blue: 0.6) }
        if scale > 1.005 { return Color(red: 1.0, green: 0.7, blue: 0.3) }
        return .white
    }

    private var previewText: String {
        let c = DensityEngine.canvas(for: scale)
        return "→ canvas \(c.w)×\(c.h)   (default 750×1334)"
    }

    private func statusColor(_ s: String) -> Color {
        if s.hasPrefix("✓") || s.hasPrefix("Applied") { return Color(red: 0.4, green: 1.0, blue: 0.6) }
        if s.hasPrefix("✗") || s.lowercased().contains("fail") || s.lowercased().contains("not found") {
            return Color(red: 1.0, green: 0.45, blue: 0.45)
        }
        return Color(red: 0.7, green: 0.8, blue: 1.0)
    }

    // MARK: - actions

    private func boot() {
        scan()
        let p = DensityEngine.probe()
        probeDirect = p.direct
        probeMDC = p.mdc
        refreshCurrent()
        statusLine = "Ready / প্রস্তুত — Apply চাপুন, তারপর Respring"
    }

    private func scan() {
        camStatus = "Scanning… / খোঁজা হচ্ছে…"
        DispatchQueue.global(qos: .userInitiated).async {
            let found = CameraBoost.findGames()
            DispatchQueue.main.async {
                games = found
                if found.isEmpty {
                    camStatus = "✗ Free Fire not found / গেম পাওয়া যায়নি"
                } else {
                    selected = 0
                    loadValues()
                    camStatus = "✓ \(found.count) install(s) found / পাওয়া গেছে"
                }
                appendLog("scan: \(found.count) game container(s)")
            }
        }
    }

    private func loadValues() {
        guard games.indices.contains(selected) else { return }
        let url = games[selected].url
        DispatchQueue.global(qos: .userInitiated).async {
            let read = CameraBoost.readValues(url)
            DispatchQueue.main.async {
                var v: [String: Double] = [:]
                var c: [String: Double] = [:]
                for k in CameraBoost.keys {
                    if let got = read[k.id] {
                        v[k.id] = got.value
                        c[k.id] = k.ceiling
                    }
                }
                values = v
                ceilings = c
                if v.isEmpty {
                    camStatus = "⚠ prefs found but no sensitivity keys yet — open Free Fire's settings once\nপ্রিফ আছে কিন্তু কী নেই — গেমে সেটিংস একবার খুলুন"
                } else {
                    camStatus = "✓ \(v.count) keys read / কী পড়া হয়েছে"
                }
            }
        }
    }

    private func preset(_ v: Double) {
        for k in CameraBoost.keys where values[k.id] != nil {
            values[k.id] = min(v, k.ceiling)
        }
    }

    private func presetDefaults() {
        let d: [String: Double] = [
            "Sensitivity": 0.75, "Sensitivity1P": 0.75, "AuxAimSensitivity": 0.60,
            "ScopeSensitivity_1": 0.80, "ScopeSensitivity_1x": 0.80,
            "ScopeSensitivity_2": 0.70, "ScopeSensitivity_2x": 0.70,
            "ScopeSensitivity_4": 0.60, "ScopeSensitivity_4x": 0.60,
            "ScopeSensitivity_8": 0.50, "ScopeSensitivity_8x": 0.50,
        ]
        for (k, v) in d where values[k] != nil { values[k] = v }
    }

    private func applySens() {
        guard !camBusy else { return }
        guard games.indices.contains(selected) else {
            camStatus = "✗ no game selected / কোনো গেম নেই"
            return
        }
        let url = games[selected].url
        let payload = values
        camBusy = true
        camStatus = "Writing… / লেখা হচ্ছে…"

        DispatchQueue.global(qos: .userInitiated).async {
            // Free Fire writes its prefs on exit and would clobber this, so quit it first.
            let killed = CameraBoost.killGame()
            usleep(300_000)
            do {
                try CameraBoost.write(url: url, values: payload)
                DispatchQueue.main.async {
                    camStatus = "✓ written — reopen Free Fire / লেখা হয়েছে — গেম খুলুন"
                    appendLog("sens apply: \(payload.count) keys -> \(games[safe: selected]?.bundle ?? "?")"
                              + (killed.isEmpty ? "" : " (killed: \(killed.joined(separator: ",")))"))
                    loadValues()
                    camBusy = false
                }
            } catch let e as CameraBoost.WriteError {
                DispatchQueue.main.async {
                    camStatus = "✗ \(e.message)"
                    appendLog("sens apply failed: \(e.message)")
                    camBusy = false
                }
            } catch {
                DispatchQueue.main.async {
                    camStatus = "✗ \(error.localizedDescription)"
                    appendLog("sens apply failed: \(error.localizedDescription)")
                    camBusy = false
                }
            }
        }
    }

    private func quitGame() {
        camBusy = true
        DispatchQueue.global(qos: .userInitiated).async {
            let killed = CameraBoost.killGame()
            DispatchQueue.main.async {
                camStatus = killed.isEmpty
                    ? "✗ Free Fire not running / গেম চলছে না"
                    : "✓ quit: \(killed.joined(separator: ", ")) / বন্ধ হয়েছে"
                appendLog("kill: \(killed.isEmpty ? "nothing" : killed.joined(separator: ","))")
                camBusy = false
            }
        }
    }

    private func refreshCurrent() {
        if let c = DensityEngine.currentCanvas() {
            currentText = "\(c.w)×\(c.h)"
        } else {
            currentText = "750×1334 (default / ডিফল্ট)"
        }
    }

    private func appendLog(_ line: String) {
        let stamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        log = (log.isEmpty ? "" : log + "\n") + "[\(stamp)] \(line)"
    }

    private func applyScale(_ s: Double) {
        guard !busy else { return }
        busy = true
        dispStatus = "Applying… / প্রয়োগ হচ্ছে…"
        let m = method
        DispatchQueue.global(qos: .userInitiated).async {
            let outcome = DensityEngine.apply(scale: s, method: m)
            DispatchQueue.main.async {
                switch outcome {
                case .success(let via, let w, let h):
                    dispStatus = "✓ \(via) write — \(w)×\(h) — Respring দিন"
                    appendLog(String(format: "display apply %.2f× -> %d×%d via %@", s, w, h, via))
                    refreshCurrent()
                case .failure(let msg):
                    dispStatus = "✗ \(msg)"
                    appendLog("display failed: \(msg.replacingOccurrences(of: "\n", with: " | "))")
                }
                busy = false
            }
        }
    }

    private func reset() {
        guard !busy else { return }
        scale = 1.0
        applyScale(1.0)
    }

    private func respring() {
        guard !busy else { return }
        appendLog("respring / রিসপ্রিং")
        dispStatus = "Respringing… / রিসপ্রিং হচ্ছে…"
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.3) {
            Respring.perform()
        }
    }
}

extension Array {
    subscript(safe i: Int) -> Element? {
        indices.contains(i) ? self[i] : nil
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
