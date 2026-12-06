import Foundation
import TileKit

enum UserFacingCopy {
    static func applyFailure(_ raw: String) -> String {
        let lower = raw.lowercased()
        if lower.contains("daemon") || lower.contains("socket") || lower.contains("unreachable") {
            return L10n.t(.applyFailedDaemon)
        }
        if lower.contains("incompatible") || lower.contains("minimum") || lower.contains("below") {
            return L10n.t(.applyFailedIncompatible)
        }
        if lower.contains("accessibility") {
            return L10n.t(.applyFailedAccessibility)
        }
        if lower.contains("not running") {
            return L10n.t(.applyFailedNotRunning)
        }
        if raw.hasPrefix("Apply failed: ") {
            let detail = String(raw.dropFirst("Apply failed: ".count))
            return AppLanguageStore.resolved() == .french
                ? "Impossible d’appliquer cette disposition. \(detail)"
                : "Could not apply this layout. \(detail)"
        }
        return raw.isEmpty ? L10n.t(.applyFailedGeneric) : raw
    }

    static func daemonPolicy(_ policy: String) -> String {
        switch policy.lowercased() {
        case "dynamic": return L10n.t(.policyDynamic)
        case "once": return L10n.t(.policyOnce)
        case "unmanaged": return L10n.t(.policyStop)
        default: return policy.capitalized
        }
    }

    static func currentLayoutDetail(kind: LayoutKind, policy: String) -> String {
        L10n.t(.tilingOnSpace, daemonPolicy(policy).lowercased())
    }

    static func unavailableSpaces() -> String {
        L10n.t(.unavailableSpacesDetail)
    }

    static func windowCount(_ n: Int) -> String {
        switch n {
        case 0: return L10n.t(.windowsNone)
        case 1: return L10n.t(.windowsOne)
        default: return L10n.t(.windowsMany, n)
        }
    }

    static func deskChromeTitle(_ chrome: DeskChromeState) -> String {
        switch chrome {
        case .managed(let kind, _): return kind.displayName
        case .unmanaged: return L10n.t(.policyStop)
        case .daemonStopped: return L10n.t(.daemonStopped)
        case .unavailable: return L10n.t(.spacesUnavailable)
        }
    }
}
