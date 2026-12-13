import Foundation
import CoreGraphics

// "Make my screen feel like <model>" — translated into numbers this phone can
// actually reach.
//
// iPhone 7 renders 375x667 logical points at 2x (750x1334 panel). A 15 Pro Max
// renders 430x932 points. Drag maps finger travel in POINTS, so a wider/taller
// point space is exactly what makes the camera feel faster.
//
// Two levers reach it:
//   1. canvas scale  — points = canvas / 2. Uniform zoom only, so it matches the
//                      X axis exactly and falls short on Y whenever the aspect
//                      ratio differs (16:9 panel vs 19.5:9 phone). That is
//                      geometry, not a bug.
//   2. sensitivity   — a scalar on rotation rate, covers the Y gap. The game
//                      clamps at MAX_SENSITIVITY = 1, so delivery is capped.

struct PhoneModel: Identifiable, Hashable {
    let id: String
    let name: String
    let points: CGSize      // logical points, portrait

    var w: Int { Int(points.width.rounded()) }
    var h: Int { Int(points.height.rounded()) }
}

enum ModelPreset {

    // This device. Every ratio below is measured against it.
    static let base = PhoneModel(id: "iphone7", name: "iPhone 7 / 8 / SE (you)", points: CGSize(width: 375, height: 667))

    static let models: [PhoneModel] = [
        base,
        PhoneModel(id: "8plus",     name: "iPhone 8 Plus",            points: CGSize(width: 414, height: 736)),
        PhoneModel(id: "x",         name: "iPhone X / XS / 11 Pro",   points: CGSize(width: 375, height: 812)),
        PhoneModel(id: "mini",      name: "iPhone 12/13 mini",        points: CGSize(width: 375, height: 812)),
        PhoneModel(id: "xr",        name: "iPhone XR / 11",           points: CGSize(width: 414, height: 896)),
        PhoneModel(id: "12",        name: "iPhone 12 / 13 / 14",      points: CGSize(width: 390, height: 844)),
        PhoneModel(id: "14pro",     name: "iPhone 14/15 Pro",         points: CGSize(width: 393, height: 852)),
        PhoneModel(id: "15promax",  name: "iPhone 12–16 Pro Max",     points: CGSize(width: 430, height: 932)),
        PhoneModel(id: "16",        name: "iPhone 16 / 16 Pro",       points: CGSize(width: 402, height: 874)),
        PhoneModel(id: "16promax",  name: "iPhone 16 Pro Max",        points: CGSize(width: 440, height: 956)),
    ]

    // Game's own general-sensitivity default, from the dump.
    static let defaultGeneral = 0.75
    static let ceiling = 1.0

    static func ratioX(_ m: PhoneModel) -> Double { Double(m.points.width  / base.points.width)  }
    static func ratioY(_ m: PhoneModel) -> Double { Double(m.points.height / base.points.height) }

    // Canvas scale whose horizontal point count matches the target exactly.
    // points = canvas/2, canvas = 750/scale  =>  scale = 375 / targetPoints.
    static func canvasScale(for m: PhoneModel) -> Double {
        let s = Double(base.points.width) / Double(m.points.width)
        return min(max(s, DensityEngine.minScale), DensityEngine.maxScale)
    }

    // What the canvas actually delivers on BOTH axes at that scale.
    static func canvasPoints(at scale: Double, for m: PhoneModel) -> (w: Int, h: Int) {
        let c = DensityEngine.canvas(for: scale)
        return (c.w / 2, c.h / 2)
    }

    // Sensitivity value that closes the Y gap the canvas cannot.
    // Wanted multiplier is the larger axis ratio; delivery is capped at the
    // game's own ceiling, so the shortfall is reported rather than hidden.
    static func sensitivityTarget(for m: PhoneModel) -> (want: Double, give: Double) {
        let factor = max(ratioX(m), ratioY(m))
        let want = defaultGeneral * factor
        return (want, min(want, ceiling))
    }

    static func deliveredBoost(_ give: Double) -> Double { give / defaultGeneral - 1.0 }
}
