import AppKit
import Foundation

/// Compact monochrome layout glyphs for the menu bar list (~Rectangle size).
public enum LayoutMenuIcon {
    public static let defaultSize = NSSize(width: 22, height: 14)

    public static func image(
        for kind: LayoutKind,
        windowCount: Int = 4,
        mainRatio: Double = 0.6,
        size: NSSize = defaultSize
    ) -> NSImage {
        let count = max(1, min(windowCount == 0 ? 3 : windowCount, 6))
        let thumb = LayoutThumbnail.makeForDisplay(
            kind: kind,
            windowCount: count,
            aspectWidthOverHeight: Double(size.width / max(size.height, 1)),
            mainRatio: mainRatio,
            glyphWidth: Double(size.width)
        )
        let image = NSImage(size: size, flipped: false) { bounds in
            let desk = bounds.insetBy(dx: 0.5, dy: 0.5)
            NSColor.labelColor.withAlphaComponent(0.22).setStroke()
            let deskPath = NSBezierPath(roundedRect: desk, xRadius: 1.5, yRadius: 1.5)
            deskPath.lineWidth = 0.9
            deskPath.stroke()

            let pad: CGFloat = 1.6
            let inner = desk.insetBy(dx: pad, dy: pad)
            NSColor.labelColor.withAlphaComponent(0.92).setFill()
            if thumb.cells.isEmpty {
                NSBezierPath(roundedRect: inner, xRadius: 1, yRadius: 1).fill()
            } else {
                for cell in thumb.cells {
                    let flippedY = 1.0 - cell.y - cell.height
                    let rect = NSRect(
                        x: inner.minX + inner.width * cell.x,
                        y: inner.minY + inner.height * flippedY,
                        width: max(1, inner.width * cell.width - 0.5),
                        height: max(1, inner.height * cell.height - 0.5)
                    )
                    NSBezierPath(roundedRect: rect, xRadius: 0.8, yRadius: 0.8).fill()
                }
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
