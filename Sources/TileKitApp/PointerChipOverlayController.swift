import AppKit
import TileKit

/// Floating app chips around the pointer while Remplir… is active (idea 3).
@MainActor
final class PointerChipOverlayController {
    static let shared = PointerChipOverlayController()

    private var panels: [NSPanel] = []

    func hide() {
        for panel in panels { panel.orderOut(nil) }
        panels.removeAll()
    }

    func show(candidates: [DeskRecipeWindowCandidate], around point: NSPoint) {
        hide()
        guard !candidates.isEmpty else { return }
        let positions = PointerChipLayout.positions(
            count: candidates.count,
            centerX: point.x,
            centerY: point.y,
            radius: 78
        )
        for (candidate, pos) in zip(candidates, positions) {
            let size = NSSize(width: 88, height: 36)
            let origin = NSPoint(x: pos.x - size.width / 2, y: pos.y - size.height / 2)
            let panel = NSPanel(
                contentRect: NSRect(origin: origin, size: size),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isFloatingPanel = true
            panel.level = .floating
            panel.backgroundColor = .clear
            panel.isOpaque = false
            panel.hasShadow = true
            panel.ignoresMouseEvents = true
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            let label = NSTextField(labelWithString: candidate.ownerName)
            label.font = .systemFont(ofSize: 11, weight: .semibold)
            label.alignment = .center
            label.textColor = .labelColor
            label.frame = NSRect(origin: .zero, size: size)
            label.drawsBackground = true
            label.backgroundColor = NSColor.controlBackgroundColor.withAlphaComponent(0.92)
            label.wantsLayer = true
            label.layer?.cornerRadius = 8
            panel.contentView = label
            panel.orderFrontRegardless()
            panels.append(panel)
        }
    }
}
