import AppKit
import TileKit

/// Full-screen translucent overlay showing proposed tile frames (no window mutation).
@MainActor
final class LayoutPreviewOverlayController {
    static let shared = LayoutPreviewOverlayController()

    private var panels: [NSPanel] = []
    private var labelPanel: NSPanel?

    func hide() {
        for panel in panels {
            panel.orderOut(nil)
        }
        panels.removeAll()
        labelPanel?.orderOut(nil)
        labelPanel = nil
    }

    func show(
        entries: [PreviewEntry],
        label: String,
        primaryMaxY: Double,
        mainOwnerName: String? = nil
    ) {
        hide()
        guard !entries.isEmpty else { return }

        let screens = NSScreen.screens
        for screen in screens {
            let panel = makePanel(frame: screen.frame)
            let host = PreviewCanvasView(
                entries: entries,
                screenFrame: screen.frame,
                primaryMaxY: primaryMaxY,
                mainOwnerName: mainOwnerName
            )
            host.frame = NSRect(origin: .zero, size: screen.frame.size)
            panel.contentView = host
            panel.orderFrontRegardless()
            panels.append(panel)
        }

        let mouse = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main {
            let chip = makeLabelChip(text: label, near: mouse, on: screen)
            chip.orderFrontRegardless()
            labelPanel = chip
        }
    }

    private func makePanel(frame: NSRect) -> NSPanel {
        let panel = NSPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.setFrame(frame, display: true)
        return panel
    }

    private func makeLabelChip(text: String, near point: NSPoint, on screen: NSScreen) -> NSPanel {
        let size = NSSize(width: 280, height: 40)
        let origin = NSPoint(
            x: min(max(point.x - size.width / 2, screen.visibleFrame.minX + 8),
                   screen.visibleFrame.maxX - size.width - 8),
            y: min(max(point.y + 36, screen.visibleFrame.minY + 8),
                   screen.visibleFrame.maxY - size.height - 8)
        )
        let panel = NSPanel(
            contentRect: NSRect(origin: origin, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .screenSaver
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        let label = NSTextField(labelWithString: text)
        let theme = WheelThemeStore.resolved()
        label.font = .systemFont(ofSize: 14, weight: .semibold)
        label.textColor = theme.previewLabelText
        label.alignment = .center
        label.frame = NSRect(x: 8, y: 0, width: size.width - 16, height: size.height)
        let box = NSView(frame: NSRect(origin: .zero, size: size))
        box.wantsLayer = true
        box.layer?.backgroundColor = theme.previewLabelBackground.cgColor
        box.layer?.cornerRadius = 10
        box.addSubview(label)
        panel.contentView = box
        return panel
    }
}

private final class PreviewCanvasView: NSView {
    private let entries: [PreviewEntry]
    private let screenFrame: NSRect
    private let primaryMaxY: Double
    private let mainOwnerName: String?

    init(
        entries: [PreviewEntry],
        screenFrame: NSRect,
        primaryMaxY: Double,
        mainOwnerName: String?
    ) {
        self.entries = entries
        self.screenFrame = screenFrame
        self.primaryMaxY = primaryMaxY
        self.mainOwnerName = mainOwnerName
        super.init(frame: .zero)
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        for entry in entries {
            let isMain = mainOwnerName.map {
                $0.localizedCaseInsensitiveCompare(entry.ownerName) == .orderedSame
            } ?? false
            let appKit = CoordinateConversion.appKitRect(fromCG: entry.proposed, primaryMaxY: primaryMaxY)
            let local = NSRect(
                x: appKit.x - screenFrame.origin.x,
                y: appKit.y - screenFrame.origin.y,
                width: appKit.width,
                height: appKit.height
            )
            let inset = local.insetBy(dx: 4, dy: 4)
            let path = NSBezierPath(roundedRect: inset, xRadius: 12, yRadius: 12)
            let theme = WheelThemeStore.resolved()
            (isMain ? theme.previewMainFill : theme.previewFill).setFill()
            path.fill()
            (isMain ? theme.previewMainStroke : theme.previewStroke).setStroke()
            path.lineWidth = isMain ? 3.5 : 2
            path.stroke()

            let icon = iconForOwner(entry.ownerName)
            let iconSize: CGFloat = min(36, min(inset.width, inset.height) * 0.28)
            let iconRect = NSRect(
                x: inset.midX - iconSize / 2,
                y: inset.midY + 6,
                width: iconSize,
                height: iconSize
            )
            icon.draw(in: iconRect)

            let title = entry.ownerName as NSString
            let badge = (isMain ? "MAIN · \(entry.ownerName)" : entry.ownerName) as NSString
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: isMain ? 13 : 12, weight: .bold),
                .foregroundColor: theme.previewLabelText,
            ]
            let textSize = badge.size(withAttributes: attrs)
            let textOrigin = NSPoint(
                x: inset.midX - textSize.width / 2,
                y: iconRect.minY - textSize.height - 8
            )
            let chip = CGRect(
                x: textOrigin.x - 10,
                y: textOrigin.y - 5,
                width: textSize.width + 20,
                height: textSize.height + 10
            )
            context.setFillColor(theme.previewLabelBackground.cgColor)
            let chipPath = CGPath(
                roundedRect: chip,
                cornerWidth: 8,
                cornerHeight: 8,
                transform: nil
            )
            context.addPath(chipPath)
            context.fillPath()
            badge.draw(at: textOrigin, withAttributes: attrs)
            _ = title
        }
    }

    private func iconForOwner(_ owner: String) -> NSImage {
        let apps = NSWorkspace.shared.runningApplications
        if let match = apps.first(where: {
            ($0.localizedName ?? "") == owner
        }), let icon = match.icon {
            let copy = icon.copy() as? NSImage ?? icon
            copy.size = NSSize(width: 64, height: 64)
            return copy
        }
        let fallback = NSImage(systemSymbolName: "app.fill", accessibilityDescription: owner)
            ?? NSImage(size: NSSize(width: 64, height: 64))
        return fallback
    }
}
