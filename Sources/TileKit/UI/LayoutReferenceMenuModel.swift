import Foundation

/// Fixed-order layout catalog for the « Autres dispositions ▸ » reference submenu.
/// Suggestions stay on the main menu; this list never reorders by relevance.
public struct LayoutReferenceSection: Equatable, Sendable, Identifiable {
    public var id: String
    public var titleKey: L10nKey
    public var kinds: [LayoutKind]

    public init(id: String, titleKey: L10nKey, kinds: [LayoutKind]) {
        self.id = id
        self.titleKey = titleKey
        self.kinds = kinds
    }
}

public enum LayoutReferenceMenuModel {
    /// Default catalog (left preference) — tests and callers without a live desk aspect.
    public static var sections: [LayoutReferenceSection] {
        sections(preferredEdge: .left)
    }

    public static func sections(preferredEdge: LayoutEdge) -> [LayoutReferenceSection] {
        [
            LayoutReferenceSection(
                id: "main",
                titleKey: .menuRefMainStack,
                kinds: MainSideCatalog.menuMainStackKinds(edge: preferredEdge)
            ),
            LayoutReferenceSection(
                id: "grid",
                titleKey: .menuRefGrids,
                kinds: [.columns, .thirds, .quarters]
            ),
            LayoutReferenceSection(
                id: "dynamic",
                titleKey: .menuRefDynamic,
                kinds: [.bsp, .stack]
            ),
        ]
    }

    public static func minimumWindowCount(for kind: LayoutKind) -> Int {
        switch kind {
        case .quarters, .quartersRight, .grid:
            return 4
        case .thirds:
            return 3
        case .columns, .rows, .halfLeft, .halfRight, .mainLeft, .mainRight, .mainTop, .mainBottom,
             .centerMain, .sidebarLeft, .sidebarRight, .topBanner, .twoThirdsLeft, .twoThirdsRight:
            return 2
        case .bsp, .stack, .monocle, .float, .unmanaged:
            return 1
        }
    }

    public static func isEnabled(_ kind: LayoutKind, windowCount: Int) -> Bool {
        windowCount >= minimumWindowCount(for: kind)
    }

    public static func disableReason(_ kind: LayoutKind, windowCount: Int) -> String? {
        let need = minimumWindowCount(for: kind)
        guard windowCount < need else { return nil }
        return L10n.t(.menuRefNeedsWindows, need)
    }
}
