import AppKit
import Foundation

public enum WindowManagerProbe {
    private struct Candidate: Sendable {
        let name: String
        let bundleIdentifiers: [String]
        let processNames: [String]
    }

    private static let candidates: [Candidate] = [
        Candidate(name: "yabai", bundleIdentifiers: [], processNames: ["yabai"]),
        Candidate(name: "Amethyst", bundleIdentifiers: ["com.amethyst.Amethyst"], processNames: ["Amethyst"]),
        Candidate(name: "Rectangle", bundleIdentifiers: ["com.knollsoft.Rectangle"], processNames: ["Rectangle"]),
        Candidate(name: "Rectangle Pro", bundleIdentifiers: ["com.knollsoft.RectanglePro"], processNames: ["Rectangle Pro"]),
        Candidate(name: "Moom", bundleIdentifiers: ["com.manytricks.Moom"], processNames: ["Moom"]),
        Candidate(name: "Hammerspoon", bundleIdentifiers: ["org.hammerspoon.Hammerspoon"], processNames: ["Hammerspoon"]),
        Candidate(name: "Aerospace", bundleIdentifiers: ["bobko.aerospace"], processNames: ["aerospace"]),
        Candidate(name: "Spectacle", bundleIdentifiers: ["com.divisiblebyzero.Spectacle"], processNames: ["Spectacle"]),
        Candidate(name: "BetterTouchTool", bundleIdentifiers: ["com.hegenberg.BetterTouchTool"], processNames: ["BetterTouchTool"]),
        Candidate(name: "Raycast", bundleIdentifiers: ["com.raycast.macos"], processNames: ["Raycast"]),
    ]

    @MainActor
    public static func detect() -> [WindowManagerInfo] {
        let apps = NSWorkspace.shared.runningApplications
        let bundleIDs = Set(apps.compactMap(\.bundleIdentifier))
        let processNames = Set(apps.compactMap { $0.localizedName })

        return candidates.map { candidate in
            let byBundle = candidate.bundleIdentifiers.contains { bundleIDs.contains($0) }
            let byName = candidate.processNames.contains { processNames.contains($0) }
            let running = byBundle || byName
            let detail: String?
            if running {
                detail = "Detected as a running process."
            } else {
                detail = "Not currently running."
            }
            return WindowManagerInfo(
                name: candidate.name,
                bundleIdentifier: candidate.bundleIdentifiers.first,
                running: running,
                detail: detail
            )
        }
    }
}
