import SwiftUI

struct ContentView: View {
    @State private var scale: Double = 1.0
    @State private var method: WriteMethod = .auto
    @State private var busy = false
    @State private var statusLine: String = "Checking… / যাচাই হচ্ছে…"
    @State private var probeDirect: String = "—"
    @State private var probeMDC: String = "—"
    @State private var currentText: String = "—"
    @State private var log: String = ""

    var body: some View {
        ZStack {
            Color(red: 0.05, green: 0.05, blue: 0.07).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    currentCard
                    sliderCard
                    methodCard
                    buttons
                    probeCard
                    logCard
                }
                .padding(20)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear(perform: runProbe)
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Shahan Density")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text("শাহান ডেনসিটি")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(Color(red: 0.4, green: 0.8, blue: 1.0))
            Text("UI density via Display Zoom — 750×1334 panel unchanged\nডিসপ্লে জুম দিয়ে UI ঘনত্ব — প্যানেল রেজ্যুলিশন অপরিবর্তিত")
                .font(.system(size: 12))
                .foregroundColor(.gray)
                .lineSpacing(3)
        }
    }

    private var currentCard: some View {
        card {
            VStack(alignment: .leading, spacing: 6) {
                sectionLabel("Current canvas / বর্তমান ক্যানভাস")
                Text(currentText)
                    .font(.system(size: 18, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white)
            }
        }
    }

    private var sliderCard: some View {
        card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    sectionLabel("Scale / স্কেল")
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
    }

    private var methodCard: some View {
        card {
            VStack(alignment: .leading, spacing: 8) {
                sectionLabel("Write method / লেখার পদ্ধতি")
                Picker("method", selection: $method) {
                    Text("Auto / অটো").tag(WriteMethod.auto)
                    Text("Direct / সরাসরি").tag(WriteMethod.direct)
                    Text("MDC").tag(WriteMethod.mdc)
                }
                .pickerStyle(SegmentedPickerStyle())
            }
        }
    }

    private var buttons: some View {
        VStack(spacing: 10) {
            Button(action: { applyScale(scale) }) {
                Text("Apply / প্রয়োগ")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .disabled(busy)

            HStack(spacing: 10) {
                Button(action: respring) {
                    VStack(spacing: 2) {
                        Text("Respring").font(.system(size: 14, weight: .medium))
                        Text("রিসপ্রিং").font(.system(size: 11))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.bordered)
                .tint(.orange)

                Button(action: reset) {
                    VStack(spacing: 2) {
                        Text("Reset to Default").font(.system(size: 14, weight: .medium))
                        Text("ডিফল্টে ফিরুন").font(.system(size: 11))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.bordered)
                .tint(.red)
            }
            .disabled(busy)
        }
    }

    private var probeCard: some View {
        card {
            VStack(alignment: .leading, spacing: 6) {
                sectionLabel("Probe / পরীক্ষা")
                probeLine("iOS", DensityEngine.versionString())
                probeLine("Direct", probeDirect)
                probeLine("MDC", probeMDC)
                Divider().background(Color.white.opacity(0.15))
                Text(statusLine)
                    .font(.system(size: 12))
                    .foregroundColor(statusColor)
                    .lineSpacing(3)
            }
        }
    }

    private var logCard: some View {
        card {
            VStack(alignment: .leading, spacing: 6) {
                sectionLabel("Log / লগ")
                Text(log.isEmpty ? "—" : log)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(Color(red: 0.65, green: 0.7, blue: 0.78))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .lineLimit(14)
                    .lineSpacing(3)
            }
        }
    }

    // MARK: - Pieces

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(red: 0.10, green: 0.11, blue: 0.13))
            .cornerRadius(14)
    }

    private func sectionLabel(_ t: String) -> some View {
        Text(t)
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(Color(red: 0.55, green: 0.6, blue: 0.7))
    }

    private func probeLine(_ k: String, _ v: String) -> some View {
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

    private var scaleColor: Color {
        if scale < 0.995 { return Color(red: 0.4, green: 1.0, blue: 0.6) }
        if scale > 1.005 { return Color(red: 1.0, green: 0.7, blue: 0.3) }
        return .white
    }

    private var statusColor: Color {
        if statusLine.hasPrefix("✓") { return Color(red: 0.4, green: 1.0, blue: 0.6) }
        if statusLine.hasPrefix("✗") { return Color(red: 1.0, green: 0.45, blue: 0.45) }
        return Color(red: 0.7, green: 0.8, blue: 1.0)
    }

    private var previewText: String {
        let c = DensityEngine.canvas(for: scale)
        return "→ canvas \(c.w)×\(c.h)   (default 750×1334)"
    }

    // MARK: - Actions

    private func runProbe() {
        let p = DensityEngine.probe()
        probeDirect = p.direct
        probeMDC = p.mdc
        refreshCurrent()
        statusLine = "Ready / প্রস্তুত — Apply চাপুন, তারপর Respring"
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
        statusLine = "Applying… / প্রয়োগ হচ্ছে…"
        let m = method
        DispatchQueue.global(qos: .userInitiated).async {
            let outcome = DensityEngine.apply(scale: s, method: m)
            DispatchQueue.main.async {
                switch outcome {
                case .success(let via, let w, let h):
                    statusLine = "✓ \(via) write — \(w)×\(h) — Respring দিন / রিসপ্রিং দিন"
                    appendLog(String(format: "apply %.2f× → %d×%d via %@", s, w, h, via))
                    refreshCurrent()
                case .failure(let msg):
                    statusLine = "✗ \(msg)"
                    appendLog("apply failed: \(msg.replacingOccurrences(of: "\n", with: " | "))")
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
        statusLine = "Respringing… / রিসপ্রিং হচ্ছে…"
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.3) {
            Respring.perform()
        }
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
