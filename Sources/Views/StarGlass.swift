import SwiftUI

extension View {
    @ViewBuilder func starGlass(cornerRadius: CGFloat = 26) -> some View {
        if #available(iOS 26.0, *) { self.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius)) }
        else { self.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)).overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).stroke(.white.opacity(0.17), lineWidth: 0.7)) }
    }
}

struct MiniGalaxy: View {
    let kind: SceneKind
    let hue: Double
    var body: some View {
        Canvas { context, size in
            for index in 0..<720 {
                let a = pseudo(index, salt: 1), b = pseudo(index, salt: 3), c = pseudo(index, salt: 7)
                let radius = 0.04 + pow(a, 0.7) * 0.94
                let arm = floor(b * 3) * 2.094
                let angle = kind == .halo ? b * 6.283 : arm + radius * 6.4 + (c - 0.5) * 0.7
                let r = kind == .halo ? 0.72 + (a - 0.5) * 0.15 : radius
                let twin = kind == .binary ? (index % 2 == 0 ? -0.38 : 0.38) : 0
                let x = size.width * (0.5 + twin + cos(angle) * r * (kind == .binary ? 0.22 : 0.42))
                let y = size.height * (0.52 + sin(angle) * r * 0.57)
                let side = 0.55 + c * 1.35
                let rect = CGRect(x: x - side / 2, y: y - side / 2, width: side, height: side)
                let color = Color(hue: (0.51 + hue * 0.4 + c * 0.24).truncatingRemainder(dividingBy: 1), saturation: 0.6, brightness: 1)
                context.fill(Path(ellipseIn: rect), with: .color(color.opacity(0.3 + c * 0.7)))
            }
            let glow = CGRect(x: size.width * 0.45, y: size.height * 0.43, width: size.width * 0.1, height: size.height * 0.16)
            context.fill(Path(ellipseIn: glow), with: .radialGradient(Gradient(colors: [.white, .cyan.opacity(0.4), .clear]), center: CGPoint(x: size.width / 2, y: size.height / 2), startRadius: 0, endRadius: size.width * 0.13))
        }
    }
    private func pseudo(_ value: Int, salt: Int) -> Double { let x = sin(Double(value * 127 + salt * 311)) * 43758.5453; return x - x.rounded(.down) }
}
