import AppKit
import Carbon.HIToolbox
import SwiftUI
import TileKit

/// Full Snap Assist HUD: fill-zone preview + candidate strip + keyboard (↑↓ 1–9 ⏎ Esc).
@MainActor
final class SnapAssistController {
    static let shared = SnapAssistController()

    private weak var model: AppModel?
    private var session: SnapAssistSession?
    private var panel: NSPanel?
    private var host: NSHostingView<SnapAssistHUDView>?
    private var keyMonitor: Any?
    private var onApply: ((UInt32, EdgeSnapZone, LayoutRect) -> Void)?

    func attach(model: AppModel, onApply: @escaping (UInt32, EdgeSnapZone, LayoutRect) -> Void) {
        self.model = model
        self.onApply = onApply
    }

    var isPresented: Bool { session?.isActive == true }

    func present(
        placedWindowID: UInt32,
        placedZone: EdgeSnapZone,
        screenAppKit: LayoutRect,
        candidates: [SnapAssistCandidate]
    ) {
        dismiss(hidePreview: true)
        var next = SnapAssistSession(
            placedWindowID: placedWindowID,
            placedZone: placedZone,
            screen: screenAppKit,
            candidates: candidates
        )
        guard next.isActive else { return }
        let actions = next.feed(.appear)
        session = next
        showPanel(for: next)
        installKeyMonitor()
        dispatch(actions)
    }

    func dismiss(hidePreview: Bool = true) {
        removeKeyMonitor()
        panel?.orderOut(nil)
        panel = nil
        host = nil
        session = nil
        if hidePreview {
            PlacementPreviewOverlayController.shared.hide()
        }
    }

    // MARK: - Session

    private func feed(_ event: SnapAssistEvent) {
        guard var active = session, active.isActive else { return }
        let actions = active.feed(event)
        session = active
        if active.isActive {
            refreshHUD(active)
        }
        dispatch(actions)
    }

    private func dispatch(_ actions: [SnapAssistAction]) {
        for action in actions {
            switch action {
            case let .showFillPreview(windowID, zone, screen):
                showFillPreview(windowID: windowID, zone: zone, screenAppKit: screen)
            case .hideFillPreview:
                PlacementPreviewOverlayController.shared.hide()
            case let .apply(windowID, zone, screen):
                onApply?(windowID, zone, screen)
            case .dismiss:
                dismiss(hidePreview: false)
            }
        }
    }

    private func showFillPreview(windowID: UInt32, zone: EdgeSnapZone, screenAppKit: LayoutRect) {
        let primaryMaxY = NSScreen.screens.map(\.frame.maxY).max() ?? 0
        let workCG = CoordinateConversion.cgRect(fromAppKit: screenAppKit, primaryMaxY: primaryMaxY)
        let proposed = RectangleSnap.frame(for: zone.snapAction, in: workCG)
        let owner = session?.candidates.first(where: { $0.windowID == windowID })?.ownerName ?? ""
        let scene = PlacementPreviewScene(
            current: proposed,
            proposed: proposed,
            ownerName: owner,
            label: RectangleSnap.displayLabel(for: zone.snapAction)
        )
        PlacementPreviewOverlayController.shared.show(scene: scene, primaryMaxY: primaryMaxY)
    }

    // MARK: - Panel

    private func showPanel(for session: SnapAssistSession) {
        let root = makeHUD(session)
        let hosting = NSHostingView(rootView: root)
        let size = NSSize(width: 340, height: min(420, 88 + CGFloat(session.candidates.count) * 52))
        let panel = SnapAssistKeyPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.becomesKeyOnlyIfNeeded = false
        panel.contentView = hosting
        panel.setFrameOrigin(pickerOrigin(fillZone: session.fillZone, screen: session.screen, size: size))
        panel.makeKeyAndOrderFront(nil)
        self.panel = panel
        self.host = hosting
    }

    private func refreshHUD(_ session: SnapAssistSession) {
        host?.rootView = makeHUD(session)
    }

    private func makeHUD(_ session: SnapAssistSession) -> SnapAssistHUDView {
        SnapAssistHUDView(
            session: session,
            onHighlight: { [weak self] index in self?.feed(.highlight(index: index)) },
            onSelectIndex: { [weak self] index in
                guard let self, let id = self.session?.candidates[safe: index]?.windowID else { return }
                self.feed(.pick(windowID: id))
            },
            onDismiss: { [weak self] in self?.feed(.cancel) }
        )
    }

    /// Sit the picker in the free half (Windows-style).
    private func pickerOrigin(fillZone: EdgeSnapZone, screen: LayoutRect, size: NSSize) -> NSPoint {
        let inset: CGFloat = 24
        let y = CGFloat(screen.y) + (CGFloat(screen.height) - size.height) / 2
        switch fillZone {
        case .leftHalf:
            return NSPoint(x: CGFloat(screen.x) + inset, y: y)
        case .rightHalf:
            return NSPoint(
                x: CGFloat(screen.x) + CGFloat(screen.width) - size.width - inset,
                y: y
            )
        default:
            return NSPoint(
                x: CGFloat(screen.x) + (CGFloat(screen.width) - size.width) / 2,
                y: y
            )
        }
    }

    // MARK: - Keyboard

    private func installKeyMonitor() {
        removeKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.session?.isActive == true else { return event }
            if self.handleKey(event) { return nil }
            return event
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
        }
        keyMonitor = nil
    }

    @discardableResult
    private func handleKey(_ event: NSEvent) -> Bool {
        switch Int(event.keyCode) {
        case kVK_Escape:
            feed(.cancel)
            return true
        case kVK_Return, kVK_ANSI_KeypadEnter:
            feed(.confirm)
            return true
        case kVK_UpArrow, kVK_LeftArrow:
            feed(.move(-1))
            return true
        case kVK_DownArrow, kVK_RightArrow, kVK_Tab:
            feed(.move(event.modifierFlags.contains(.shift) ? -1 : 1))
            return true
        case kVK_ANSI_1, kVK_ANSI_Keypad1: feed(.digit(1)); return true
        case kVK_ANSI_2, kVK_ANSI_Keypad2: feed(.digit(2)); return true
        case kVK_ANSI_3, kVK_ANSI_Keypad3: feed(.digit(3)); return true
        case kVK_ANSI_4, kVK_ANSI_Keypad4: feed(.digit(4)); return true
        case kVK_ANSI_5, kVK_ANSI_Keypad5: feed(.digit(5)); return true
        case kVK_ANSI_6, kVK_ANSI_Keypad6: feed(.digit(6)); return true
        case kVK_ANSI_7, kVK_ANSI_Keypad7: feed(.digit(7)); return true
        case kVK_ANSI_8, kVK_ANSI_Keypad8: feed(.digit(8)); return true
        case kVK_ANSI_9, kVK_ANSI_Keypad9: feed(.digit(9)); return true
        default:
            return false
        }
    }
}

// MARK: - HUD

private struct SnapAssistHUDView: View {
    var session: SnapAssistSession
    var onHighlight: (Int) -> Void
    var onSelectIndex: (Int) -> Void
    var onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L10n.t(.edgeSnapAssistTitle))
                    .font(.headline)
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.t(.close))
            }
            Text(L10n.t(.edgeSnapAssistDetail))
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(L10n.t(.edgeSnapAssistKeys))
                .font(.caption2)
                .foregroundStyle(.tertiary)

            ForEach(Array(session.candidates.enumerated()), id: \.element.id) { index, candidate in
                Button {
                    onSelectIndex(index)
                } label: {
                    HStack(spacing: 10) {
                        Text("\(index + 1)")
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 16)
                        Image(nsImage: Self.icon(for: candidate))
                            .resizable()
                            .frame(width: 28, height: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(candidate.ownerName)
                                .font(.body.weight(.medium))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            if !candidate.title.isEmpty {
                                Text(candidate.title)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        Spacer(minLength: 0)
                        if index == session.selectedIndex {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.tint)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(index == session.selectedIndex
                                  ? Color.accentColor.opacity(0.16)
                                  : Color.clear)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    if hovering { onHighlight(index) }
                }
                .accessibilityLabel("\(index + 1). \(candidate.ownerName)")
                .accessibilityAddTraits(index == session.selectedIndex ? .isSelected : [])
            }
        }
        .padding(14)
        .frame(width: 340, alignment: .topLeading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
        )
    }

    private static func icon(for candidate: SnapAssistCandidate) -> NSImage {
        if candidate.pid != 0,
           let app = NSRunningApplication(processIdentifier: candidate.pid),
           let icon = app.icon
        {
            icon.size = NSSize(width: 28, height: 28)
            return icon
        }
        if let bundle = ProcessBundleID.bundleID(for: candidate.pid),
           let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle)
        {
            let icon = NSWorkspace.shared.icon(forFile: url.path)
            icon.size = NSSize(width: 28, height: 28)
            return icon
        }
        return NSImage(systemSymbolName: "macwindow", accessibilityDescription: candidate.ownerName)
            ?? NSImage(size: NSSize(width: 28, height: 28))
    }
}

private final class SnapAssistKeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
