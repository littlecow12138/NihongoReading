import SwiftUI
import UIKit

/// Left-edge swipe-right back for pushed pages.
///
/// Settings, review, and note detail hide the system back button for a custom
/// `BackButton`. That turns off UIKit's interactive pop gesture. The earlier
/// restore tried to find `UINavigationController` from a background view and
/// re-enable that same recognizer, gated on `viewControllers.count > 1`.
/// SwiftUI `NavigationStack` can leave the system gesture disabled, reset the
/// delegate, or report a stack the helper never treats as poppable, so the
/// phone still could not swipe back.
///
/// This installs a `UIScreenEdgePanGestureRecognizer` on the window while a
/// pushed page is visible. A rightward swipe from the left edge follows the
/// finger, then pops with the same `dismiss()` as the custom back button.
private struct EdgeSwipeBackModifier: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    @State private var dragOffset: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .offset(x: dragOffset)
            .shadow(
                color: Color.black.opacity(dragOffset > 0 ? 0.14 : 0),
                radius: 10,
                x: -3,
                y: 0
            )
            .background {
                EdgeSwipeBackInstaller(
                    onChanged: { translation in
                        dragOffset = max(0, translation)
                    },
                    onEnded: { translation, velocity, width in
                        if translation > 80 || velocity > 700 {
                            withAnimation(.easeOut(duration: 0.18)) {
                                dragOffset = width
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                                dismiss()
                                dragOffset = 0
                            }
                        } else {
                            withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.86)) {
                                dragOffset = 0
                            }
                        }
                    },
                    onCancelled: {
                        withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.86)) {
                            dragOffset = 0
                        }
                    }
                )
            }
    }
}

private struct EdgeSwipeBackInstaller: UIViewControllerRepresentable {
    var onChanged: (CGFloat) -> Void
    var onEnded: (CGFloat, CGFloat, CGFloat) -> Void
    var onCancelled: () -> Void

    func makeUIViewController(context: Context) -> EdgeSwipeBackController {
        let controller = EdgeSwipeBackController()
        controller.onChanged = onChanged
        controller.onEnded = onEnded
        controller.onCancelled = onCancelled
        return controller
    }

    func updateUIViewController(_ controller: EdgeSwipeBackController, context: Context) {
        controller.onChanged = onChanged
        controller.onEnded = onEnded
        controller.onCancelled = onCancelled
        controller.attachIfNeeded()
    }
}

private final class EdgeSwipeBackController: UIViewController, UIGestureRecognizerDelegate {
    var onChanged: ((CGFloat) -> Void)?
    var onEnded: ((CGFloat, CGFloat, CGFloat) -> Void)?
    var onCancelled: (() -> Void)?

    private var gesture: UIScreenEdgePanGestureRecognizer?
    private weak var attachedView: UIView?
    private var attachAttempts = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        attachIfNeeded()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        attachIfNeeded()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        detach()
    }

    func attachIfNeeded() {
        guard gesture == nil else { return }
        guard let host = view.window ?? parent?.view.window else {
            guard attachAttempts < 12 else { return }
            attachAttempts += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                self?.attachIfNeeded()
            }
            return
        }
        attachAttempts = 0

        let pan = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.edges = .left
        pan.delegate = self
        pan.cancelsTouchesInView = true
        host.addGestureRecognizer(pan)
        gesture = pan
        attachedView = host
    }

    private func detach() {
        if let gesture, let attachedView {
            attachedView.removeGestureRecognizer(gesture)
        }
        gesture = nil
        attachedView = nil
    }

    @objc private func handlePan(_ gesture: UIScreenEdgePanGestureRecognizer) {
        let translation = gesture.translation(in: gesture.view).x
        let velocity = gesture.velocity(in: gesture.view).x
        let width = gesture.view?.bounds.width ?? 0

        switch gesture.state {
        case .began, .changed:
            onChanged?(translation)
        case .ended:
            onEnded?(translation, velocity, width)
        default:
            onCancelled?()
        }
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        true
    }
}

extension View {
    func edgeSwipeBack() -> some View {
        modifier(EdgeSwipeBackModifier())
    }
}
