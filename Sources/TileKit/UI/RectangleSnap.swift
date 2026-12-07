import Foundation

/// Single-window placements matching Rectangle’s practical defaults (⌃⌥ chords).
public enum RectangleSnapAction: String, Sendable, Equatable, CaseIterable {
    case leftHalf
    case rightHalf
    case topHalf
    case bottomHalf
    case maximize
    case center
    case topLeft
    case topRight
    case bottomLeft
    case bottomRight
    case firstThird
    case centerThird
    case lastThird
}

public enum RectangleSnap {
    /// Carbon / HIToolbox keycodes → snap action.
    /// Intentionally **no** Return (wheel confirm) and **no** 1/2/3 (AZERTY + selector).
    /// Opt-in only — default off so ⌃⌥← reaches Rectangle / pass-through again.
    public static func action(keycode: Int, shift: Bool = false) -> RectangleSnapAction? {
        switch keycode {
        case 123: return .leftHalf   // ←
        case 124: return .rightHalf  // →
        case 126: return .topHalf    // ↑
        case 125: return .bottomHalf // ↓
        case 6: return .maximize // Z — M reserved for ⌃⌥M main pin (0.18)
        case 8: return .center // C
        case 32: return .topLeft // U
        case 34: return .topRight // I
        case 38: return .bottomLeft // J
        case 40: return .bottomRight // K
        // TileKit thirds: E / F / G (not Rectangle’s D = first third, E = first two thirds).
        // ⌃⌥T stays the panel chord — no “last two thirds” on T. Documented in onboarding.
        case 14: return .firstThird  // E
        case 3: return .centerThird  // F
        case 5: return .lastThird    // G
        default:
            return nil
        }
        _ = shift
    }

    /// UserDefaults key — snaps off by default (0.15.2 freeze).
    public static let enabledDefaultsKey = "rectangleSnapsEnabled"

    public static func frame(for action: RectangleSnapAction, in area: LayoutRect) -> LayoutRect {
        let w = area.width
        let h = area.height
        switch action {
        case .leftHalf:
            return LayoutRect(x: area.x, y: area.y, width: w * 0.5, height: h)
        case .rightHalf:
            return LayoutRect(x: area.x + w * 0.5, y: area.y, width: w * 0.5, height: h)
        // Work area is CG / AX global space (origin top-left, y grows down) —
        // same as LayoutEngine.mainTop. Do not use AppKit bottom-left Y-up here.
        case .topHalf:
            return LayoutRect(x: area.x, y: area.y, width: w, height: h * 0.5)
        case .bottomHalf:
            return LayoutRect(x: area.x, y: area.y + h * 0.5, width: w, height: h * 0.5)
        case .maximize:
            return area
        case .center:
            let cw = w * 0.6
            let ch = h * 0.6
            return LayoutRect(
                x: area.x + (w - cw) / 2,
                y: area.y + (h - ch) / 2,
                width: cw,
                height: ch
            )
        case .topLeft:
            return LayoutRect(x: area.x, y: area.y, width: w * 0.5, height: h * 0.5)
        case .topRight:
            return LayoutRect(x: area.x + w * 0.5, y: area.y, width: w * 0.5, height: h * 0.5)
        case .bottomLeft:
            return LayoutRect(x: area.x, y: area.y + h * 0.5, width: w * 0.5, height: h * 0.5)
        case .bottomRight:
            return LayoutRect(x: area.x + w * 0.5, y: area.y + h * 0.5, width: w * 0.5, height: h * 0.5)
        case .firstThird:
            return LayoutRect(x: area.x, y: area.y, width: w / 3, height: h)
        case .centerThird:
            return LayoutRect(x: area.x + w / 3, y: area.y, width: w / 3, height: h)
        case .lastThird:
            return LayoutRect(x: area.x + 2 * w / 3, y: area.y, width: w / 3, height: h)
        }
    }

    /// Rectangle-style repeat cycle for edge halves: ½ → ⅔ → ⅓ → ½…
    public static func cycle(
        current: LayoutRect,
        action: RectangleSnapAction,
        in area: LayoutRect
    ) -> LayoutRect {
        let ratios: [Double]
        switch action {
        case .leftHalf, .rightHalf:
            ratios = [0.5, 2.0 / 3.0, 1.0 / 3.0]
        case .topHalf, .bottomHalf:
            ratios = [0.5, 2.0 / 3.0, 1.0 / 3.0]
        default:
            return frame(for: action, in: area)
        }

        let measured: Double
        switch action {
        case .leftHalf, .rightHalf:
            measured = current.width / max(area.width, 1)
        case .topHalf, .bottomHalf:
            measured = current.height / max(area.height, 1)
        default:
            return frame(for: action, in: area)
        }

        let idx = ratios.enumerated().min(by: {
            abs($0.element - measured) < abs($1.element - measured)
        })?.offset ?? 0
        let next = ratios[(idx + 1) % ratios.count]
        return frame(for: action, ratio: next, in: area)
    }

    public static func frame(
        for action: RectangleSnapAction,
        ratio: Double,
        in area: LayoutRect
    ) -> LayoutRect {
        let r = min(0.9, max(0.15, ratio))
        let w = area.width
        let h = area.height
        switch action {
        case .leftHalf:
            return LayoutRect(x: area.x, y: area.y, width: w * r, height: h)
        case .rightHalf:
            return LayoutRect(x: area.x + w * (1 - r), y: area.y, width: w * r, height: h)
        case .topHalf:
            return LayoutRect(x: area.x, y: area.y, width: w, height: h * r)
        case .bottomHalf:
            return LayoutRect(x: area.x, y: area.y + h * (1 - r), width: w, height: h * r)
        default:
            return frame(for: action, in: area)
        }
    }

    public static func displayLabel(for action: RectangleSnapAction) -> String {
        switch action {
        case .leftHalf: return "Moitié gauche"
        case .rightHalf: return "Moitié droite"
        case .topHalf: return "Moitié haut"
        case .bottomHalf: return "Moitié bas"
        case .maximize: return "Plein écran"
        case .center: return "Centrer"
        case .topLeft: return "Quart HG"
        case .topRight: return "Quart HD"
        case .bottomLeft: return "Quart BG"
        case .bottomRight: return "Quart BD"
        case .firstThird: return "Tiers gauche"
        case .centerThird: return "Tiers centre"
        case .lastThird: return "Tiers droit"
        }
    }
}
