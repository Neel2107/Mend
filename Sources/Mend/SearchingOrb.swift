import AppKit
import SwiftUI

/// A compact dotted globe with a sweeping meridian for active search/work states.
/// Motion direction inspired by Thinking Orbs' `searching` state (MIT):
/// https://github.com/Jakubantalik/thinking-orbs
///
/// Drawn with Core Graphics: a SwiftUI `Canvas` starts a Metal renderer that
/// takes over 100 MB for this one small icon.
struct SearchingOrb: NSViewRepresentable {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeNSView(context: Context) -> SearchingOrbView {
        let view = SearchingOrbView()
        view.isAnimated = !reduceMotion
        return view
    }

    func updateNSView(_ view: SearchingOrbView, context: Context) {
        view.isAnimated = !reduceMotion
    }
}

final class SearchingOrbView: NSView {
    private static let frameInterval: TimeInterval = 1 / 30
    private static let stillTime: TimeInterval = 0.7

    private var timer: Timer?

    var isAnimated = true {
        didSet { updateTimer() }
    }

    var isAnimating: Bool { timer != nil }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateTimer()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    /// Runs only while the orb is in a window, so removing it stops the work.
    private func updateTimer() {
        guard isAnimated, window != nil else {
            timer?.invalidate()
            timer = nil
            needsDisplay = true
            return
        }
        guard timer == nil else { return }

        let timer = Timer(timeInterval: Self.frameInterval, repeats: true) { [weak self] timer in
            guard let self else {
                timer.invalidate()
                return
            }
            MainActor.assumeIsolated { self.needsDisplay = true }
        }
        timer.tolerance = Self.frameInterval / 10
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let time = isAnimated ? Date.timeIntervalSinceReferenceDate : Self.stillTime

        context.setFillColor(NSColor.labelColor.cgColor)
        for dot in OrbDot.globe(in: bounds.size, time: time) {
            context.setAlpha(min(dot.opacity, 0.96))
            context.fillEllipse(in: CGRect(
                x: dot.center.x - dot.radius,
                y: dot.center.y - dot.radius,
                width: dot.radius * 2,
                height: dot.radius * 2
            ))
        }
    }
}

private struct OrbDot {
    let center: CGPoint
    let depth: Double
    let radius: CGFloat
    let opacity: Double

    /// The globe's dots at `time`, farthest first, with the y axis pointing up.
    static func globe(in size: CGSize, time: TimeInterval) -> [OrbDot] {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let sphereRadius = min(size.width, size.height) * 0.43
        let spin = time * 0.72
        let scan = time * 3.1
        let tilt = 0.34

        var dots: [OrbDot] = []

        for latitudeIndex in -2...2 {
            let latitude = Double(latitudeIndex) * 0.48
            let longitudeCount = latitudeIndex == 0 ? 12 : (abs(latitudeIndex) == 1 ? 10 : 7)

            for longitudeIndex in 0..<longitudeCount {
                let longitude = (Double(longitudeIndex) / Double(longitudeCount)) * .pi * 2
                let cosLatitude = cos(latitude)
                let x = cosLatitude * cos(longitude)
                let y = sin(latitude)
                let z = cosLatitude * sin(longitude)

                let rotatedX = x * cos(spin) - z * sin(spin)
                let rotatedZ = x * sin(spin) + z * cos(spin)
                let projectedY = y * cos(tilt) - rotatedZ * sin(tilt)
                let depthZ = y * sin(tilt) + rotatedZ * cos(tilt)
                let depth = (depthZ + 1) / 2

                let scanDistance = wrappedAngle(longitude + spin - scan)
                let scanStrength = exp(-(scanDistance * scanDistance) / 0.11)
                    * max(0, depthZ)

                dots.append(
                    OrbDot(
                        center: CGPoint(
                            x: center.x + rotatedX * sphereRadius,
                            y: center.y + projectedY * sphereRadius
                        ),
                        depth: depthZ,
                        radius: 0.34 + (0.42 * depth) + (0.48 * scanStrength),
                        opacity: 0.16 + (0.34 * depth) + (0.46 * scanStrength)
                    )
                )
            }
        }

        return dots.sorted { $0.depth < $1.depth }
    }

    private static func wrappedAngle(_ angle: Double) -> Double {
        atan2(sin(angle), cos(angle))
    }
}
