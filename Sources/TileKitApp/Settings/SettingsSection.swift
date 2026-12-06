import Foundation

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
        case .general: return "Général"
        case .appearance: return "Apparence"
        case .shortcuts: return "Raccourcis"
        case .wheel: return "Roue et gestes"
        case .placement: return "Placement"
        case .tiling: return "Tiling dynamique"
        case .desks: return "Bureaux et recettes"
        case .applications: return "Applications"
        case .permissions: return "Permissions"
        case .diagnostics: return "Diagnostics"
        case .about: return "À propos"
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
        case .general: return "Comportement de TileKit sur ton Mac."
        case .appearance: return "Texte, thèmes et surfaces."
        case .shortcuts: return "Organiser, déplacer et composer."
        case .wheel: return "Activation, aperçu et thème de la roue."
        case .placement: return "Snaps une fenêtre et bouton vert."
        case .tiling: return "Écarts, proportions et politique."
        case .desks: return "Recettes et Workspace Composer."
        case .applications: return "Fenêtre principale et règles."
        case .permissions: return "Accessibilité et récupération."
        case .diagnostics: return "Daemon, interception et urgence."
        case .about: return "Version et aide."
        }
    }

    var searchTerms: [String] {
        switch self {
        case .general:
            return ["session", "espace", "nom", "bureau", "menu"]
        case .appearance:
            return ["texte", "échelle", "thème", "clair", "sombre", "taille"]
        case .shortcuts:
            return ["clavier", "raccourci", "⌃⌥", "hotkey", "binding"]
        case .wheel:
            return ["roue", "geste", "hold", "coin", "aperçu", "fond", "thème"]
        case .placement:
            return ["rectangle", "maximize", "vert", "snap", "moitié", "plein écran"]
        case .tiling:
            return ["gap", "ratio", "bsp", "tiling", "proportion"]
        case .desks:
            return ["recette", "desk", "composer", "workspace", "rappel"]
        case .applications:
            return ["principale", "main", "app", "flottant"]
        case .permissions:
            return ["accessibilité", "tcc", "autorisation"]
        case .diagnostics:
            return ["daemon", "ipc", "urgence", "suspendre", "clavier", "logs"]
        case .about:
            return ["version", "licence", "aide"]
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
