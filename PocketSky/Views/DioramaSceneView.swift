import SceneKit
import SwiftUI

struct DioramaSceneView: UIViewRepresentable {
    let controller: DioramaSceneController
    let worldID: DioramaWorldID
    let atmosphere: AtmosphereState
    let onTapEasterEgg: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(controller: controller, onTapEasterEgg: onTapEasterEgg)
    }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.scene = controller.scene
        view.delegate = controller
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
        view.rendersContinuously = true
        view.allowsCameraControl = false
        view.autoenablesDefaultLighting = false

        controller.attachedView = view

        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        pan.require(toFail: tap)
        view.addGestureRecognizer(tap)
        view.addGestureRecognizer(pan)

        controller.setWorld(worldID, atmosphere: atmosphere)
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        controller.attachedView = uiView
        controller.setWorld(worldID, atmosphere: atmosphere)
    }

    final class Coordinator: NSObject {
        let controller: DioramaSceneController
        let onTapEasterEgg: () -> Void

        init(controller: DioramaSceneController, onTapEasterEgg: @escaping () -> Void) {
            self.controller = controller
            self.onTapEasterEgg = onTapEasterEgg
        }

        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            let translation = gesture.translation(in: gesture.view)
            switch gesture.state {
            case .began, .changed:
                controller.setDragTilt(dx: translation.x, dy: translation.y)
            case .ended, .cancelled, .failed:
                controller.releaseDragTilt()
            default:
                break
            }
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            onTapEasterEgg()
        }
    }
}
