import AppKit
import Foundation
import TileKit

/// Central kill switch + sleep/wake recovery for every TileKit input path (0.16).
@MainActor
final class InputInterceptionController {
    static let shared = InputInterceptionController()

    private var sleepObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private weak var model: AppModel?

    var isSuspended: Bool {
        InputInterceptionSettings.isSuspended
    }

    func attach(model: AppModel) {
        self.model = model
        installSleepWakeObservers()
        applySuspendedState(InputInterceptionSettings.isSuspended, announce: false)
    }

    func setSuspended(_ suspended: Bool) {
        InputInterceptionSettings.setSuspended(suspended)
        applySuspendedState(suspended, announce: true)
    }

    func toggleSuspended() {
        setSuspended(!isSuspended)
    }

    /// Re-bind taps after wake or Accessibility re-grant (unless suspended).
    func resumeIfAllowed() {
        guard !InputInterceptionSettings.isSuspended else { return }
        LayoutWheelController.shared.startMonitor()
        if model?.greenButtonMaximizeEnabled == true {
            GreenButtonInterceptor.shared.setEnabled(true)
        }
        _ = HotkeyMonitor.shared.start()
    }

    private func applySuspendedState(_ suspended: Bool, announce: Bool) {
        ModifierHoldMonitor.shared.postSystemEvent(.suspendToggled(suspended))
        if suspended {
            LayoutWheelController.shared.stopMonitor()
            GreenButtonInterceptor.shared.stop()
            HotkeyMonitor.shared.stop()
            if announce {
                model?.lastMessage = "Interception clavier suspendue — ⌃⌥ et taps off"
                model?.hotkeyStatus = "suspendu"
            }
        } else {
            resumeIfAllowed() // includes Carbon ⌃⌥T backup via HotkeyMonitor
            if announce {
                model?.lastMessage = "Interception clavier rétablie"
                model?.refreshHotkeyStatusChip()
            }
        }
        model?.inputInterceptionSuspended = suspended
    }

    private func installSleepWakeObservers() {
        let center = NSWorkspace.shared.notificationCenter
        if sleepObserver == nil {
            sleepObserver = center.addObserver(
                forName: NSWorkspace.willSleepNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    ModifierHoldMonitor.shared.postSystemEvent(.sleep)
                    LayoutWheelController.shared.stopMonitor()
                    GreenButtonInterceptor.shared.stop()
                    self?.model?.lastMessage = "Veille — taps suspendus temporairement"
                }
            }
        }
        if wakeObserver == nil {
            wakeObserver = center.addObserver(
                forName: NSWorkspace.didWakeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    ModifierHoldMonitor.shared.postSystemEvent(.wake)
                    self?.resumeIfAllowed()
                    self?.model?.lastMessage = "Réveil — taps rétablis"
                }
            }
        }
    }
}
