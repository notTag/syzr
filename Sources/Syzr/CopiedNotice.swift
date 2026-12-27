import AppKit
import SwiftUI

final class CopiedNotice {
    private static let message = "Copied to clipboard!"
    private static let visibleSeconds: TimeInterval = 2
    private static let fadeSeconds: TimeInterval = 0.15
    private static let menuBarGap: CGFloat = 5
    private static let screenEdgeGap: CGFloat = 8

    private lazy var panel = makePanel()
    private var dismissal: Timer?

    func show(below statusButton: NSStatusBarButton) {
        guard let menuBarWindow = statusButton.window, let screen = menuBarWindow.screen ?? NSScreen.main else { return }
        panel.setFrameOrigin(panelOrigin(below: menuBarWindow.frame, on: screen.frame))
        panel.orderFrontRegardless()
        fadePanel(to: 1)
        announce()
        restartDismissal()
    }

    private func panelOrigin(below menuBarItem: CGRect, on screen: CGRect) -> CGPoint {
        let bubble = panel.frame.insetBy(dx: CopiedBubble.shadowMargin, dy: CopiedBubble.shadowMargin).size
        let leftmost = screen.minX + Self.screenEdgeGap
        let rightmost = screen.maxX - Self.screenEdgeGap - bubble.width
        let centered = menuBarItem.midX - bubble.width / 2
        let bubbleLeft = max(leftmost, min(centered, rightmost))
        let bubbleTop = min(menuBarItem.minY, screen.maxY) - Self.menuBarGap
        let bubbleBottom = bubbleTop - bubble.height
        return CGPoint(x: bubbleLeft - CopiedBubble.shadowMargin, y: bubbleBottom - CopiedBubble.shadowMargin)
    }

    private func restartDismissal() {
        dismissal?.invalidate()
        let timer = Timer(timeInterval: Self.visibleSeconds, repeats: false) { [weak self] _ in self?.dismiss() }
        RunLoop.main.add(timer, forMode: .common)
        dismissal = timer
    }

    private func dismiss() {
        dismissal = nil
        fadePanel(to: 0) { [weak self] in
            guard let self, dismissal == nil else { return }
            panel.orderOut(nil)
        }
    }

    private func fadePanel(to opacity: CGFloat, completion: (() -> Void)? = nil) {
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        NSAnimationContext.runAnimationGroup({ animation in
            animation.duration = reduceMotion ? 0 : Self.fadeSeconds
            panel.animator().alphaValue = opacity
        }, completionHandler: completion)
    }

    private func announce() {
        NSAccessibility.post(
            element: NSApp as Any,
            notification: .announcementRequested,
            userInfo: [
                .announcement: Self.message,
                .priority: NSAccessibilityPriorityLevel.high.rawValue,
            ]
        )
    }

    private func makePanel() -> NSPanel {
        let content = NSHostingView(rootView: CopiedBubble(message: Self.message))
        let panel = NSPanel(
            contentRect: CGRect(origin: .zero, size: content.fittingSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.contentView = content
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.alphaValue = 0
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.canHide = false
        return panel
    }
}

private struct CopiedBubble: View {
    static let shadowMargin: CGFloat = 12

    let message: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "checkmark").foregroundStyle(.green)
            Text(message)
        }
        .font(.callout)
        .fixedSize()
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .bubbleSurface()
        .padding(Self.shadowMargin)
    }
}
