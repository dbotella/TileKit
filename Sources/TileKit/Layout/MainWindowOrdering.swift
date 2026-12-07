import Foundation

/// Preference for which window occupies the primary pane in main-* / stack layouts.
public struct MainWindowPreference: Equatable, Sendable {
    /// Preferred application owner name (CGWindow owner), e.g. `"Cursor"`, `"Ghostty"`.
    public var mainApp: String?
    /// Frontmost process — used when `mainApp` is unset or absent on the Space.
    public var frontmostPID: Int32?

    public init(mainApp: String? = nil, frontmostPID: Int32? = nil) {
        self.mainApp = mainApp
        self.frontmostPID = frontmostPID
    }
}

/// Builds `LayoutWindow` orderKeys so the preferred window is first (primary pane).
public enum MainWindowOrdering {
    public static func layoutWindows(
        from windows: [WindowInfo],
        preference: MainWindowPreference = MainWindowPreference()
    ) -> [LayoutWindow] {
        let sorted = prioritize(windows, preference: preference)
        return sorted.enumerated().map { index, window in
            LayoutWindow(id: window.id, orderKey: UInt64(index), minSize: .zero)
        }
    }

    public static func prioritize(
        _ windows: [WindowInfo],
        preference: MainWindowPreference
    ) -> [WindowInfo] {
        guard !windows.isEmpty else { return [] }

        var remaining = windows
        var ordered: [WindowInfo] = []

        if let mainApp = normalized(preference.mainApp),
           let index = remaining.firstIndex(where: { matches(owner: $0.ownerName, preference: mainApp) })
        {
            ordered.append(remaining.remove(at: index))
        }

        if let pid = preference.frontmostPID, !FrontmostPIDCapture.isTileKitPID(pid) {
            // Preserve discovery order among frontmost-PID windows (front→back).
            let front = remaining.filter { $0.pid == pid }
            ordered.append(contentsOf: front)
            remaining.removeAll { $0.pid == pid }
        }

        // Keep arrival / z-order — never sort by CGWindowID (oldest wins Ghostty).
        ordered.append(contentsOf: remaining)
        return ordered
    }

    public static func matches(owner: String, preference: String) -> Bool {
        let left = owner.trimmingCharacters(in: .whitespacesAndNewlines)
        let right = preference.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !left.isEmpty, !right.isEmpty else { return false }
        return left.localizedCaseInsensitiveCompare(right) == .orderedSame
            || left.localizedCaseInsensitiveContains(right)
            || right.localizedCaseInsensitiveContains(left)
    }

    private static func normalized(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
