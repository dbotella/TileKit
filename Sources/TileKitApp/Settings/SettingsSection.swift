import Foundation
import TileKit

/// Sidebar destinations for the Settings window.
enum SettingsSection: String, CaseIterable, Identifiable, Hashable {
    case general
    case appearance
    case shortcuts
    case wheel
    case placement
    case tiling
    case desks
    case applications
    case permissions
    case diagnostics
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return L10n.t(.settingsGeneral)
        case .appearance: return L10n.t(.settingsAppearance)
        case .shortcuts: return L10n.t(.settingsShortcuts)
        case .wheel: return L10n.t(.settingsWheel)
        case .placement: return L10n.t(.settingsPlacement)
        case .tiling: return L10n.t(.settingsTiling)
        case .desks: return L10n.t(.settingsDesks)
        case .applications: return L10n.t(.settingsApplications)
        case .permissions: return L10n.t(.settingsPermissions)
        case .diagnostics: return L10n.t(.settingsDiagnostics)
        case .about: return L10n.t(.settingsAbout)
        }
    }

    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .appearance: return "paintbrush"
        case .shortcuts: return "keyboard"
        case .wheel: return "circle.grid.cross"
        case .placement: return "rectangle.split.2x1"
        case .tiling: return "square.split.2x2"
        case .desks: return "rectangle.on.rectangle"
        case .applications: return "app.badge"
        case .permissions: return "hand.raised"
        case .diagnostics: return "stethoscope"
        case .about: return "info.circle"
        }
    }

    var subtitle: String {
        switch self {
        case .general: return L10n.t(.settingsGeneralSub)
        case .appearance: return L10n.t(.settingsAppearanceSub)
        case .shortcuts: return L10n.t(.settingsShortcutsSub)
        case .wheel: return L10n.t(.settingsWheelSub)
        case .placement: return L10n.t(.settingsPlacementSub)
        case .tiling: return L10n.t(.settingsTilingSub)
        case .desks: return L10n.t(.settingsDesksSub)
        case .applications: return L10n.t(.settingsApplicationsSub)
        case .permissions: return L10n.t(.settingsPermissionsSub)
        case .diagnostics: return L10n.t(.settingsDiagnosticsSub)
        case .about: return L10n.t(.settingsAboutSub)
        }
    }

    var searchTerms: [String] {
        switch self {
        case .general:
            return ["session", "espace", "nom", "bureau", "menu", "space", "desk"]
        case .appearance:
            return ["texte", "échelle", "thème", "clair", "sombre", "taille", "language", "langue", "azerty", "qwerty"]
        case .shortcuts:
            return ["clavier", "raccourci", "⌃⌥", "⇧", "hotkey", "binding", "keyboard"]
        case .wheel:
            return ["roue", "geste", "hold", "coin", "aperçu", "fond", "thème", "wheel", "⇧", "placement", "pavage", "option"]
        case .placement:
            return ["rectangle", "maximize", "vert", "snap", "moitié", "plein écran", "pavage", "positionnement", "grille", "colonnes", "compatible"]
        case .tiling:
            return ["gap", "ratio", "bsp", "tiling", "proportion"]
        case .desks:
            return ["recette", "desk", "composer", "workspace", "rappel"]
        case .applications:
            return ["principale", "main", "app", "flottant"]
        case .permissions:
            return ["accessibilité", "tcc", "autorisation", "accessibility"]
        case .diagnostics:
            return ["daemon", "ipc", "urgence", "suspendre", "clavier", "logs"]
        case .about:
            return ["version", "licence", "aide", "license", "help", "rectangle", "yabai", "mit"]
        }
    }

    func matches(query: String) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return true }
        if title.lowercased().contains(needle) { return true }
        if subtitle.lowercased().contains(needle) { return true }
        return searchTerms.contains { $0.lowercased().contains(needle) || needle.contains($0.lowercased()) }
    }
}
