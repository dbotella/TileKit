import AppKit
import SwiftUI
import TileKit

@MainActor
final class SelectorPanelController {
    static let shared = SelectorPanelController()

    private var panel: NSPanel?
    private var hosting: NSHostingView<LayoutSelectorView>?
    private var model: AppModel?
    private var previousApp: NSRunningApplication?
    private var escapeMonitor: Any?

    func attach(model: AppModel) {
        self.model = model
    }

    var isVisible: Bool {
        panel?.isVisible == true
    }

    func toggle() {
        if isVisible {
            hide()
        } else {
            show()
        }
    }

    func show() {
        guard let model else { return }
        previousApp = NSWorkspace.shared.frontmostApplication
        model.rememberFrontmostForMain(previousApp)
        // Discovery only — opening the selector must not apply or alter topology.
        model.prepareSelectorPresentation()
        let panel = ensurePanel(model: model)
        refreshRoot(model: model)
        position(panel)
        // Must become key so Esc is delivered to TileKit, not the app underneath.
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        installEscapeMonitor()
    }

    func hide() {
        removeEscapeMonitor()
        model?.showDiscoverySheet = false
        panel?.orderOut(nil)
        restorePreviousApp()
        model?.clearRememberedFrontmost()
    }

    private func restorePreviousApp() {
        guard let previousApp, previousApp.bundleIdentifier != Bundle.main.bundleIdentifier else {
            return
        }
        previousApp.activate()
        self.previousApp = nil
    }

    private func ensurePanel(model: AppModel) -> NSPanel {
        if let panel {
            return panel
        }
        let root = makeRoot(model: model)
        let host = NSHostingView(rootView: root)
        hosting = host
        let contentSize = Self.contentSize(for: NSScreen.main)
        host.frame = NSRect(origin: .zero, size: contentSize)

        let panel = NSPanel(
            contentRect: host.frame,
            // Not `.nonactivatingPanel`: Esc / keys must reach this window on every layout.
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.contentView = host
        panel.isMovableByWindowBackground = true
        panel.becomesKeyOnlyIfNeeded = false
        self.panel = panel
        return panel
    }

    private func refreshRoot(model: AppModel) {
        hosting?.rootView = makeRoot(model: model)
    }

    private func makeRoot(model: AppModel) -> LayoutSelectorView {
        LayoutSelectorView(
            model: model,
            onPick: { [weak self] _ in
                self?.hide()
            },
            compact: false,
            onDismiss: { [weak self] in
                self?.handleEscape()
            },
            showSuggestedList: true,
            showChrome: true,
            showCurrentCard: true,
            excludeSuggestedFromCategories: false,
            compactSuggestedRow: true
        )
    }

    /// Esc: close sheet first if open, otherwise close the panel — always.
    private func handleEscape() {
        guard let model else {
            hide()
            return
        }
        if model.showDiscoverySheet {
            model.showDiscoverySheet = false
            panel?.makeKey()
            return
        }
        if model.showWorkspaceComposer {
            model.showWorkspaceComposer = false
            panel?.makeKey()
            return
        }
        hide()
    }

    private func installEscapeMonitor() {
        removeEscapeMonitor()
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.isVisible else { return event }
            // 53 = Escape
            guard event.keyCode == 53 else { return event }
            self.handleEscape()
            return nil
        }
    }

    private func removeEscapeMonitor() {
        if let escapeMonitor {
            NSEvent.removeMonitor(escapeMonitor)
            self.escapeMonitor = nil
        }
    }

    private static func contentSize(for screen: NSScreen?) -> NSSize {
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let height = min(
            visible.height * SelectorLayoutMetrics.panelHeightRatio,
            SelectorLayoutMetrics.panelMaxHeight
        )
        return NSSize(width: SelectorLayoutMetrics.panelWidth, height: height)
    }

    private func position(_ panel: NSPanel) {
        guard let screen = NSScreen.main else { return }
        let visible = screen.visibleFrame
        let contentSize = Self.contentSize(for: screen)
        panel.setContentSize(contentSize)
        if let hosting = panel.contentView {
            hosting.frame = NSRect(origin: .zero, size: contentSize)
        }
        let origin = NSPoint(
            x: visible.midX - contentSize.width / 2,
            y: visible.midY - contentSize.height / 2
        )
        panel.setFrameOrigin(origin)
    }
}
