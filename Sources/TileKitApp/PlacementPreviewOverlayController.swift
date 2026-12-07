import AppKit
import TileKit

/// macOS-style single-zone placement preview (not a tiling grid).
/// Panels are reused across pointer moves — recreating full-screen windows every
/// mouseMoved was killing the SkyLight connection (CGSConnection dead / crash).
@MainActor
final class PlacementPreviewOverlayController {
    static let shared = PlacementPreviewOverlayController()

    private var panels: [NSPanel] = []
    private var canvases: [PlacementPreviewCanvasView] = []
    private var lastPrimaryMaxY: Double = 0

    func hide() {
        for panel in panels {
            panel.orderOut(nil)
        }
        // Keep panels alive for reuse; just hide.
        for canvas in canvases {
            canvas.clear()
        }
    }

    func teardown() {
        hide()
        for panel in panels {
            panel.close()
        }
        panels.removeAll()
        canvases.removeAll()
    }

    func show(scene: PlacementPreviewScene, primaryMaxY: Double) {
        lastPrimaryMaxY = primaryMaxY
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return }

        ensurePanels(for: screens, primaryMaxY: primaryMaxY)

        for (index, canvas) in canvases.enumerated() {
            guard index < screens.count else { break }
            canvas.update(
                scene: scene,
                screenFrame: screens[index].frame,
                primaryMaxY: primaryMaxY
            )
            if index < panels.count {
                panels[index].orderFrontRegardless()
            }
        }
    }

    private func ensurePanels(for screens: [NSScreen], primaryMaxY: Double) {
        if panels.count == screens.count,
           zip(panels, screens).allSatisfy({ abs($0.0.frame.width - $0.1.frame.width) < 1
                && abs($0.0.frame.height - $0.1.frame.height) < 1 }) {
            return
        }
        teardown()
        for screen in screens {
            let panel = makePanel(frame: screen.frame)
            let host = PlacementPreviewCanvasView(
                scene: nil,
                screenFrame: screen.frame,
                primaryMaxY: primaryMaxY
            )
            host.frame = NSRect(origin: .zero, size: screen.frame.size)
            panel.contentView = host
            panels.append(panel)
            canvases.append(host)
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
        // Below screenSaver — avoids competing with the HUD and thrashing WindowServer.
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.setFrame(frame, display: true)
        return panel
    }
}

private final class PlacementPreviewCanvasView: NSView {
    private var scene: PlacementPreviewScene?
    private var screenFrame: NSRect
    private var primaryMaxY: Double
    private var cachedIconOwner: String?
    private var cachedIcon: NSImage?

    init(scene: PlacementPreviewScene?, screenFrame: NSRect, primaryMaxY: Double) {
        self.scene = scene
        self.screenFrame = screenFrame
        self.primaryMaxY = primaryMaxY
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func clear() {
        scene = nil
        needsDisplay = true
    }

    func update(scene: PlacementPreviewScene, screenFrame: NSRect, primaryMaxY: Double) {
        self.scene = scene
        self.screenFrame = screenFrame
        self.primaryMaxY = primaryMaxY
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let scene else { return }
        let theme = WheelThemeStore.resolved()

        drawDashedOutline(
            cgRect: scene.current,
            color: theme.previewStroke.withAlphaComponent(0.7),
            lineWidth: 1.5
        )

        if scene.unavailable {
            return
        }

        if let remainder = scene.remainderFrame, scene.remainderCount > 0 {
            drawFilledZone(
                cgRect: remainder,
                fill: NSColor.black.withAlphaComponent(0.22),
                stroke: theme.previewStroke.withAlphaComponent(0.35),
                corner: 14
            )
            drawCenteredCaption(
                in: remainder,
                text: otherWindowsCaption(scene.remainderCount),
                theme: theme,
                secondary: true
            )
        }

        if let proposed = scene.proposed {
            drawFilledZone(
                cgRect: proposed,
                fill: theme.previewMainFill.withAlphaComponent(0.45),
                stroke: theme.previewMainStroke,
                corner: 16
            )
            drawCenteredContent(scene: scene, in: proposed, theme: theme)
        }
    }

    private func otherWindowsCaption(_ count: Int) -> String {
        L10n.t(.placementOtherWindows, count)
    }

    private func drawCenteredContent(
        scene: PlacementPreviewScene,
        in cgRect: LayoutRect,
        theme: WheelTheme
    ) {
        let local = localRect(fromCG: cgRect)
        guard local.width > 40, local.height > 40 else { return }

        let icon = iconForOwner(scene.ownerName)
        let iconSize = min(48, min(local.width, local.height) * 0.22)
        let iconRect = NSRect(
            x: local.midX - iconSize / 2,
            y: local.midY + 10,
            width: iconSize,
            height: iconSize
        )
        icon.draw(in: iconRect)

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 14, weight: .semibold),
            .foregroundColor: theme.previewLabelText,
        ]
        let text = scene.label as NSString
        let textSize = text.size(withAttributes: attrs)
        let origin = NSPoint(
            x: local.midX - textSize.width / 2,
            y: iconRect.minY - textSize.height - 10
        )
        let chip = CGRect(
            x: origin.x - 12,
            y: origin.y - 6,
            width: textSize.width + 24,
            height: textSize.height + 12
        )
        if let context = NSGraphicsContext.current?.cgContext {
            context.setFillColor(theme.previewLabelBackground.cgColor)
            context.addPath(
                CGPath(roundedRect: chip, cornerWidth: 10, cornerHeight: 10, transform: nil)
            )
            context.fillPath()
        }
        text.draw(at: origin, withAttributes: attrs)
    }

    private func drawCenteredCaption(
        in cgRect: LayoutRect,
        text: String,
        theme: WheelTheme,
        secondary: Bool
    ) {
        let local = localRect(fromCG: cgRect)
        guard local.width > 60, local.height > 28 else { return }
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: theme.previewLabelText.withAlphaComponent(secondary ? 0.75 : 1),
        ]
        let ns = text as NSString
        let size = ns.size(withAttributes: attrs)
        let origin = NSPoint(x: local.midX - size.width / 2, y: local.midY - size.height / 2)
        ns.draw(at: origin, withAttributes: attrs)
    }

    private func drawFilledZone(
        cgRect: LayoutRect,
        fill: NSColor,
        stroke: NSColor,
        corner: CGFloat
    ) {
        let local = localRect(fromCG: cgRect).insetBy(dx: 3, dy: 3)
        let path = NSBezierPath(roundedRect: local, xRadius: corner, yRadius: corner)
        fill.setFill()
        path.fill()
        stroke.setStroke()
        path.lineWidth = 2.5
        path.stroke()
    }

    private func drawDashedOutline(cgRect: LayoutRect, color: NSColor, lineWidth: CGFloat) {
        let local = localRect(fromCG: cgRect).insetBy(dx: 2, dy: 2)
        let path = NSBezierPath(roundedRect: local, xRadius: 10, yRadius: 10)
        color.setStroke()
        let pattern: [CGFloat] = [6, 4]
        path.setLineDash(pattern, count: pattern.count, phase: 0)
        path.lineWidth = lineWidth
        path.stroke()
    }

    private func localRect(fromCG cg: LayoutRect) -> NSRect {
        let appKit = CoordinateConversion.appKitRect(fromCG: cg, primaryMaxY: primaryMaxY)
        return NSRect(
            x: appKit.x - screenFrame.origin.x,
            y: appKit.y - screenFrame.origin.y,
            width: appKit.width,
            height: appKit.height
        )
    }

    private func iconForOwner(_ owner: String) -> NSImage {
        if cachedIconOwner == owner, let cachedIcon {
            return cachedIcon
        }
        let apps = NSWorkspace.shared.runningApplications
        let image: NSImage
        if let match = apps.first(where: { ($0.localizedName ?? "") == owner }),
           let icon = match.icon {
            let copy = icon.copy() as? NSImage ?? icon
            copy.size = NSSize(width: 64, height: 64)
            image = copy
        } else {
            image = NSImage(systemSymbolName: "app.fill", accessibilityDescription: owner)
                ?? NSImage(size: NSSize(width: 64, height: 64))
        }
        cachedIconOwner = owner
        cachedIcon = image
        return image
    }
}
