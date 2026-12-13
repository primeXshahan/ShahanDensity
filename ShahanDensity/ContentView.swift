import SwiftUI

enum Tab: String, CaseIterable {
    case camera  = "Camera"
    case model   = "Model"
    case display = "Display"
    case status  = "Status"
}

struct ContentView: View {
    @State private var tab: Tab = .camera

    @State private var log: String = ""
    @State private var statusLine: String = "Ready / প্রস্তুত"
    @State private var shareLog = false

    // camera tab
    @State private var report: ScanReport?
    @State private var games: [FoundGame] = []
    @State private var selected: Int = 0
    @State private var values: [String: Double] = [:]
    @State private var perf: [String: Double] = [:]
    @State private var perfStatus = "—"
    @State private var camBusy = false
    @State private var camStatus = "Scanning for Free Fire… / খোঁজা হচ্ছে…"
    @State private var manualPick = ""
    @State private var canaryStatus = "—"

    // model tab
    @State private var modelIdx: Int = 7          // 15 Pro Max by default
    @State private var modelStatus = "—"

    // display tab
    @State private var scale: Double = 1.0
    @State private var aspectPreset: AspectPreset = .native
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
                case .model:   modelTab
                case .display: displayTab
                case .status:  statusTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            tabBar
        }
        .preferredColorScheme(.dark)
        .onAppear(perform: boot)
        .sheet(isPresented: $shareLog) {
            ShareSheet(items: [AppLog.shared.fileURL])
        }
    }

    // MARK: - chrome

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(Tab.allCases, id: \.self) { t in
                Button { tab = t } label: {
                    VStack(spacing: 3) {
                        Image(systemName: icon(t))
                            .font(.system(size: 16, weight: .semibold))
                        Text(title(t))
                            .font(.system(size: 9, weight: .medium))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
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
        case .model:   return "iphone"
        case .display: return "rectangle.3.group"
        case .status:  return "stethoscope"
        }
    }

    private func title(_ t: Tab) -> String {
        switch t {
        case .camera:  return "Camera"
        case .model:   return "Model"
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
                Text("v1.2")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(Color(red: 0.4, green: 0.5, blue: 0.6))
            }
            Text("শাহান ডেনসিটি — ক্যামেরা স্পিড, মডেল প্রিসেট ও ডিসপ্লে")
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

    private func note(_ t: String) -> some View {
        Text(t)
            .font(.system(size: 11))
            .foregroundColor(Color(red: 0.55, green: 0.6, blue: 0.7))
            .lineSpacing(3)
    }

    // MARK: - CAMERA

    private var cameraTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                brand

                card {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            label("Scan / স্ক্যান")
                            Spacer()
                            Button("Rescan / আবার") { scan() }
                                .font(.system(size: 11, weight: .semibold))
                                .buttonStyle(.bordered)
                                .tint(.cyan)
                        }

                        if let r = report {
                            Text(r.summary)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(r.matched.isEmpty
                                    ? Color(red: 1.0, green: 0.5, blue: 0.4)
                                    : Color(red: 0.4, green: 1.0, blue: 0.6))
                                .lineSpacing(3)

                            if !r.rootsTried.isEmpty {
                                note("roots tried:\n" + r.rootsTried.map { "  • \($0)" }.joined(separator: "\n"))
                            }
                            if !r.notes.isEmpty {
                                note(r.notes.map { "• \($0)" }.joined(separator: "\n"))
                            }
                            if !r.allBundleIds.isEmpty {
                                DisclosureGroup("All bundle ids seen (\(r.allBundleIds.count)) / সব আইডি") {
                                    ScrollView(.horizontal) {
                                        Text(r.allBundleIds.joined(separator: "\n"))
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundColor(.gray)
                                    }
                                    .frame(maxHeight: 140)
                                }
                                .font(.system(size: 11))
                                .tint(.cyan)
                            }
                        } else {
                            note("Not scanned yet / এখনো স্ক্যান হয়নি")
                        }
                    }
                }

                card {
                    VStack(alignment: .leading, spacing: 8) {
                        label("Game / গেম")
                        if games.isEmpty {
                            note("Free Fire পাওয়া যায়নি। গেমটা একবার খুলে বন্ধ করো, তারপর Rescan।\nFree Fire not found — launch it once, quit, then Rescan.")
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

                            HStack {
                                label("Manual / ম্যানুয়াল")
                                Spacer()
                                Button("Load manual id") { manualLoad() }
                                    .font(.system(size: 11, weight: .semibold))
                                    .buttonStyle(.bordered)
                                    .tint(.orange)
                            }
                            TextField("bundle id or plist name", text: $manualPick)
                                .font(.system(size: 11, design: .monospaced))
                                .textFieldStyle(.roundedBorder)
                                .autocapitalization(.none)
                                .disableAutocorrection(true)
                        }
                    }
                }

                if !games.isEmpty {
                    card {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                label("Values / মান")
                                Spacer()
                                Text(String(format: "ceiling %.1f (MAX_SENSITIVITY)", ModelPreset.ceiling))
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(Color(red: 0.6, green: 0.65, blue: 0.75))
                            }

                            if values.isEmpty {
                                note("কী পাওয়া যায়নি — গেমে সেটিংস একবার খুলে বন্ধ করো, তারপর Rescan।\nNo keys yet — open Free Fire's settings once, quit, Rescan.")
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

                            note("0.00 → 1.00 is the game's own range. Above 1.00 the dump says it clamps — harmless if ignored.\n১.০০ ছাড়া গেম ক্ল্যাম্প করতে পারে — তারও উপরে দিলে ক্ষতি নেই।")
                        }
                    }

                    card {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                action("MAX all / সব ম্যাক্স", .green) { preset(1.0) }
                                action("Dump defaults / ডিফল্ট", .gray) { presetDefaults() }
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

                perfCard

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
                note("এটা পর্দার সাইজ বদলায় — ওটাই বিনিময়। প্যানেল ৭৫০×১৩৩৪ থাকে, আইকন/টেক্সট ছোট-বড় হয়।\nChanges on-screen size — that is the trade. Panel stays 750×1334, icons/text shrink or grow.")
                Text(previewText)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(Color(red: 0.4, green: 1.0, blue: 0.6))
            }
        }
    }

    private var perfCard: some View {
        card {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    label("Performance / পারফরম্যান্স")
                    Spacer()
                    Button("Load / পড়ুন") { loadPerf() }
                        .font(.system(size: 11, weight: .semibold))
                        .buttonStyle(.bordered)
                        .tint(.cyan)
                }

                if perf.isEmpty {
                    note("কী পাওয়া যায়নি — গেম একবার খুলে বন্ধ করো, তারপর Load।\nNo keys — launch Free Fire once, quit, then Load.")
                } else {
                    ForEach(CameraBoost.perfKeys, id: \.id) { k in
                        HStack {
                            Text("\(k.label) / \(k.labelBn)")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.white)
                            Spacer()
                            Text(perf[k.id].map { String(format: "%.0f", $0) } ?? "—")
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundColor(perfColor(k))
                        }
                    }
                    HStack(spacing: 8) {
                        action("Smooth — no lag\nস্মুথ — ল্যাগ নেই", .green) {
                            applyPerf(["HighFPS": 1, "SmoothHighFrame": 1, "ShowShadow": 0])
                        }
                        action("Shadows on\nশ্যাডু চালু", .orange) {
                            applyPerf(["ShowShadow": 1])
                        }
                    }
                }

                Text(perfStatus)
                    .font(.system(size: 12))
                    .foregroundColor(statusColor(perfStatus))
                    .lineSpacing(3)

                note("Smooth = HighFPS 1 + SmoothHighFrame 1 + shadows off. Fewer draw calls, steadier frame time, no size change.\nস্মুথ = হাই এফপিএস চালু, শ্যাডু বন্ধ। সাইজ বদলায় না।")
            }
        }
    }

    // MARK: - MODEL

    private var modelTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                brand

                card {
                    VStack(alignment: .leading, spacing: 8) {
                        label("Target phone / লক্ষ্য ফোন")
                        Picker("", selection: $modelIdx) {
                            ForEach(Array(ModelPreset.models.enumerated()), id: \.offset) { i, m in
                                Text(m.name).tag(i)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(.cyan)

                        if let m = currentModel {
                            let rx = ModelPreset.ratioX(m)
                            let ry = ModelPreset.ratioY(m)
                            let sc = ModelPreset.canvasScale(for: m)
                            let cp = ModelPreset.canvasPoints(at: sc, for: m)
                            let sens = ModelPreset.sensitivityTarget(for: m)

                            VStack(alignment: .leading, spacing: 6) {
                                row("Target / লক্ষ্য", "\(m.w)×\(m.h) pts")
                                row("This phone / এই ফোন", "\(ModelPreset.base.w)×\(ModelPreset.base.h) pts")
                                row("Drag ratio X", String(format: "×%.3f  (%+.1f%%)", rx, (rx - 1) * 100))
                                row("Drag ratio Y", String(format: "×%.3f  (%+.1f%%)", ry, (ry - 1) * 100))
                                Divider().background(Color.white.opacity(0.15))
                                row("Canvas scale", String(format: "%.3f×", sc))
                                row("Canvas gives", "\(cp.w)×\(cp.h) pts")
                                row("X match", cp.w >= m.w ? "✓ exact" : "✗ short \(m.w - cp.w) pts")
                                row("Y match", cp.h >= m.h ? "✓ exact" : "✗ short \(m.h - cp.h) pts")
                                Divider().background(Color.white.opacity(0.15))
                                row("Sens want", String(format: "%.3f", sens.want))
                                row("Sens gives", String(format: "%.3f  (%+.0f%%)",
                                        sens.give, ModelPreset.deliveredBoost(sens.give) * 100))
                            }
                            .font(.system(size: 12, design: .monospaced))

                            if cp.h < m.h {
                                note("Y কম পাচ্ছে কারণ এই প্যানেল ১৬:৯, নতুন ফোন ১৯.৫:৯ — একটা স্কেল দিয়ে দুই অক্ষ মেলানো যায় না। ঘাটতি সেনসিটিভিটি দিয়ে পূরণ হয়।\nY falls short: 16:9 panel vs 19.5:9 phone. One scale cannot match both axes — sensitivity covers the gap.")
                            }
                        }
                    }
                }

                card {
                    VStack(alignment: .leading, spacing: 10) {
                        label("Apply preset / প্রিসেট প্রয়োগ")
                        HStack(spacing: 8) {
                            action("Sensitivity only\nশুধু সেনসিটিভিটি", .green) { applyModelSens() }
                            action("Canvas only\nশুধু ক্যানভাস", .cyan) { applyModelCanvas() }
                        }
                        action("Both — exact feel\nদুটোই — সম্পূর্ণ অনুভূতি", .blue) {
                            applyModelSens(); applyModelCanvas()
                        }
                        Text(modelStatus)
                            .font(.system(size: 12))
                            .foregroundColor(statusColor(modelStatus))
                            .lineSpacing(3)
                    }
                }

                card {
                    VStack(alignment: .leading, spacing: 6) {
                        label("Honest limits / সৎ সীমা")
                        note("• Sensitivity ১.০-এ ক্ল্যাম্প (MAX_SENSITIVITY = 1) — এর বেশি যাওয়া যায় না\n• Canvas সাইজ বদলায় — মডেল প্রিসেটের Canvas only / Both চাপলে আইকন ছোট হবে\n• গেমের কোডে ঢোকা যায় না, তাই সীমা নিজে বাড়ানো যায় না\n• সাইজ একেবারে রাখতে চাইলে শুধু Sensitivity only — সেটাই তোমার মূল অর্ডার")
                    }
                }

                Color.clear.frame(height: 6)
            }
            .padding(16)
        }
    }

    private var currentModel: PhoneModel? {
        ModelPreset.models[safe: modelIdx]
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
                        note("panel stays 750×1334 / প্যানেল অপরিবর্তিত")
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
                            Text("0.80× — ছোট আইকন,\nবেশি আইটেম, বেশি ড্র্যাগ")
                            Spacer()
                            Text("1.30× — বড় আইকন,\nকম আইটেম, কম ড্র্যাগ")
                                .multilineTextAlignment(.trailing)
                        }
                        .font(.system(size: 11))
                        .foregroundColor(.gray)
                        Text(previewText)
                            .font(.system(size: 13, design: .monospaced))
                            .foregroundColor(Color(red: 0.4, green: 1.0, blue: 0.6))
                    }
                }

                aspectCard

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

    private var aspectCard: some View {
        let target = aspectPreset.ratio
        let c = DensityEngine.canvas(for: scale, aspect: target)
        let widening = target / DensityEngine.defaultAspect - 1.0
        let live = DensityEngine.currentAspect() ?? DensityEngine.defaultAspect

        return card {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    label("iPad view / অ্যাসপেক্ট")
                    Spacer()
                    Text(String(format: "live %.3f", live))
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(live > DensityEngine.defaultAspect + 0.01
                            ? Color(red: 0.4, green: 1.0, blue: 0.6)
                            : Color(red: 0.6, green: 0.65, blue: 0.75))
                }

                Picker("", selection: $aspectPreset) {
                    ForEach(AspectPreset.allCases) { p in Text(p.rawValue).tag(p) }
                }
                .pickerStyle(.segmented)
                .tint(.cyan)

                Text("→ canvas \(c.w)×\(c.h)")
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundColor(Color(red: 0.4, green: 1.0, blue: 0.6))

                Text(String(format: "horizontal view %+.0f%% vs panel", widening * 100))
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundColor(widening > 0.01 ? Color(red: 0.4, green: 1.0, blue: 0.6)
                                   : widening < -0.01 ? Color(red: 1.0, green: 0.7, blue: 0.3)
                                   : .white)

                bigButton("Apply aspect / অ্যাসপেক্ট প্রয়োগ", .blue) { applyAspect() }

                note("iPad 4:3 = প্যানেলের চেয়ে চওড়া দৃশ্য — এটাই iPad view। 19.5:9 ওল্ট কাজ, চওড়া কমায়।\nSize DOES change — Reset to Default brings it back. If it letterboxes, that is the system refusing the aspect; Reset.")
            }
        }
    }

    private var aspectColor: Color {
        let live = DensityEngine.currentAspect() ?? DensityEngine.defaultAspect
        if live > DensityEngine.defaultAspect + 0.01 { return Color(red: 0.4, green: 1.0, blue: 0.6) }
        if live < DensityEngine.defaultAspect - 0.01 { return Color(red: 1.0, green: 0.7, blue: 0.3) }
        return .white
    }

    private func applyAspect() {
        let a = aspectPreset.ratio
        let (w, h) = DensityEngine.canvas(for: scale, aspect: a)
        AppLog.shared.line("aspect \(aspectPreset.rawValue) -> \(w)x\(h)")
        appendLog("aspect \(aspectPreset.rawValue) -> \(w)x\(h)")
        applyCanvas(w, h)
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
                        row("Games", games.isEmpty ? "none" : "\(games.count)")
                        row("Log", AppLog.shared.sizeString())
                        Divider().background(Color.white.opacity(0.15))
                        HStack {
                            label("Write test / লেখা পরীক্ষা")
                            Spacer()
                            Button("Run / চালান") { runCanary() }
                                .font(.system(size: 11, weight: .semibold))
                                .buttonStyle(.bordered)
                                .tint(.cyan)
                        }
                        Text(canaryStatus)
                            .font(.system(size: 12))
                            .foregroundColor(statusColor(canaryStatus))
                            .lineSpacing(3)
                        Divider().background(Color.white.opacity(0.15))
                        Text(statusLine)
                            .font(.system(size: 12))
                            .foregroundColor(statusColor(statusLine))
                            .lineSpacing(3)
                    }
                }

                card {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            label("Log / লগ")
                            Spacer()
                            Button("Share / শেয়ার") { shareLog = true }
                                .font(.system(size: 11, weight: .semibold))
                                .buttonStyle(.bordered)
                                .tint(.cyan)
                            Button("Clear") { AppLog.shared.clear(); log = "" }
                                .font(.system(size: 11, weight: .semibold))
                                .buttonStyle(.bordered)
                                .tint(.red)
                        }
                        Text(log.isEmpty ? "—" : log)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(Color(red: 0.65, green: 0.7, blue: 0.78))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .lineLimit(40)
                            .lineSpacing(3)
                        note("ফাইল: Documents/ShahanDensity.log — Share চাপলে পাঠানো যাবে।")
                    }
                }

                card {
                    VStack(alignment: .leading, spacing: 6) {
                        label("What ships / যা আছে")
                        note("• Sensitivity writer — size untouched\n  সেনসিটিভিটি লেখা — সাইজ বদলায় না\n• Model preset — per-phone point math\n  মডেল প্রিসেট — প্রতি ফোনের পয়েন্ট হিসাব\n• Drag boost / canvas — size does change\n  ড্র্যাগ বুস্ট / ক্যানভাস — সাইজ বদলায়\n• Display zoom density — Apply / Respring / Reset\n  ডিসপ্লে জুম ঘনত্ব\n• Verbose scan report + on-disk log\n  বিস্তারিত স্ক্যান রিপোর্ট আর লগ ফাইল")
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
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private func action(_ t: String, _ c: Color, _ fn: @escaping () -> Void) -> some View {
        Button(action: fn) {
            Text(t)
                .font(.system(size: 12, weight: .semibold))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
        }
        .buttonStyle(.bordered)
        .tint(c)
        .disabled(camBusy || busy)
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

    private func colorFor(_ v: Double, _ cap: Double) -> Color {
        if v > cap + 0.001 { return Color(red: 1.0, green: 0.5, blue: 0.3) }
        if v >= cap - 0.001 { return Color(red: 0.4, green: 1.0, blue: 0.6) }
        if v <= 0.001 { return Color(red: 0.5, green: 0.55, blue: 0.65) }
        return .white
    }

    private var dragBoostPct: Double {
        let c = DensityEngine.canvas(for: scale, aspect: aspectPreset.ratio)
        return (Double(c.w) / Double(DensityEngine.defaultW)) - 1.0
    }

    private var dragBoostText: String {
        String(format: "%+.0f%%", dragBoostPct * 100)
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
        let c = DensityEngine.canvas(for: scale, aspect: aspectPreset.ratio)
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
        let p = DensityEngine.probe()
        probeDirect = p.direct
        probeMDC = p.mdc
        refreshCurrent()
        statusLine = "Ready / প্রস্তুত"
        AppLog.shared.line("boot v1.2 ios=\(DensityEngine.versionString()) direct=\(p.direct) mdc=\(p.mdc)")
        log = AppLog.shared.tail()
        scan()
    }

    private func scan() {
        camStatus = "Scanning… / খোঁজা হচ্ছে…"
        DispatchQueue.global(qos: .userInitiated).async {
            let r = CameraBoost.scan()
            DispatchQueue.main.async {
                report = r
                games = r.matched
                if r.matched.isEmpty {
                    camStatus = "✗ Free Fire not found / গেম পাওয়া যায়নি"
                } else {
                    selected = 0
                    loadValues()
                    loadPerf()
                    camStatus = "✓ \(r.matched.count) install(s) found / পাওয়া গেছে"
                }
                let msg = "scan: \(r.summary)"
                AppLog.shared.line(msg)
                appendLog(msg)
            }
        }
    }

    private func manualLoad() {
        let raw = manualPick.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else {
            camStatus = "✗ type a bundle id first / আইডি লিখো"
            return
        }
        let stem = raw.hasSuffix(".plist") ? String(raw.dropLast(6)) : raw
        let fm = FileManager.default
        var found: URL?

        for dir in [CameraBoost.dataRoot, CameraBoost.globalPrefs] {
            guard let uuids = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            for u in uuids.prefix(CameraBoost.maxContainers) {
                let p = "\(dir)/\(u)/Library/Preferences/\(stem).plist"
                if fm.fileExists(atPath: p) { found = URL(fileURLWithPath: p); break }
                let p2 = "\(dir)/\(u)/\(stem).plist"
                if fm.fileExists(atPath: p2) { found = URL(fileURLWithPath: p2); break }
            }
            if found != nil { break }
        }

        if let f = found {
            let g = FoundGame(bundle: stem, label: CameraBoost.label(for: stem), url: f, container: "(manual)")
            games.insert(g, at: 0)
            selected = 0
            camStatus = "✓ manual load / ম্যানুয়াল লোড হয়েছে"
            AppLog.shared.line("manual load: \(stem) -> \(f.path)")
            appendLog("manual: \(stem)")
            loadValues()
        } else {
            camStatus = "✗ not found / পাওয়া যায়নি: \(stem)"
            AppLog.shared.line("manual miss: \(stem)")
            appendLog("manual miss: \(stem)")
        }
    }

    private func loadValues() {
        guard games.indices.contains(selected) else { return }
        let url = games[selected].url
        DispatchQueue.global(qos: .userInitiated).async {
            let read = CameraBoost.readValues(url)
            DispatchQueue.main.async {
                var v: [String: Double] = [:]
                for k in CameraBoost.keys {
                    if let got = read[k.id] { v[k.id] = got.value }
                }
                values = v
                if v.isEmpty {
                    camStatus = "⚠ prefs found but no sensitivity keys yet — open Free Fire's settings once\nপ্রিফ আছে কিন্তু কী নেই — গেমে সেটিংস একবার খুলুন"
                } else {
                    camStatus = "✓ \(v.count) keys read / কী পড়া হয়েছে"
                }
                AppLog.shared.line("read \(v.count) keys from \(games[safe: selected]?.bundle ?? "?")")
                appendLog("read \(v.count) keys")
            }
        }
    }

    private func preset(_ v: Double) {
        for k in CameraBoost.keys where values[k.id] != nil {
            values[k.id] = min(v, k.ceiling)
        }
        appendLog("preset \(v)")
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
        appendLog("dump defaults")
    }

    private func applySens() {
        guard !camBusy else { return }
        guard games.indices.contains(selected) else {
            camStatus = "✗ no game selected / কোনো গেম নেই"
            return
        }
        writeSens(values, tag: "manual")
    }

    private func applyModelSens() {
        guard let m = currentModel else { return }
        let sens = ModelPreset.sensitivityTarget(for: m)
        guard !games.isEmpty else {
            modelStatus = "✗ scan first — আগে Rescan দাও"
            return
        }
        // Only overwrite keys that exist; the camera tab is where missing keys
        // get created deliberately.
        guard !values.isEmpty else {
            modelStatus = "✗ no keys loaded — Rescan দাও"
            return
        }
        var payload: [String: Double] = [:]
        for k in CameraBoost.keys where values[k.id] != nil {
            payload[k.id] = min(sens.give, k.ceiling)
        }
        let msg = String(format: "model %@: sens -> %.3f (%d keys)", m.name, sens.give, payload.count)
        modelStatus = "Writing \(m.name)… / লেখা হচ্ছে…"
        AppLog.shared.line(msg)
        appendLog(msg)
        writeSens(payload, tag: "model \(m.name)") { ok in
            modelStatus = ok
                ? String(format: "✓ %@ sens %.3f — reopen Free Fire\nগেম খুলো", m.name, sens.give)
                : camStatus
        }
    }

    private func writeSens(_ payload: [String: Double], tag: String, done: ((Bool) -> Void)? = nil) {
        guard games.indices.contains(selected) else { done?(false); return }
        let url = games[selected].url
        camBusy = true
        camStatus = "Writing… / লেখা হচ্ছে…"

        DispatchQueue.global(qos: .userInitiated).async {
            let killed = CameraBoost.killGame()
            usleep(300_000)
            do {
                try CameraBoost.write(url: url, values: payload)
                DispatchQueue.main.async {
                    let msg = "✓ written \(tag): \(payload.count) keys -> \(games[safe: selected]?.bundle ?? "?")"
                        + (killed.isEmpty ? "" : " (killed: \(killed.joined(separator: ",")))")
                    camStatus = "✓ written — reopen Free Fire / লেখা হয়েছে — গেম খুলুন"
                    AppLog.shared.line(msg)
                    appendLog(msg)
                    loadValues()
                    camBusy = false
                    done?(true)
                }
            } catch let e as CameraBoost.WriteError {
                DispatchQueue.main.async {
                    camStatus = "✗ \(e.message)"
                    AppLog.shared.line("write failed \(tag): \(e.message)")
                    appendLog("failed: \(e.message)")
                    camBusy = false
                    done?(false)
                }
            } catch {
                DispatchQueue.main.async {
                    camStatus = "✗ \(error.localizedDescription)"
                    AppLog.shared.line("write failed \(tag): \(error.localizedDescription)")
                    appendLog("failed: \(error.localizedDescription)")
                    camBusy = false
                    done?(false)
                }
            }
        }
    }

    private func applyModelCanvas() {
        guard let m = currentModel else { return }
        let sc = ModelPreset.canvasScale(for: m)
        scale = sc
        aspectPreset = .native          // model math assumes the panel's own 16:9
        let msg = String(format: "model %@: canvas scale %.3f", m.name, sc)
        modelStatus = "Setting canvas… / ক্যানভাস বসানো হচ্ছে…"
        AppLog.shared.line(msg)
        appendLog(msg)
        applyScale(sc) { ok in
            let cp = ModelPreset.canvasPoints(at: sc, for: m)
            modelStatus = ok
                ? String(format: "✓ %@ canvas %d×%d pts — Respring দিন\nআইকন ছোট হবে", m.name, cp.w, cp.h)
                : dispStatus
        }
    }

    private func perfColor(_ k: CameraBoost.PerfKey) -> Color {
        guard let v = perf[k.id] else { return .gray }
        return Int(v) == k.value
            ? Color(red: 0.4, green: 1.0, blue: 0.6)
            : Color(red: 1.0, green: 0.7, blue: 0.3)
    }

    private func loadPerf() {
        guard games.indices.contains(selected) else {
            perfStatus = "✗ scan first / আগে Rescan"
            return
        }
        let url = games[selected].url
        let ids = CameraBoost.perfKeys.map { $0.id }
        DispatchQueue.global(qos: .utility).async {
            let r = CameraBoost.readIds(url, ids: ids)
            DispatchQueue.main.async {
                perf = r
                perfStatus = r.isEmpty
                    ? "⚠ no perf keys yet / পারফ কী নেই"
                    : "✓ \(r.count)/\(ids.count) keys read / কী পড়া হয়েছে"
                AppLog.shared.line("perf read \(r.count)/\(ids.count)")
                appendLog("perf: \(r.count)/\(ids.count) keys")
            }
        }
    }

    private func applyPerf(_ overrides: [String: Int]) {
        guard games.indices.contains(selected) else {
            perfStatus = "✗ scan first / আগে Rescan"
            return
        }
        var payload: [String: Double] = [:]
        for (k, v) in overrides { payload[k] = Double(v) }
        perfStatus = "Writing… / লেখা হচ্ছে…"
        AppLog.shared.line("perf apply \(payload)")
        writeSens(payload, tag: "perf") { ok in
            perfStatus = ok
                ? "✓ perf written — reopen Free Fire / লেখা হয়েছে, গেম খুলুন"
                : camStatus
            loadPerf()
        }
    }

    private func runCanary() {
        guard games.indices.contains(selected) else {
            canaryStatus = "✗ scan first / আগে Rescan"
            return
        }
        let url = games[selected].url
        canaryStatus = "Testing… / পরীক্ষা চলছে…"
        DispatchQueue.global(qos: .utility).async {
            let r = CameraBoost.probeWrite(url: url)
            DispatchQueue.main.async {
                canaryStatus = r
                AppLog.shared.line("canary: \(r)")
                appendLog("canary: \(r)")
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
                AppLog.shared.line("kill: \(killed.isEmpty ? "nothing" : killed.joined(separator: ","))")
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

    private func applyScale(_ s: Double, done: ((Bool) -> Void)? = nil) {
        let (w, h) = DensityEngine.canvas(for: s, aspect: aspectPreset.ratio)
        applyCanvas(w, h, done: done)
    }

    private func applyCanvas(_ w: Int, _ h: Int, done: ((Bool) -> Void)? = nil) {
        guard !busy else { done?(false); return }
        busy = true
        dispStatus = "Applying… / প্রয়োগ হচ্ছে…"
        let m = method
        DispatchQueue.global(qos: .userInitiated).async {
            let outcome = DensityEngine.apply(w: w, h: h, method: m)
            DispatchQueue.main.async {
                var ok = false
                switch outcome {
                case .success(let via, let ww, let hh):
                    ok = true
                    dispStatus = "✓ \(via) write — \(ww)×\(hh) — Respring দিন"
                    appendLog(String(format: "canvas apply %d×%d via %@", ww, hh, via))
                    AppLog.shared.line(String(format: "canvas apply %d×%d via %@", ww, hh, via))
                    refreshCurrent()
                case .failure(let msg):
                    dispStatus = "✗ \(msg)"
                    let flat = msg.replacingOccurrences(of: "\n", with: " | ")
                    appendLog("canvas failed: \(flat)")
                    AppLog.shared.line("canvas failed: \(flat)")
                }
                busy = false
                done?(ok)
            }
        }
    }

    private func reset() {
        guard !busy else { return }
        scale = 1.0
        aspectPreset = .native
        applyCanvas(DensityEngine.defaultW, DensityEngine.defaultH)
    }

    private func respring() {
        guard !busy else { return }
        appendLog("respring / রিসপ্রিং")
        AppLog.shared.line("respring")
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
