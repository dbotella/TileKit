import Foundation

public enum KeybindingContext: String, Sendable, Equatable, CaseIterable, Identifiable {
    case global
    case wheel
    case selector
    case app

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .global: return "Toujours"
        case .wheel: return "Roue (maintenir ⌃⌥)"
        case .selector: return "Grille (⌃⌥T)"
        case .app: return "Application"
        }
    }

    /// Short label for Settings filter chips.
    public var shortTitle: String {
        switch self {
        case .global: return "Globaux"
        case .wheel: return "Roue"
        case .selector: return "Grille"
        case .app: return "App"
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
    case placement
    case organization
    case wheel
    case navigation
    case application

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .placement: return "Placement"
        case .organization: return "Organisation"
        case .wheel: return "Roue"
        case .navigation: return "Navigation"
        case .application: return "Application"
        }
    }
}

public struct KeybindingEntry: Identifiable, Equatable, Sendable {
    public var id: String
    public var context: KeybindingContext
    public var category: KeybindingCategory
    public var keys: [String]
    public var action: String

    public init(
        id: String,
        context: KeybindingContext,
        category: KeybindingCategory,
        keys: [String],
        action: String
    ) {
        self.id = id
        self.context = context
        self.category = category
        self.keys = keys
        self.action = action
    }

    public var keysLabel: String {
        keys.joined(separator: " ")
    }

    public var scopeLabel: String {
        context.isContextual ? "Contextuel" : "Global"
    }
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
        [
            // Global
            KeybindingEntry(
                id: "global.wheel",
                context: .global,
                category: .organization,
                keys: ["⌃⌥"],
                action: "Maintenir (~0,4 s) → roue ; ou flick / \(chrome.homeRow) → apply expert"
            ),
            KeybindingEntry(
                id: "global.grid",
                context: .global,
                category: .organization,
                keys: ["⌃⌥", "T"],
                action: "Grille complète (n’ouvre pas la roue)"
            ),
            KeybindingEntry(
                id: "global.passthrough",
                context: .global,
                category: .placement,
                keys: ["⌃⌥", "←→↑↓"],
                action: "Pass-through (Rectangle…) tant que la roue n’est pas affichée — défaut 0.15.2"
            ),
            KeybindingEntry(
                id: "global.rectOptIn",
                context: .global,
                category: .placement,
                keys: ["Réglages"],
                action: "Snaps 1 fenêtre opt-in : ←→↑↓ · Z · C · U/I/J/K · E/F/G (jamais ⏎ ni 1–3 ; M = principale)"
            ),
            KeybindingEntry(
                id: "global.mainPin",
                context: .global,
                category: .placement,
                keys: ["⌃⌥", "M"],
                action: "Épingler la fenêtre au premier plan comme principale (pin + place)"
            ),
            KeybindingEntry(
                id: "global.cornerDrag",
                context: .global,
                category: .organization,
                keys: ["Glisser → coin"],
                action: "Maintenir ~0,35 s dans un coin → roue ancrée"
            ),

            // Wheel
            KeybindingEntry(
                id: "wheel.grid",
                context: .wheel,
                category: .wheel,
                keys: [chrome.up],
                action: "Organisation Grille (pétale / expert)"
            ),
            KeybindingEntry(
                id: "wheel.main",
                context: .wheel,
                category: .wheel,
                keys: [chrome.left],
                action: "Organisation Principal (pétale gauche — pas l’app)"
            ),
            KeybindingEntry(
                id: "wheel.bsp",
                context: .wheel,
                category: .wheel,
                keys: [chrome.down],
                action: "Organisation BSP (pétale / expert)"
            ),
            KeybindingEntry(
                id: "wheel.equal",
                context: .wheel,
                category: .wheel,
                keys: [chrome.right],
                action: "Organisation Égal (pétale / expert)"
            ),
            KeybindingEntry(
                id: "wheel.suggest",
                context: .wheel,
                category: .wheel,
                keys: ["Espace"],
                action: "Suggestion (centre)"
            ),
            KeybindingEntry(
                id: "wheel.tab",
                context: .wheel,
                category: .wheel,
                keys: ["Tab"],
                action: "Changer l’app principale (seul binding app)"
            ),
            KeybindingEntry(
                id: "wheel.refine",
                context: .wheel,
                category: .wheel,
                keys: ["R"],
                action: "Affiner (bord / axes / suggestion)"
            ),
            KeybindingEntry(
                id: "wheel.scroll",
                context: .wheel,
                category: .wheel,
                keys: ["Molette"],
                action: "Cycle proportion"
            ),
            KeybindingEntry(
                id: "wheel.history",
                context: .wheel,
                category: .wheel,
                keys: ["⇧", "Molette"],
                action: "Parcourir l’historique du Space (⏎ restaure)"
            ),
            KeybindingEntry(
                id: "wheel.peek",
                context: .wheel,
                category: .wheel,
                keys: ["P", "ou", "`"],
                action: "Coup d’œil — aperçu overlay seulement (pas de déplacement AX)"
            ),
            KeybindingEntry(
                id: "wheel.sketch",
                context: .wheel,
                category: .wheel,
                keys: ["X"],
                action: "Dessiner — coupes BSP successives sur le mini-bureau"
            ),
            KeybindingEntry(
                id: "wheel.corner",
                context: .wheel,
                category: .wheel,
                keys: ["Coin d’écran"],
                action: "Ouvrir la roue avec le pointeur dans un coin → HUD ancrée"
            ),
            KeybindingEntry(
                id: "wheel.apply",
                context: .wheel,
                category: .navigation,
                keys: ["⏎", "ou relâcher ⌃⌥"],
                action: "Appliquer"
            ),
            KeybindingEntry(
                id: "wheel.cancel",
                context: .wheel,
                category: .navigation,
                keys: ["Esc", "ou clic"],
                action: "Annuler"
            ),

            // Selector / grid
            KeybindingEntry(
                id: "selector.move",
                context: .selector,
                category: .organization,
                keys: ["←", "→", "↑", "↓"],
                action: "Déplacer le focus"
            ),
            KeybindingEntry(
                id: "selector.vim",
                context: .selector,
                category: .organization,
                keys: ["H", "J", "K", "L"],
                action: "Focus (vim)"
            ),
            KeybindingEntry(
                id: "selector.suggest",
                context: .selector,
                category: .organization,
                keys: ["1", "2", "3"],
                action: "Appliquer une suggestion"
            ),
            KeybindingEntry(
                id: "selector.ratio",
                context: .selector,
                category: .organization,
                keys: ["R"],
                action: "Cycle proportion"
            ),
            KeybindingEntry(
                id: "selector.mainApp",
                context: .selector,
                category: .organization,
                keys: ["⌥", "↑", "/", "↓"],
                action: "Choisir l’app du grand panneau"
            ),
            KeybindingEntry(
                id: "selector.edge",
                context: .selector,
                category: .organization,
                keys: ["⌥", "←", "/", "→"],
                action: "Focus bord principal"
            ),
            KeybindingEntry(
                id: "selector.optionClick",
                context: .selector,
                category: .organization,
                keys: ["⌥", "clic"],
                action: "Choisir l’app (sans appliquer)"
            ),
            KeybindingEntry(
                id: "selector.apply",
                context: .selector,
                category: .navigation,
                keys: ["⏎"],
                action: "Appliquer le layout focalisé"
            ),
            KeybindingEntry(
                id: "selector.dismiss",
                context: .selector,
                category: .navigation,
                keys: ["Esc"],
                action: "Fermer la fenêtre (tous les layouts / feuilles)"
            ),
            KeybindingEntry(
                id: "selector.help",
                context: .selector,
                category: .navigation,
                keys: ["?", "ou", "⌘", "/"],
                action: "Afficher tous les raccourcis"
            ),

            // App chrome
            KeybindingEntry(
                id: "app.settings",
                context: .app,
                category: .application,
                keys: ["⌘", ","],
                action: "Options"
            ),
            KeybindingEntry(
                id: "app.quit",
                context: .app,
                category: .application,
                keys: ["⌘", "Q"],
                action: "Quitter TileKit"
            ),
            KeybindingEntry(
                id: "app.help",
                context: .app,
                category: .application,
                keys: ["⌘", "/"],
                action: "Aide raccourcis"
            ),
            KeybindingEntry(
                id: "app.textUp",
                context: .app,
                category: .application,
                keys: ["⌘", "+"],
                action: "Agrandir le texte du panneau"
            ),
            KeybindingEntry(
                id: "app.textDown",
                context: .app,
                category: .application,
                keys: ["⌘", "−"],
                action: "Réduire le texte du panneau"
            ),
            KeybindingEntry(
                id: "app.fill",
                context: .app,
                category: .application,
                keys: ["Remplir…"],
                action: "Snap Assist lite — remplir chaque case"
            ),
            KeybindingEntry(
                id: "app.greenOption",
                context: .app,
                category: .placement,
                keys: ["⌥", "+ bouton vert"],
                action: "Zoom système (si maximize activé)"
            ),
        ]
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
    public static func selectorHint(usesPrimaryPane: Bool, chrome: WheelKeyChrome = .azerty) -> String {
        if usesPrimaryPane {
            return "⌥↑↓ app · ⌥←→ bord · R % · ⏎ · ? aide"
        }
        return "1–3 suggestions · R % · ⏎ · ? aide · \(chrome.homeRow) dans la roue"
    }
}
