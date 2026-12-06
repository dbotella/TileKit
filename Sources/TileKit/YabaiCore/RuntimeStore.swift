import Foundation

/// Process-local yabai runtime (daemon will replace with LaunchAgent later).
@MainActor
public enum RuntimeStore {
    public static let shared = WindowManager(dryRun: true)

    public static func refreshFromSystem(apply: Bool = false) -> WindowManagerFlushResult {
        let displays = DisplayDiscovery.discover()
        let windows = WindowDiscovery.discover()
        shared.reconcile(windowsReport: windows, displays: displays)
        if let focused = windows.windows.first(where: { $0.eligibility == .eligible })?.id {
            shared.focusedWindowID = focused
        }
        return shared.flush(apply: apply)
    }
}
