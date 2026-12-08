import Foundation

/// Normalized layout preview for the graphical selector.
/// Cells are in unit space `[0,1]×[0,1]` relative to the work area (top-left origin).
public struct LayoutThumbnail: Equatable, Sendable {
    public var kind: LayoutKind
    public var cells: [LayoutRect]
    public var mutatesWindows: Bool

    public init(kind: LayoutKind, cells: [LayoutRect], mutatesWindows: Bool) {
        self.kind = kind
        self.cells = cells
        self.mutatesWindows = mutatesWindows
    }

    /// Schematic work area that preserves the desk aspect ratio at a stable size.
    public static func previewWorkArea(
        aspectWidthOverHeight: Double,
        referenceWidth: Double = 240
    ) -> LayoutRect {
        let aspect = max(0.5, aspectWidthOverHeight)
        return LayoutRect(x: 0, y: 0, width: referenceWidth, height: referenceWidth / aspect)
    }

    /// Engine gap that projects to ~`visualGap` points inside a glyph of `glyphWidth`.
    public static func previewGap(
        glyphWidth: Double = 78,
        visualGap: Double = 2,
        referenceWidth: Double = 240
    ) -> Double {
        guard glyphWidth > 0 else { return visualGap }
        return visualGap * referenceWidth / glyphWidth
    }

    /// Builds a thumbnail sized for on-screen glyphs (not the raw desktop work area).
    public static func makeForDisplay(
        kind: LayoutKind,
        windowCount: Int,
        aspectWidthOverHeight: Double,
        mainRatio: Double = 0.6,
        glyphWidth: Double = 78
    ) -> LayoutThumbnail {
        let workArea = previewWorkArea(aspectWidthOverHeight: aspectWidthOverHeight)
        let gap = previewGap(glyphWidth: glyphWidth)
        return make(
            kind: kind,
            windowCount: windowCount,
            config: LayoutConfig(gap: gap, padding: .zero, mainRatio: mainRatio),
            workArea: workArea
        )
    }

    /// Builds a thumbnail from the real layout engine (`LayoutRegistry.previewPlan`).
    public static func make(
        kind: LayoutKind,
        windowCount: Int = 3,
        config: LayoutConfig = LayoutConfig(gap: 12, padding: .zero, mainRatio: 0.6),
        workArea: LayoutRect = LayoutRect(x: 0, y: 0, width: 1000, height: 640)
    ) -> LayoutThumbnail {
        let descriptor = LayoutRegistry.descriptor(for: kind)
        guard descriptor.mutatesWindows, windowCount > 0 else {
            return LayoutThumbnail(kind: kind, cells: [], mutatesWindows: descriptor.mutatesWindows)
        }
        let plan = LayoutRegistry.previewPlan(
            kind: kind,
            workArea: workArea,
            windowCount: windowCount,
            config: config
        )
        var cells = plan.orderedIDs.compactMap { id -> LayoutRect? in
            guard let frame = plan.frames[id], workArea.width > 0, workArea.height > 0 else {
                return nil
            }
            return LayoutRect(
                x: (frame.x - workArea.x) / workArea.width,
                y: (frame.y - workArea.y) / workArea.height,
                width: frame.width / workArea.width,
                height: frame.height / workArea.height
            )
        }
        // Focus layouts often fill the work area — inset so the glyph plate stays visible
        // (otherwise the tile reads as a solid black rectangle).
        if kind == .monocle || kind == .stack, !cells.isEmpty {
            let inset = 0.10
            cells = cells.map { cell in
                LayoutRect(
                    x: inset + cell.x * (1 - inset * 2),
                    y: inset + cell.y * (1 - inset * 2),
                    width: max(0.08, cell.width * (1 - inset * 2)),
                    height: max(0.08, cell.height * (1 - inset * 2))
                )
            }
        }
        return LayoutThumbnail(kind: kind, cells: cells, mutatesWindows: true)
    }

    public static var selectorItems: [LayoutThumbnail] {
        LayoutKind.allCases.map { make(kind: $0) }
    }
}
