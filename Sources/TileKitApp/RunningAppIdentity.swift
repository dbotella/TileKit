import AppKit
import TileKit

struct RunningAppIdentity: Equatable, Identifiable, Hashable {
    var id: String { bundleID ?? name }
    var name: String
    var bundleID: String?
}

enum RunningAppCatalog {
    static func bundleID(pid: Int32) -> String? {
        NSRunningApplication(processIdentifier: pid)?.bundleIdentifier
    }

    static func resolve(ownerName: String) -> RunningAppIdentity {
        let apps = NSWorkspace.shared.runningApplications
        if let match = apps.first(where: {
            ($0.localizedName ?? $0.bundleURL?.deletingPathExtension().lastPathComponent) == ownerName
        }) {
            return RunningAppIdentity(
                name: match.localizedName ?? ownerName,
                bundleID: match.bundleIdentifier
            )
        }
        return RunningAppIdentity(name: ownerName, bundleID: nil)
    }

    static func identities(from windows: [WindowInfo]) -> [RunningAppIdentity] {
        var seen = Set<String>()
        var result: [RunningAppIdentity] = []
        for window in windows where window.eligibility == .eligible {
            let bundle = bundleID(pid: window.pid)
            let key = bundle ?? window.ownerName
            guard seen.insert(key).inserted else { continue }
            result.append(RunningAppIdentity(name: window.ownerName, bundleID: bundle))
        }
        return result.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    static func candidates(from windows: [WindowInfo]) -> [DeskRecipeWindowCandidate] {
        windows.compactMap { window in
            guard window.eligibility == .eligible else { return nil }
            return DeskRecipeWindowCandidate(
                windowID: window.id,
                ownerName: window.ownerName,
                bundleID: bundleID(pid: window.pid),
                title: window.title
            )
        }
    }
}
