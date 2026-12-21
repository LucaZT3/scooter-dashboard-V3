import SwiftUI

/// Halbkreis-Tacho: Striche alle 5, Zahlen alle 10, Nadel + farbiger Fortschrittsbogen.
struct SpeedGauge: View {
    let speed: Double
    let maxValue: Double

    var body: some View {
        GeometryReader { geo in
            let c = CGPoint(x: geo.size.width / 2, y: geo.size.height - 13)
            let r = min(geo.size.width / 2 - 8, geo.size.height - 26)
            ZStack {
                arc(c, r, to: maxValue)
                    .stroke(Color.primary.opacity(0.12), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                arc(c, r, to: min(max(speed, 0), maxValue))
                    .stroke(LinearGradient(colors: [.cyan, .blue, .purple], startPoint: .leading, endPoint: .trailing),
                            style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .shadow(color: .blue.opacity(0.55), radius: 8)

                ForEach(Array(stride(from: 0, through: Int(maxValue), by: 5)), id: \.self) { k in
                    let major = k % 10 == 0
                    Path { p in
                        p.move(to: pt(Double(k), r - (major ? 24 : 18), c))
                        p.addLine(to: pt(Double(k), r - 10, c))
                    }
                    .stroke(major ? Color.primary.opacity(0.9) : Color.secondary.opacity(0.6),
                            style: StrokeStyle(lineWidth: major ? 2.5 : 1.5, lineCap: .round))
                    if major {
                        Text("\(k)").font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .position(pt(Double(k), r - 44, c))
                    }
                }

                Path { p in
                    p.move(to: c)
                    p.addLine(to: pt(min(max(speed, 0), maxValue), r - 18, c))
                }
                .stroke(Color.primary, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                Circle().fill(Color.primary).frame(width: 18, height: 18).position(c)
                Circle().fill(Color(.systemBackground)).frame(width: 7, height: 7).position(c)
            }
        }
    }

    private func pt(_ v: Double, _ r: CGFloat, _ c: CGPoint) -> CGPoint {
        let t = Double.pi - (v / maxValue) * Double.pi
        return CGPoint(x: c.x + r * CGFloat(cos(t)), y: c.y - r * CGFloat(sin(t)))
    }

    private func arc(_ c: CGPoint, _ r: CGFloat, to v: Double) -> Path {
        Path { p in
            p.move(to: pt(0, r, c))
            guard v > 0 else { return }
            let steps = 80
            for i in 1...steps { p.addLine(to: pt(v * Double(i) / Double(steps), r, c)) }
        }
    }
}
