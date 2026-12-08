import AppKit
import Foundation

public enum MenuBarGlyphState: Equatable, Sendable {
    case layout(LayoutKind)
    case unmanaged
    case daemonStopped
    case unavailable
    /// Master enable off — distinct from unmanaged (dashed) and daemonStopped (slash).
    case paused
}

/// Monochrome template icons for `NSStatusItem` / `MenuBarExtra` (light & dark).
/// When `attentionCount > 0`, returns a non-template composite with a red numeric badge
/// (HotkeyClash pattern) so the alert remains visible on light and dark menu bars.
public enum MenuBarGlyphRenderer {
    public static func image(
        state: MenuBarGlyphState,
        windowCount: Int,
        size: CGFloat = 18,
        attentionCount: Int = 0
    ) -> NSImage {
        let base = renderTemplate(state: state, windowCount: windowCount, size: size)
        guard attentionCount > 0 else { return base }
        return badge(base, count: attentionCount, size: size)
    }

    private static func renderTemplate(
        state: MenuBarGlyphState,
        windowCount: Int,
        size: CGFloat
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
        case .paused:
            // Two vertical pause bars.
            let barWidth = max(1.5, outer.width * 0.18)
            let gap = max(1.2, outer.width * 0.14)
            let barHeight = outer.height * 0.55
            let barY = outer.midY - barHeight / 2
            let leftX = outer.midX - gap / 2 - barWidth
            let rightX = outer.midX + gap / 2
            NSColor.black.withAlphaComponent(0.9).setFill()
            NSBezierPath(roundedRect: NSRect(x: leftX, y: barY, width: barWidth, height: barHeight), xRadius: 0.8, yRadius: 0.8).fill()
            NSBezierPath(roundedRect: NSRect(x: rightX, y: barY, width: barWidth, height: barHeight), xRadius: 0.8, yRadius: 0.8).fill()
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

    /// Composite glyph + red count badge (non-template so the badge stays red).
    private static func badge(_ base: NSImage, count: Int, size: CGFloat) -> NSImage {
        let canvas = max(size, 22)
        let image = NSImage(size: NSSize(width: canvas, height: canvas), flipped: false) { rect in
            let glyphColor = NSColor.controlTextColor
            let glyphSize = NSSize(width: size, height: size)
            let glyphOrigin = NSPoint(
                x: rect.minX + (rect.width - glyphSize.width) / 2,
                y: rect.minY + (rect.height - glyphSize.height) / 2
            )
            let tinted = NSImage(size: glyphSize, flipped: false) { glyphRect in
                base.draw(in: glyphRect)
                glyphColor.set()
                glyphRect.fill(using: .sourceAtop)
                return true
            }
            tinted.draw(in: NSRect(origin: glyphOrigin, size: glyphSize))

            let label = count > 9 ? "9+" : "\(count)"
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 8, weight: .bold),
                .foregroundColor: NSColor.white,
            ]
            let text = NSAttributedString(string: label, attributes: attrs)
            let textSize = text.size()
            let badgeDiameter = max(10, max(textSize.width, textSize.height) + 4)
            let badgeRect = NSRect(
                x: rect.maxX - badgeDiameter,
                y: rect.maxY - badgeDiameter,
                width: badgeDiameter,
                height: badgeDiameter
            )
            NSColor.systemRed.setFill()
            NSBezierPath(ovalIn: badgeRect).fill()
            let textOrigin = NSPoint(
                x: badgeRect.midX - textSize.width / 2,
                y: badgeRect.midY - textSize.height / 2
            )
            text.draw(at: textOrigin)
            return true
        }
        image.isTemplate = false
        return image
    }

    private static func schematicCount(for kind: LayoutKind) -> Int {
        switch kind {
        case .monocle, .stack: return 1
        case .columns, .rows, .halfLeft, .halfRight, .mainLeft, .mainRight, .mainTop, .mainBottom,
             .twoThirdsLeft, .twoThirdsRight:
            return 2
        case .quarters, .quartersRight: return 4
        default: return 3
        }
    }
}
