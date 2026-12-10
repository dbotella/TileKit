import Foundation

public enum KeybindingContext: String, Sendable, Equatable, CaseIterable, Identifiable {
    case global
    case wheel
    case selector
    case app

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .global: return L10n.t(.kbCtxGlobal)
        case .wheel: return L10n.t(.kbCtxWheel)
        case .selector: return L10n.t(.kbCtxSelector)
        case .app: return L10n.t(.kbCtxApp)
        }
    }

    /// Short label for Settings filter chips.
    public var shortTitle: String {
        switch self {
        case .global: return L10n.t(.kbShortGlobal)
        case .wheel: return L10n.t(.kbShortWheel)
        case .selector: return L10n.t(.kbShortSelector)
        case .app: return L10n.t(.kbShortApp)
        }
    }

    /// True when the binding only applies inside a modal surface.
    public var isContextual: Bool {
        switch self {
        case .wheel, .selector: return true
        case .global, .app: return false
        }
    }
}

/// Semantic grouping for Settings browse (independent of activation context).
public enum KeybindingCategory: String, Sendable, Equatable, CaseIterable, Identifiable {
    case paving
    case positioning
    case organization
    case wheel
    case navigation
    case application

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .paving: return L10n.t(.kbCatPaving)
        case .positioning: return L10n.t(.kbCatPositioning)
        case .organization: return L10n.t(.kbCatOrganization)
        case .wheel: return L10n.t(.kbCatWheel)
        case .navigation: return L10n.t(.kbCatNavigation)
        case .application: return L10n.t(.kbCatApplication)
        }
    }
}

public struct KeybindingEntry: Identifiable, Equatable, Sendable {
    public var id: String
    public var context: KeybindingContext
    public var category: KeybindingCategory
    public var keys: [String]
    public var action: String
    /// When set, Settings may show an enable toggle bound to `PlacementBindingStore`.
    public var placementAction: PlacementAction?

    public init(
        id: String,
        context: KeybindingContext,
        category: KeybindingCategory,
        keys: [String],
        action: String,
        placementAction: PlacementAction? = nil
    ) {
        self.id = id
        self.context = context
        self.category = category
        self.keys = keys
        self.action = action
        self.placementAction = placementAction
    }

    public var keysLabel: String {
        if isUnassigned { return L10n.t(.kbUnassigned) }
        return keys.joined(separator: " ")
    }

    public var scopeLabel: String {
        context.isContextual ? L10n.t(.kbScopeContextual) : L10n.t(.kbScopeGlobal)
    }

    public var isToggleable: Bool { placementAction != nil }

    public var isUnassigned: Bool { keys.isEmpty && placementAction != nil }
}

public struct KeybindingGroup: Equatable, Sendable {
    public var context: KeybindingContext
    public var entries: [KeybindingEntry]

    public init(context: KeybindingContext, entries: [KeybindingEntry]) {
        self.context = context
        self.entries = entries
    }
}

public struct KeybindingCategoryGroup: Equatable, Sendable, Identifiable {
    public var category: KeybindingCategory
    public var entries: [KeybindingEntry]

    public var id: String { category.id }

    public init(category: KeybindingCategory, entries: [KeybindingEntry]) {
        self.category = category
        self.entries = entries
    }
}

/// Single source of truth for every discoverable TileKit shortcut.
public enum KeybindingCatalog {
    public static func entries(chrome: WheelKeyChrome = .azerty) -> [KeybindingEntry] {
        func entry(
            _ id: String,
            _ context: KeybindingContext,
            _ category: KeybindingCategory,
            _ keys: [String],
            placement: PlacementAction? = nil
        ) -> KeybindingEntry {
            KeybindingEntry(
                id: id,
                context: context,
                category: category,
                keys: keys,
                action: L10n.keybindingAction(id, chrome: chrome),
                placementAction: placement
            )
        }

        var result: [KeybindingEntry] = [
            entry("global.wheel", .global, .organization, ["⌃⌥"]),
            entry("global.placementWheel", .global, .positioning, ["⌃⌥", "⇧"]),
            entry("global.grid", .global, .organization, ["⌃⌥", "T"]),
            entry("global.passthrough", .global, .positioning, ["⌃⌥", "←→↑↓"]),
            entry("global.mainPin", .global, .organization, ["⌃⌥", "M"]),
            entry("global.stopTiling", .global, .organization, ["⌃⌥", "O"]),
            entry("global.cornerDrag", .global, .organization, [L10n.t(.keyTokenCornerDrag)]),
        ]

        // Paving: once layouts + links to dynamic tiling.
        for action in PlacementAction.pavingCases {
            result.append(
                entry(action.catalogID, .global, .paving, action.defaultKeys, placement: action)
            )
        }
        result.append(contentsOf: [
            entry("placement.dynamicWheel", .global, .paving, ["⌃⌥"]),
            entry("placement.dynamicGrid", .global, .paving, ["⌃⌥", "T"]),
        ])

        // Positioning: one entry per snap.
        for action in PlacementAction.positioningCases {
            result.append(
                entry(action.catalogID, .global, .positioning, action.defaultKeys, placement: action)
            )
        }

        result.append(contentsOf: [
            entry("wheel.grid", .wheel, .wheel, [chrome.up]),
            entry("wheel.main", .wheel, .wheel, [chrome.left]),
            entry("wheel.bsp", .wheel, .wheel, [chrome.down]),
            entry("wheel.equal", .wheel, .wheel, [chrome.right]),
            entry("wheel.suggest", .wheel, .wheel, [L10n.t(.keyTokenSpace)]),
            entry("wheel.tab", .wheel, .wheel, ["Tab"]),
            entry("wheel.refine", .wheel, .wheel, ["R"]),
            entry("wheel.scroll", .wheel, .wheel, [L10n.t(.keyTokenScroll)]),
            entry("wheel.history", .wheel, .wheel, ["⇧", L10n.t(.keyTokenScroll)]),
            entry("wheel.peek", .wheel, .wheel, ["P", L10n.t(.keyTokenOr), "`"]),
            entry("wheel.sketch", .wheel, .wheel, ["X"]),
            entry("wheel.corner", .wheel, .wheel, [L10n.t(.keyTokenScreenCorner)]),
            entry("wheel.apply", .wheel, .navigation, ["⏎", L10n.t(.keyTokenOrRelease)]),
            entry("wheel.cancel", .wheel, .navigation, ["Esc", L10n.t(.keyTokenOrClick)]),

            entry("selector.move", .selector, .organization, ["←", "→", "↑", "↓"]),
            entry("selector.vim", .selector, .organization, ["H", "J", "K", "L"]),
            entry("selector.suggest", .selector, .organization, ["1", "2", "3"]),
            entry("selector.ratio", .selector, .organization, ["R"]),
            entry("selector.mainApp", .selector, .organization, ["⌥", "↑", "/", "↓"]),
            entry("selector.edge", .selector, .organization, ["⌥", "←", "/", "→"]),
            entry("selector.optionClick", .selector, .organization, ["⌥", L10n.t(.keyTokenClick)]),
            entry("selector.apply", .selector, .navigation, ["⏎"]),
            entry("selector.dismiss", .selector, .navigation, ["Esc"]),
            entry("selector.help", .selector, .navigation, ["?", L10n.t(.keyTokenOr), "⌘", "/"]),

            entry("app.settings", .app, .application, ["⌘", ","]),
            entry("app.quit", .app, .application, ["⌘", "Q"]),
            entry("app.help", .app, .application, ["⌘", "/"]),
            entry("app.textUp", .app, .application, ["⌘", "+"]),
            entry("app.textDown", .app, .application, ["⌘", "−"]),
            entry("app.fill", .app, .application, [L10n.t(.keyTokenFill)]),
            entry("app.greenOption", .app, .positioning, [L10n.t(.keyTokenGreenOption)]),
        ])

        return result
    }

    public static func grouped(chrome: WheelKeyChrome = .azerty) -> [KeybindingGroup] {
        let all = entries(chrome: chrome)
        return KeybindingContext.allCases.compactMap { context in
            let items = all.filter { $0.context == context }
            guard !items.isEmpty else { return nil }
            return KeybindingGroup(context: context, entries: items)
        }
    }

    public static func groupedByCategory(
        chrome: WheelKeyChrome = .azerty,
        query: String = "",
        contexts: Set<KeybindingContext>? = nil
    ) -> [KeybindingCategoryGroup] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let all = entries(chrome: chrome).filter { entry in
            if let contexts, !contexts.contains(entry.context) { return false }
            guard !needle.isEmpty else { return true }
            let haystack = [
                entry.action,
                entry.keysLabel,
                entry.category.title,
                entry.context.title,
                entry.scopeLabel,
                entry.id,
            ].joined(separator: " ").lowercased()
            return haystack.contains(needle)
        }
        return KeybindingCategory.allCases.compactMap { category in
            let items = all.filter { $0.category == category }
            guard !items.isEmpty else { return nil }
            return KeybindingCategoryGroup(category: category, entries: items)
        }
    }

    /// Compact footer for the selector when a primary-pane layout is focused.
    public static func selectorHint(
        usesPrimaryPane: Bool,
        chrome: WheelKeyChrome = .azerty,
        language: TileKitLanguage = AppLanguageStore.resolved()
    ) -> String {
        if usesPrimaryPane {
            return L10n.t(.selectorHintPrimary, language: language)
        }
        return L10n.t(.selectorHintGeneral, chrome.homeRow, language: language)
    }
}
