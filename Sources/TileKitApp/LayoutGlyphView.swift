import SwiftUI
import TileKit

struct LayoutGlyphView: View {
    var thumbnail: LayoutThumbnail
    var isSelected: Bool = false
    var isFocused: Bool = false
    var isIncompatible: Bool = false
    /// Desk aspect (width/height). Glyph height follows this so previews are not squashed.
    var aspectWidthOverHeight: Double = 78.0 / 56.0

    private var glyphWidth: CGFloat { 78 }
    private var glyphHeight: CGFloat {
        let aspect = max(0.5, aspectWidthOverHeight)
        return glyphWidth / aspect
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: TileKitTheme.glyphRadius, style: .continuous)
                .fill(fillColor)
            RoundedRectangle(cornerRadius: TileKitTheme.glyphRadius, style: .continuous)
                .strokeBorder(borderColor, lineWidth: isSelected || isFocused ? 2 : 1)

            if thumbnail.mutatesWindows, !thumbnail.cells.isEmpty {
                GeometryReader { geo in
                    let pad: CGFloat = 5
                    let w = geo.size.width - pad * 2
                    let h = geo.size.height - pad * 2
                    let inset: CGFloat = 0.6
                    ForEach(Array(thumbnail.cells.enumerated()), id: \.offset) { _, cell in
                        let cellW = max(2, w * cell.width - inset)
                        let cellH = max(2, h * cell.height - inset)
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(cellFill)
                            .overlay(
                                RoundedRectangle(cornerRadius: 2, style: .continuous)
                                    .strokeBorder(cellStroke, lineWidth: 0.5)
                            )
                            .frame(width: cellW, height: cellH)
                            .position(
                                x: pad + w * (cell.x + cell.width / 2),
                                y: pad + h * (cell.y + cell.height / 2)
                            )
                    }
                }
                .padding(2)
            } else {
                Image(systemName: thumbnail.kind == .unmanaged ? "slash.circle" : "rectangle.dashed")
                    .font(.title3)
                    .foregroundStyle(TileKitTheme.textSecondary)
            }
        }
        .frame(width: glyphWidth, height: max(44, glyphHeight))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(thumbnail.kind.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var fillColor: Color {
        if isSelected { return TileKitTheme.accent.opacity(0.22) }
        if isFocused { return TileKitTheme.suggest.opacity(0.18) }
        // Solid dark themes need a visible plate — mutedFill alone vanishes on black.
        return TileKitTheme.cardFill
    }

    private var borderColor: Color {
        if isFocused { return TileKitTheme.suggest }
        if isSelected { return TileKitTheme.accent }
        if isIncompatible { return TileKitTheme.textSecondary.opacity(0.45) }
        return TileKitTheme.border
    }

    /// Layout cells must stay readable on black panels (accent alone is too dim).
    private var cellFill: Color {
        TileKitTheme.textPrimary.opacity(0.88)
    }

    private var cellStroke: Color {
        TileKitTheme.textPrimary.opacity(0.95)
    }
}
