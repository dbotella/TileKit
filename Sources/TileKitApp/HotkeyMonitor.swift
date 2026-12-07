import Foundation
import TileKit

enum HotkeyRegistration: Equatable, Sendable {
    case registered
    case failed(OSStatus)
}

/// Facade over `CarbonHotKeyCenter` for ⌃⌥T (panel). Snaps share the same batch reload.
final class HotkeyMonitor: @unchecked Sendable {
    static let shared = HotkeyMonitor()

    private(set) var lastRegistration: HotkeyRegistration = .failed(-1)

    func setHandler(_ handler: @escaping @Sendable () -> Void) {
        CarbonHotKeyCenter.shared.onPanel = handler
    }

    @discardableResult
    func start() -> HotkeyRegistration {
        let outcomes = CarbonHotKeyCenter.shared.reload()
        if let panel = outcomes.first(where: { $0.chord == CarbonChordCatalog.panelT }) {
            lastRegistration = panel.succeeded ? .registered : .failed(panel.status)
        } else {
            lastRegistration = .failed(-1)
        }
        return lastRegistration
    }

    func stop() {
        CarbonHotKeyCenter.shared.stop()
        lastRegistration = .failed(-1)
    }
}
