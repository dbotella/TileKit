import Foundation

/// On-screen key labels for the layout wheel. Physical bindings stay WASD keycodes;
/// labels follow the active keyboard layout (ZQSD on AZERTY, WASD on QWERTY).
public struct WheelKeyChrome: Equatable, Sendable {
    public var up: String
    public var left: String
    public var down: String
    public var right: String
    public var center: String

    public init(up: String, left: String, down: String, right: String, center: String = "␣") {
        self.up = up
        self.left = left
        self.down = down
        self.right = right
        self.center = center
    }

    public static let qwerty = WheelKeyChrome(up: "W", left: "A", down: "S", right: "D")
    public static let azerty = WheelKeyChrome(up: "Z", left: "Q", down: "S", right: "D")

    public var homeRow: String { "\(up)\(left)\(down)\(right)" }

    public func key(for sector: LayoutWheelSector) -> String {
        switch sector {
        case .top: return up
        case .left: return left
        case .bottom: return down
        case .right: return right
        case .center: return center
        }
    }

    /// Placement compass keycaps — cardinals follow chrome; corners stay U/I/J/K.
    public func placementKey(for slot: PlacementWheelSlot) -> String {
        switch slot {
        case .top: return up
        case .left: return left
        case .bottom: return down
        case .right: return right
        case .center: return center
        case .topLeft: return "U"
        case .topRight: return "I"
        case .bottomLeft: return "J"
        case .bottomRight: return "K"
        }
    }

    /// Two short lines for the HUD — org keys first, then refine / apply / cancel.
    public var legendLines: [String] {
        legendLines(language: AppLanguageStore.resolved())
    }

    public func legendLines(language: TileKitLanguage) -> [String] {
        [
            String(
                format: L10n.t(.wheelLegendOrgs, language: language),
                locale: Locale(identifier: language.bcp47),
                up, left, right, down
            ),
            L10n.t(.wheelLegendRefine, language: language),
        ]
    }

    public var placementLegendLines: [String] {
        placementLegendLines(language: AppLanguageStore.resolved())
    }

    public func placementLegendLines(language: TileKitLanguage) -> [String] {
        [
            String(
                format: L10n.t(.placementWheelLegendKeys, language: language),
                locale: Locale(identifier: language.bcp47),
                up, left, right, down
            ),
            L10n.t(.placementWheelLegendRefine, language: language),
        ]
    }

    public var statusChip: String {
        statusChip(language: AppLanguageStore.resolved())
    }

    public func statusChip(language: TileKitLanguage) -> String {
        String(
            format: L10n.t(.wheelStatusChip, language: language),
            locale: Locale(identifier: language.bcp47),
            homeRow
        )
    }
}
