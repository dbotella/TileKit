import AppKit
import Foundation

/// Normalized cell (origin bottom-left, unit square) for menu glyphs.
public struct PlacementMenuCell: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

public enum PlacementMenuGroupKind: String, Sendable, Equatable {
    case halves
    case corners
    case thirds
    case size
}

public struct PlacementMenuGroup: Equatable, Sendable {
    public var kind: PlacementMenuGroupKind
    public var actions: [PlacementAction]

    public init(kind: PlacementMenuGroupKind, actions: [PlacementAction]) {
        self.kind = kind
        self.actions = actions
    }
}

/// Stable Rectangle-style grouping for the native placement menus.
public enum PlacementMenuModel {
    /// Fixed reference sections — never re-ranked by context (main menu does suggestions).
    public static let referenceSections: [PlacementMenuGroup] = [
        PlacementMenuGroup(kind: .halves, actions: [.leftHalf, .rightHalf, .topHalf, .bottomHalf]),
        PlacementMenuGroup(kind: .corners, actions: [.topLeft, .topRight, .bottomLeft, .bottomRight]),
        PlacementMenuGroup(kind: .thirds, actions: [.firstThird, .centerThird, .lastThird]),
        PlacementMenuGroup(kind: .size, actions: [.maximize, .center]),
    ]

    /// Legacy alias used by older call sites.
    public static var placeWindowGroups: [PlacementMenuGroup] { referenceSections }

    public static var referenceFlatActions: [PlacementAction] {
        referenceSections.flatMap(\.actions)
    }

    public static let paveWindowActions: [PlacementAction] = [.tileColumns, .tileRows, .tileAll]
}

/// Generates template menu icons from placement geometry (TileKit glyph style).
public enum PlacementMenuIcon {
    public static let defaultSize = NSSize(width: 18, height: 12)

    public static func relativeCells(for action: PlacementAction) -> [PlacementMenuCell] {
        let unit = LayoutRect(x: 0, y: 0, width: 1, height: 1)
        if let snap = action.snapAction {
            let frame = RectangleSnap.frame(for: snap, in: unit)
            return [PlacementMenuCell(x: frame.x, y: frame.y, width: frame.width, height: frame.height)]
        }
        switch action {
        case .tileColumns:
            return (0..<3).map { i in
                PlacementMenuCell(x: Double(i) / 3.0, y: 0, width: 1.0 / 3.0, height: 1)
            }
        case .tileRows:
            return (0..<3).map { i in
                PlacementMenuCell(x: 0, y: Double(i) / 3.0, width: 1, height: 1.0 / 3.0)
            }
        case .tileAll:
            // CG top-left unit square.
            return [
                PlacementMenuCell(x: 0, y: 0, width: 0.5, height: 0.5),
                PlacementMenuCell(x: 0.5, y: 0, width: 0.5, height: 0.5),
                PlacementMenuCell(x: 0, y: 0.5, width: 0.5, height: 0.5),
                PlacementMenuCell(x: 0.5, y: 0.5, width: 0.5, height: 0.5),
            ]
        default:
            return []
        }
    }

    public static func image(
        for action: PlacementAction,
        size: NSSize = defaultSize
    ) -> NSImage {
        let cells = relativeCells(for: action)
        let image = NSImage(size: size, flipped: false) { bounds in
            let desk = bounds.insetBy(dx: 0.5, dy: 0.5)
            NSColor.labelColor.withAlphaComponent(0.18).setFill()
            let deskPath = NSBezierPath(roundedRect: desk, xRadius: 1.5, yRadius: 1.5)
            deskPath.fill()
            NSColor.labelColor.withAlphaComponent(0.45).setStroke()
            deskPath.lineWidth = 0.8
            deskPath.stroke()

            let pad: CGFloat = 1.4
            let inner = desk.insetBy(dx: pad, dy: pad)
            NSColor.labelColor.withAlphaComponent(0.92).setFill()
            for cell in cells {
                // Cells are CG top-left (y grows down). NSImage flipped:false is bottom-left.
                let flippedY = 1.0 - cell.y - cell.height
                let rect = NSRect(
                    x: inner.minX + inner.width * cell.x,
                    y: inner.minY + inner.height * flippedY,
                    width: max(1, inner.width * cell.width - 0.6),
                    height: max(1, inner.height * cell.height - 0.6)
                )
                NSBezierPath(roundedRect: rect, xRadius: 1, yRadius: 1).fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
