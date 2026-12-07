import Carbon.HIToolbox
import Foundation
import TileKit

enum HotkeyRegistration: Equatable, Sendable {
    case registered
    case failed(OSStatus)
}

/// Global Control+Option+T → show layout selector. No TCC required (Carbon hotkey).
final class HotkeyMonitor: @unchecked Sendable {
    static let shared = HotkeyMonitor()

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private let lock = NSLock()
    private var fireHandler: (@Sendable () -> Void)?
    private(set) var lastRegistration: HotkeyRegistration = .failed(-1)

    private let signature: OSType = 0x544B4854 // 'TKHT'
    private let hotKeyNumericID: UInt32 = 1

    func setHandler(_ handler: @escaping @Sendable () -> Void) {
        lock.lock()
        fireHandler = handler
        lock.unlock()
    }

    @discardableResult
    func start() -> HotkeyRegistration {
        lock.lock()
        defer { lock.unlock() }
        if hotKeyRef != nil {
            lastRegistration = .registered
            BindingRegistry.shared.replace(.panelT)
            return .registered
        }

        var spec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { (_, event, userData) -> OSStatus in
                guard let event, let userData else { return OSStatus(eventNotHandledErr) }
                var hotKeyID = EventHotKeyID()
                let err = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                guard err == noErr else { return err }
                let monitor = Unmanaged<HotkeyMonitor>.fromOpaque(userData).takeUnretainedValue()
                if hotKeyID.id == monitor.hotKeyNumericID {
                    monitor.lock.lock()
                    let handler = monitor.fireHandler
                    monitor.lock.unlock()
                    handler?()
                }
                return noErr
            },
            1,
            &spec,
            Unmanaged.passUnretained(self).toOpaque(),
            &handlerRef
        )
        guard handlerStatus == noErr else {
            lastRegistration = .failed(handlerStatus)
            BindingRegistry.shared.replace(BindingSnapshot())
            return lastRegistration
        }

        var ref: EventHotKeyRef?
        let id = EventHotKeyID(signature: signature, id: hotKeyNumericID)
        let registerStatus = RegisterEventHotKey(
            UInt32(kVK_ANSI_T),
            UInt32(controlKey | optionKey),
            id,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        if registerStatus == noErr {
            hotKeyRef = ref
            lastRegistration = .registered
            // Same transaction as RegisterEventHotKey — never leave a stale snapshot.
            BindingRegistry.shared.replace(.panelT)
        } else {
            lastRegistration = .failed(registerStatus)
            BindingRegistry.shared.replace(BindingSnapshot())
        }
        return lastRegistration
    }

    func stop() {
        lock.lock()
        defer { lock.unlock() }
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let handlerRef {
            RemoveEventHandler(handlerRef)
            self.handlerRef = nil
        }
        // Pause / re-register / terminate: tap must not believe Carbon still owns ⌃⌥T.
        BindingRegistry.shared.replace(BindingSnapshot())
        lastRegistration = .failed(-1)
    }
}
