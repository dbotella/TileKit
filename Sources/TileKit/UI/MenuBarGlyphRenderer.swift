import AppKit
import Foundation

public enum MenuBarGlyphState: Equatable, Sendable {
    case layout(LayoutKind)
    case unmanaged
    case daemonStopped
    case unavailable
}

/// Monochrome template icons for `NSStatusItem` / `MenuBarExtra` (light & dark).
public enum MenuBarGlyphRenderer {
    public static func image(
        state: MenuBarGlyphState,
        windowCount: Int,
        size: CGFloat = 18
    ) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size))
        image.lockFocus()
        defer {
            image.unlockFocus()
            image.isTemplate = true
        }

        NSColor.clear.setFill()
        NSRect(x: 0, y: 0, width: size, height: size).fill()

        let inset: CGFloat = 1.5
        let outer = NSRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
        let path = NSBezierPath(roundedRect: outer, xRadius: 2.5, yRadius: 2.5)
        NSColor.black.withAlphaComponent(0.9).setStroke()
        path.lineWidth = 1.2
        path.stroke()

        switch state {
        case .daemonStopped:
            // Slash across the frame.
            let slash = NSBezierPath()
            slash.move(to: NSPoint(x: outer.minX + 2, y: outer.minY + 2))
            slash.line(to: NSPoint(x: outer.maxX - 2, y: outer.maxY - 2))
            slash.lineWidth = 1.4
            slash.stroke()
        case .unavailable:
            let dot = NSRect(
                x: outer.midX - 1.5,
                y: outer.midY - 1.5,
                width: 3,
                height: 3
            )
            NSBezierPath(ovalIn: dot).fill()
        case .unmanaged:
            let inner = outer.insetBy(dx: 3, dy: 3)
            let dash = NSBezierPath(roundedRect: inner, xRadius: 1.5, yRadius: 1.5)
            let pattern: [CGFloat] = [2, 1.5]
            pattern.withUnsafeBufferPointer { buf in
                dash.setLineDash(buf.baseAddress, count: 2, phase: 0)
            }
            dash.lineWidth = 1
            dash.stroke()
        case .layout(let kind):
            let count = max(1, min(windowCount == 0 ? schematicCount(for: kind) : windowCount, 6))
            let thumb = LayoutThumbnail.makeForDisplay(
                kind: kind,
                windowCount: count,
                aspectWidthOverHeight: 1.6,
                glyphWidth: Double(size)
            )
            let pad: CGFloat = 3
            let area = outer.insetBy(dx: pad, dy: pad)
            if thumb.cells.isEmpty {
                NSColor.black.withAlphaComponent(0.35).setFill()
                NSBezierPath(roundedRect: area, xRadius: 1, yRadius: 1).fill()
            } else {
                for cell in thumb.cells {
                    let rect = NSRect(
                        x: area.minX + area.width * cell.x,
                        y: area.maxY - area.height * (cell.y + cell.height),
                        width: max(1.5, area.width * cell.width - 0.6),
                        height: max(1.5, area.height * cell.height - 0.6)
                    )
                    NSColor.black.withAlphaComponent(0.85).setFill()
                    NSBezierPath(roundedRect: rect, xRadius: 1, yRadius: 1).fill()
                }
            }
        }

        // Force bitmap representation for template rendering.
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:])
        else {
            return image
        }
        let out = NSImage(data: png) ?? image
        out.isTemplate = true
        out.size = NSSize(width: size, height: size)
        return out
    }

    private static func schematicCount(for kind: LayoutKind) -> Int {
        switch kind {
        case .monocle, .stack: return 1
        case .columns, .rows, .mainLeft, .mainRight, .mainTop, .mainBottom, .twoThirdsLeft, .twoThirdsRight:
            return 2
        case .quarters: return 4
        default: return 3
        }
    }
}
