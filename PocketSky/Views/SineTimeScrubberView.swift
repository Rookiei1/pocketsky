import SwiftUI

struct SineTimeScrubberView: View {
    let hour: Double
    let onScrub: (Double) -> Void
    let onScrubEnded: () -> Void

    private var normalizedProgress: Double {
        let shifted = (hour - 6.0).truncatingRemainder(dividingBy: 24.0)
        let positive = shifted < 0 ? shifted + 24.0 : shifted
        return positive / 24.0
    }

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                let w = max(geo.size.width, 1)
                let h = max(geo.size.height, 1)
                let midY = h * 0.56
                let amp = h * 0.34
                let prog = normalizedProgress
                let knobX = CGFloat(prog) * w
                let knobY = midY - CGFloat(sin(prog * Double.pi * 2.0)) * amp

                ZStack {
                    // Sine-wave daylight arc
                    Path { path in
                        let steps = 64
                        for i in 0...steps {
                            let t = Double(i) / Double(steps)
                            let x = CGFloat(t) * w
                            let y = midY - CGFloat(sin(t * Double.pi * 2.0)) * amp
                            if i == 0 {
                                path.move(to: CGPoint(x: x, y: y))
                            } else {
                                path.addLine(to: CGPoint(x: x, y: y))
                            }
                        }
                    }
                    .stroke(Color.white.opacity(0.42), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))

                    // Soft outer glow halo
                    Circle()
                        .fill(Color.white.opacity(0.24))
                        .frame(width: 24, height: 24)
                        .position(x: knobX, y: knobY)

                    // Crisp glowing sun/moon orb
                    Circle()
                        .fill(Color.white)
                        .frame(width: 13, height: 13)
                        .shadow(color: Color.white.opacity(0.85), radius: 7)
                        .position(x: knobX, y: knobY)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let ratio = max(0.0, min(1.0, Double(value.location.x / w)))
                            let newHour = (6.0 + ratio * 24.0).truncatingRemainder(dividingBy: 24.0)
                            onScrub(newHour)
                        }
                        .onEnded { _ in
                            onScrubEnded()
                        }
                )
            }
            .frame(height: 54)

            HStack {
                Text(L10n.string("6 AM"))
                Spacer()
                Text(L10n.string("Noon"))
                Spacer()
                Text(L10n.string("6 PM"))
                Spacer()
                Text(L10n.string("Midnight"))
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(Color.white.opacity(0.68))
        }
        // Keep physical left-to-right daylight curve synchronized with drag gesture in RTL locales
        .environment(\.layoutDirection, .leftToRight)
    }
}
