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

    /// Re-bind taps after wake or Accessibility re-grant (unless suspended / master off).
    func resumeIfAllowed() {
        guard !InputInterceptionSettings.isSuspended else { return }
        guard MasterEnableSettings.isEnabled() else { return }
        LayoutWheelController.shared.startMonitor()
        if model?.greenButtonMaximizeEnabled == true {
            GreenButtonInterceptor.shared.setEnabled(true)
        }
        _ = HotkeyMonitor.shared.start()
    }

    /// LockIME-style master enable — stops automation without the emergency suspend flag.
    func setMasterEnabled(_ enabled: Bool, announce: Bool = true) {
        MasterEnableSettings.setEnabled(enabled)
        model?.masterEnabled = enabled
        if enabled {
            if !InputInterceptionSettings.isSuspended {
                resumeIfAllowed()
            }
            if announce {
                model?.lastMessage = L10n.t(.masterEnabledOn)
            }
        } else {
            LayoutWheelController.shared.stopMonitor()
            GreenButtonInterceptor.shared.stop()
            HotkeyMonitor.shared.stop()
            if announce {
                model?.lastMessage = L10n.t(.masterEnabledOff)
                model?.hotkeyStatus = L10n.t(.menuDisabledShort)
            }
        }
        model?.refreshHotkeyStatusChip()
        model?.reloadMenuBarIcon()
    }

    private func applySuspendedState(_ suspended: Bool, announce: Bool) {
        ModifierHoldMonitor.shared.postSystemEvent(.suspendToggled(suspended))
        if suspended {
            LayoutWheelController.shared.stopMonitor()
            GreenButtonInterceptor.shared.stop()
            HotkeyMonitor.shared.stop()
            if announce {
                model?.lastMessage = L10n.t(.interceptionSuspended)
                model?.hotkeyStatus = L10n.t(.hotkeyStatusSuspended)
            }
        } else {
            resumeIfAllowed() // includes Carbon ⌃⌥T backup via HotkeyMonitor
            if announce {
                model?.lastMessage = L10n.t(.interceptionResumed)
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
                    self?.model?.lastMessage = L10n.t(.idleSuspended)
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
                    self?.model?.lastMessage = L10n.t(.idleResumed)
                }
            }
        }
    }
}
