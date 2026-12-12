import SwiftUI
import MetalKit
import simd

final class TouchMetalView: MTKView {
    var onTouch: ((SIMD2<Float>, Bool) -> Void)?
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { report(touches, active: true) }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { report(touches, active: true) }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { report(touches, active: false) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { report(touches, active: false) }
    private func report(_ touches: Set<UITouch>, active: Bool) {
        guard let point = touches.first?.location(in: self), bounds.height > 0 else { return }
        let aspect = Float(bounds.width / bounds.height)
        let x = Float(point.x / bounds.width) * 2 - 1
        let y = (1 - Float(point.y / bounds.height) * 2 - 0.08) / max(aspect, 0.01)
        onTouch?(SIMD2(x, y), active)
    }
}

struct UniverseView: UIViewRepresentable {
    @ObservedObject var controller: UniverseController
    @Environment(\.colorScheme) private var colorScheme
    func makeCoordinator() -> Coordinator { Coordinator(controller: controller) }
    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.backgroundColor = .clear
        let view = TouchMetalView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        view.translatesAutoresizingMaskIntoConstraints = false
        view.isMultipleTouchEnabled = false
        view.isAccessibilityElement = true
        view.accessibilityIdentifier = "universe-canvas"
        view.accessibilityLabel = "可触摸的星河"
        view.accessibilityHint = "按住并拖动，吸引或推开星尘。"
        container.addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            view.topAnchor.constraint(equalTo: container.topAnchor),
            view.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
        context.coordinator.install(view)
        return container
    }
    func updateUIView(_ uiView: UIView, context: Context) {
        let light = colorScheme == .light
        context.coordinator.renderer?.isLight = light
        guard controller.isLight != light else { return }
        DispatchQueue.main.async {
            if controller.isLight != light { controller.isLight = light }
        }
    }
    @MainActor final class Coordinator {
        private let controller: UniverseController
        private(set) var renderer: UniverseRenderer?
        init(controller: UniverseController) { self.controller = controller }
        func install(_ view: TouchMetalView) {
            renderer = controller.attach(view)
            view.onTouch = { [weak self] point, active in
                self?.renderer?.touch = point
                self?.renderer?.isInteracting = active
            }
            if renderer == nil {
                let label = UILabel()
                label.text = "此设备暂不支持 Metal\n可以浏览作品或恢复安全备份"
                label.textColor = .secondaryLabel
                label.textAlignment = .center
                label.numberOfLines = 0
                label.translatesAutoresizingMaskIntoConstraints = false
                view.addSubview(label)
                NSLayoutConstraint.activate([label.centerXAnchor.constraint(equalTo: view.centerXAnchor), label.centerYAnchor.constraint(equalTo: view.centerYAnchor)])
            }
        }
    }
}
