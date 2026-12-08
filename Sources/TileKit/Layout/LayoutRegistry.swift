import Foundation

/// Parameter knobs a layout accepts (shared by CLI, daemon, future SwiftUI).
public enum LayoutParameter: String, CaseIterable, Sendable, Codable {
    case gap
    case padding
    case ratio
}

/// Descriptor for one entry in the unified layout registry.
public struct LayoutDescriptor: Equatable, Sendable, Codable {
    public var id: String
    public var displayName: String
    public var summary: String
    public var kind: LayoutKind
    public var parameters: [LayoutParameter]
    public var supportedPolicies: [ManagementPolicy]
    /// Whether insert/remove can maintain topology without a full rebuild.
    public var supportsDynamicTopology: Bool
    /// Whether `apply` moves windows (false for float / unmanaged).
    public var mutatesWindows: Bool

    public init(
        id: String,
        displayName: String,
        summary: String,
        kind: LayoutKind,
        parameters: [LayoutParameter],
        supportedPolicies: [ManagementPolicy],
        supportsDynamicTopology: Bool,
        mutatesWindows: Bool
    ) {
        self.id = id
        self.displayName = displayName
        self.summary = summary
        self.kind = kind
        self.parameters = parameters
        self.supportedPolicies = supportedPolicies
        self.supportsDynamicTopology = supportsDynamicTopology
        self.mutatesWindows = mutatesWindows
    }
}

public struct LayoutRegistryReport: Codable, Equatable, Sendable {
    public var layouts: [LayoutDescriptor]

    public init(layouts: [LayoutDescriptor]) {
        self.layouts = layouts
    }
}

/// Single source of truth for built-in layouts — CLI, daemon and future UI must use this.
public enum LayoutRegistry {
    public static var all: [LayoutDescriptor] {
        LayoutKind.allCases.map(descriptor(for:))
    }

    public static func descriptor(for kind: LayoutKind) -> LayoutDescriptor {
        switch kind {
        case .bsp:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "BSP",
                summary: "Binary space partition with persistent topology (yabai-style)",
                kind: kind,
                parameters: [.gap, .padding, .ratio],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: true,
                mutatesWindows: true
            )
        case .grid:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "Grid",
                summary: "Near-square grid of equal cells",
                kind: kind,
                parameters: [.gap, .padding],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .columns:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "Columns",
                summary: "Equal vertical columns",
                kind: kind,
                parameters: [.gap, .padding],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .rows:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "Rows",
                summary: "Equal horizontal rows",
                kind: kind,
                parameters: [.gap, .padding],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .thirds:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "Thirds",
                summary: "Up to three columns with stacked overflow",
                kind: kind,
                parameters: [.gap, .padding],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .twoThirdsLeft:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "⅔ left",
                summary: "Primary pane ⅔ on the left; stack on the right",
                kind: kind,
                parameters: [.gap, .padding],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .twoThirdsRight:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "⅔ right",
                summary: "Primary pane ⅔ on the right; stack on the left",
                kind: kind,
                parameters: [.gap, .padding],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .halfLeft:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "½ left",
                summary: "Primary pane ½ on the left; stack on the right",
                kind: kind,
                parameters: [.gap, .padding],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .halfRight:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "½ right",
                summary: "Primary pane ½ on the right; stack on the left",
                kind: kind,
                parameters: [.gap, .padding],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .quarters:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "Quarters",
                summary: "True 2×2 grid (four equal cells)",
                kind: kind,
                parameters: [.gap, .padding],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .quartersRight:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "Quarters right",
                summary: "Legacy two-column packing; leftovers on the right (CLI)",
                kind: kind,
                parameters: [.gap, .padding],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .mainLeft:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "Main left",
                summary: "Primary pane on the left; stack on the right",
                kind: kind,
                parameters: [.gap, .padding, .ratio],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .mainRight:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "Main right",
                summary: "Primary pane on the right; stack on the left",
                kind: kind,
                parameters: [.gap, .padding, .ratio],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .mainTop:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "Main top",
                summary: "Primary pane on the top; stack below",
                kind: kind,
                parameters: [.gap, .padding, .ratio],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .mainBottom:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "Main bottom",
                summary: "Primary pane on the bottom; stack above",
                kind: kind,
                parameters: [.gap, .padding, .ratio],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .centerMain:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "Center main",
                summary: "Primary pane centered with side stacks",
                kind: kind,
                parameters: [.gap, .padding, .ratio],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .sidebarLeft:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "Sidebar left",
                summary: "Narrow left sidebar; content stack on the right",
                kind: kind,
                parameters: [.gap, .padding],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .sidebarRight:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "Sidebar right",
                summary: "Narrow right sidebar; content stack on the left",
                kind: kind,
                parameters: [.gap, .padding],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .topBanner:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "Top banner",
                summary: "Shallow primary strip on top; columns below",
                kind: kind,
                parameters: [.gap, .padding],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .stack:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "Stack",
                summary: "All managed windows share the full work area",
                kind: kind,
                parameters: [.padding],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .monocle:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "Monocle",
                summary: "Only the first window fills the work area",
                kind: kind,
                parameters: [.padding],
                supportedPolicies: [.once, .dynamic],
                supportsDynamicTopology: false,
                mutatesWindows: true
            )
        case .float:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "Float",
                summary: "No frames emitted — windows keep their positions",
                kind: kind,
                parameters: [],
                supportedPolicies: [.once, .dynamic, .unmanaged],
                supportsDynamicTopology: false,
                mutatesWindows: false
            )
        case .unmanaged:
            return LayoutDescriptor(
                id: kind.rawValue,
                displayName: "Unmanaged",
                summary: "Space is not managed (default for every Space)",
                kind: kind,
                parameters: [],
                supportedPolicies: [.unmanaged],
                supportsDynamicTopology: false,
                mutatesWindows: false
            )
        }
    }

    public static func kind(id: String) -> LayoutKind? {
        LayoutKind(rawValue: id)
    }

    public static func report() -> LayoutRegistryReport {
        LayoutRegistryReport(layouts: all)
    }

    /// Geometry preview from the **real** engine (for CLI and future SwiftUI selector).
    public static func previewPlan(
        kind: LayoutKind,
        workArea: LayoutRect,
        windowCount: Int,
        config: LayoutConfig
    ) -> LayoutPlan {
        let windows = (0..<windowCount).map { index in
            LayoutWindow(id: UInt32(index + 1), orderKey: UInt64(index))
        }
        return LayoutEngine.compute(kind: kind, workArea: workArea, windows: windows, config: config)
    }

    public static func cliCommand(
        kind: LayoutKind,
        policy: ManagementPolicy,
        gap: Double?,
        ratio: Double?
    ) -> String {
        let descriptor = descriptor(for: kind)
        if kind == .unmanaged || policy == .unmanaged {
            return "tilectl off"
        }
        if !descriptor.mutatesWindows {
            return "tilectl apply \(kind.rawValue) --once  # no-op geometry"
        }
        var parts = ["tilectl", "apply", kind.rawValue]
        switch policy {
        case .once:
            parts.append("--once")
        case .dynamic:
            parts.append("--dynamic")
        case .unmanaged:
            return "tilectl off"
        }
        if descriptor.parameters.contains(.gap), let gap, gap > 0 {
            parts.append(contentsOf: ["--gap", String(format: "%.0f", gap)])
        }
        if descriptor.parameters.contains(.ratio), let ratio {
            parts.append(contentsOf: ["--ratio", String(format: "%.2f", ratio)])
        }
        return parts.joined(separator: " ")
    }
}
