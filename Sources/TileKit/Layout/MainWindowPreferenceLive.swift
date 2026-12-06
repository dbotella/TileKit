import AppKit
import Foundation

extension MainWindowPreference {
    /// Resolves Space-persisted main app (if any) plus the live frontmost PID.
    @MainActor
    public static func resolve(
        explicitMainApp: String? = nil,
        spaceID: UInt64? = nil
    ) -> MainWindowPreference {
        var mainApp = Self.normalized(explicitMainApp)
        if mainApp == nil, let spaceID {
            mainApp = Self.normalized(SpaceConfigStore.loadOrEmpty().config(for: spaceID)?.mainApp)
        }
        return MainWindowPreference(
            mainApp: mainApp,
            frontmostPID: NSWorkspace.shared.frontmostApplication?.processIdentifier
        )
    }

    private static func normalized(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
