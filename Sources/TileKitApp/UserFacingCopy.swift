import Foundation
import TileKit

enum UserFacingCopy {
    static func applyFailure(_ raw: String) -> String {
        let lower = raw.lowercased()
        if lower.contains("daemon") || lower.contains("socket") || lower.contains("unreachable") {
            return "Le service TileKit ne répond pas — démarre-le dans Réglages."
        }
        if lower.contains("incompatible") || lower.contains("minimum") || lower.contains("below") {
            return "Cette disposition ne convient pas aux fenêtres ouvertes sur ce bureau."
        }
        if lower.contains("accessibility") {
            return "Active TileKit dans Accessibilité, puis Quitte & relance — le simple interrupteur ne suffit pas après une recompilation."
        }
        if lower.contains("not running") {
            return "Le service TileKit n’est pas lancé — démarre-le, puis réessaie."
        }
        if raw.hasPrefix("Apply failed: ") {
            return "Impossible d’appliquer cette disposition. \(String(raw.dropFirst("Apply failed: ".count)))"
        }
        return raw.isEmpty ? "Une erreur est survenue." : raw
    }

    static func daemonPolicy(_ policy: String) -> String {
        switch policy.lowercased() {
        case "dynamic": return "Dynamique"
        case "once": return "Une fois"
        case "unmanaged": return "Arrêt"
        default: return policy.capitalized
        }
    }

    static func currentLayoutDetail(kind: LayoutKind, policy: String) -> String {
        "Tiling \(daemonPolicy(policy).lowercased()) sur ce Space"
    }

    static func unavailableSpaces() -> String {
        "Ce Mac ne peut pas indiquer les Spaces à TileKit."
    }

    static func windowCount(_ n: Int) -> String {
        n == 0 ? "Aucune fenêtre" : (n == 1 ? "1 fenêtre" : "\(n) fenêtres")
    }

    static func deskChromeTitle(_ chrome: DeskChromeState) -> String {
        switch chrome {
        case .managed(let kind, _): return kind.displayName
        case .unmanaged: return "Arrêt"
        case .daemonStopped: return "Daemon arrêté"
        case .unavailable: return "Spaces indisponibles"
        }
    }
}
