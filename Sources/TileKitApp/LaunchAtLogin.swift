import Foundation
import Observation
import ServiceManagement

/// Opt-in login item via `SMAppService.mainApp` — off by default, never auto-registers.
@MainActor
@Observable
final class LaunchAtLoginController {
    private(set) var isEnabled: Bool = false
    private(set) var lastError: String?

    init() {
        refresh()
    }

    func refresh() {
        isEnabled = SMAppService.mainApp.status == .enabled
    }

    func setEnabled(_ enabled: Bool) {
        lastError = nil
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            refresh()
        } catch {
            lastError = error.localizedDescription
            refresh()
        }
    }
}
