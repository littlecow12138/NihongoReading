import SwiftUI
import UIKit

/// Restores the iOS edge swipe-back gesture on pushed pages.
///
/// Settings, review, and note detail hide the system back button and draw a
/// custom `BackButton`. UIKit then disables `interactivePopGestureRecognizer`,
/// so the usual left-edge swipe no longer pops the page.
enum InteractivePopGesture {
    static func install(from view: UIView) {
        guard view.window != nil else { return }
        guard let navigationController = navigationController(from: view) else { return }
        guard let gesture = navigationController.interactivePopGestureRecognizer else { return }
        InteractivePopGestureDelegate.shared.navigationController = navigationController
        gesture.isEnabled = navigationController.viewControllers.count > 1
        gesture.delegate = InteractivePopGestureDelegate.shared
    }

    private static func navigationController(from view: UIView) -> UINavigationController? {
        var responder: UIResponder? = view
        while let current = responder {
            if let navigationController = current as? UINavigationController {
                return navigationController
            }
            if let viewController = current as? UIViewController,
               let navigationController = viewController.navigationController {
                return navigationController
            }
            responder = current.next
        }
        return nil
    }
}

private final class InteractivePopGestureDelegate: NSObject, UIGestureRecognizerDelegate {
    static let shared = InteractivePopGestureDelegate()
    weak var navigationController: UINavigationController?

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        (navigationController?.viewControllers.count ?? 0) > 1
    }
}

private final class InteractivePopGestureView: UIView {
    override func didMoveToWindow() {
        super.didMoveToWindow()
        InteractivePopGesture.install(from: self)
    }

    override func didMoveToSuperview() {
        super.didMoveToSuperview()
        InteractivePopGesture.install(from: self)
    }
}

private struct InteractivePopGestureEnabler: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let view = InteractivePopGestureView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        InteractivePopGesture.install(from: uiView)
    }
}

extension View {
    func enableInteractivePopGesture() -> some View {
        background(InteractivePopGestureEnabler())
    }
}
