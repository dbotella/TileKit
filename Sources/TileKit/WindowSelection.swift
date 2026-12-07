import Foundation

/// Picks tileable windows for the visible desk from a `WindowDiscovery` report.
///
/// Right after a Space switch, CG’s on-screen list often updates before SkyLight’s
/// “current Space” IDs. Every window then looks like `other-space` and the UI
/// briefly (or stuck) reports zero windows. This selector prefers real current-
/// Space hits, then unknown membership, then rehabilitates on-screen windows
/// that were only excluded for stale Space membership.
public enum WindowSelection {
    public static func eligibleOnVisibleDesk(from windows: [WindowInfo]) -> [WindowInfo] {
        let onCurrent = windows.filter {
            $0.eligibility == .eligible && $0.onCurrentSpace == true
        }
        if !onCurrent.isEmpty { return onCurrent }

        let unknown = windows.filter {
            $0.eligibility == .eligible && $0.onCurrentSpace == nil
        }
        if !unknown.isEmpty { return unknown }

        return windows.filter { window in
            window.exclusionReason == "other-space"
                && window.isOnscreen
                && window.layer == 0
                && window.frame.width >= 80
                && window.frame.height >= 80
                && !WindowClassifier.excludedOwnerNames.contains(window.ownerName)
        }
    }
}
