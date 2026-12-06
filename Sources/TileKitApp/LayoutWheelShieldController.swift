import AppKit

/// Full-screen click shields under the wheel HUD so apps below don’t receive clicks.
@MainActor
final class LayoutWheelShieldController {
    static let shared = LayoutWheelShieldController()

    private var panels: [NSPanel] = []
    var onClick: (() -> Void)?

    func show() {
        hide()
        for screen in NSScreen.screens {
            let panel = NSPanel(
                contentRect: screen.frame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isFloatingPanel = true
            panel.level = .screenSaver - 1
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            panel.backgroundColor = NSColor.black.withAlphaComponent(0.10)
            panel.isOpaque = false
            panel.hasShadow = false
            panel.ignoresMouseEvents = false
            panel.acceptsMouseMovedEvents = false
            let view = ShieldView(frame: NSRect(origin: .zero, size: screen.frame.size))
            view.onMouseDown = { [weak self] in
                self?.onClick?()
            }
            panel.contentView = view
            panel.setFrame(screen.frame, display: true)
            panel.orderFrontRegardless()
            panels.append(panel)
        }
    }

    func hide() {
        for panel in panels {
            panel.orderOut(nil)
        }
        panels.removeAll()
    }
}

private final class ShieldView: NSView {
    var onMouseDown: (() -> Void)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        onMouseDown?()
    }

    override func rightMouseDown(with event: NSEvent) {
        onMouseDown?()
    }

    override func otherMouseDown(with event: NSEvent) {
        onMouseDown?()
    }
}
