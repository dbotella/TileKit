import AppKit
import Carbon.HIToolbox
import Foundation
import TileKit

/// Batch Carbon `RegisterEventHotKey` for panel ⌃⌥T + enabled positioning snaps (ADR 029).
/// One install handler, one `BindingRegistry.publishRegistered` after the whole lot.
final class CarbonHotKeyCenter: @unchecked Sendable {
    static let shared = CarbonHotKeyCenter()

    /// Numeric IDs: 1 = panel T, 100+ = snaps (stable per action rawValue hash).
    private static let panelID: UInt32 = 1
    private static let snapIDBase: UInt32 = 100

    var onPanel: (@Sendable () -> Void)?
    var onSnap: (@Sendable (RectangleSnapAction, Int) -> Void)?

    private let lock = NSLock()
    private var handlerRef: EventHandlerRef?
    private var hotKeyRefs: [UInt32: EventHotKeyRef] = [:]
    private var idToSnap: [UInt32: RectangleSnapAction] = [:]
    private(set) var statuses: [String: BindingStatus] = [:]
    private(set) var lastOutcomes: [CarbonRegistrationOutcome] = []

    private let signature: OSType = 0x544B4854 // 'TKHT'

    private var lastSnap: RectangleSnapAction?
    private var lastSizeIndex: Int = 0
    private var lastSnapAt: TimeInterval = 0
    private let continueWindow: TimeInterval = 1.5

    private init() {}

    /// Unregister everything, register panel + enabled snaps, publish snapshot once.
    @discardableResult
    func reload(defaults: UserDefaults = .standard) -> [CarbonRegistrationOutcome] {
        lock.lock()
        defer { lock.unlock() }
        unregisterAllLocked()
        ensureHandlerLocked()

        var outcomes: [CarbonRegistrationOutcome] = []
        var nextStatuses: [String: BindingStatus] = [:]

        // Panel ⌃⌥T
        let panelStatus = registerLocked(
            id: Self.panelID,
            keyCode: CarbonChordCatalog.panelT.keyCode,
            modifiers: UInt32(controlKey | optionKey)
        )
        outcomes.append(CarbonRegistrationOutcome(chord: CarbonChordCatalog.panelT, status: panelStatus))
        nextStatuses["panel.t"] = panelStatus == noErr ? .active : .failed(panelStatus)

        // Enabled positioning snaps
        for action in PlacementAction.positioningCases where PlacementBindingStore.isEnabled(action, defaults: defaults) {
            guard let snap = action.snapAction else { continue }
            let chord = CarbonChordCatalog.chord(for: snap)
            let id = Self.snapIDBase + UInt32(RectangleSnapAction.allCases.firstIndex(of: snap) ?? 0)
            let status = registerLocked(
                id: id,
                keyCode: chord.keyCode,
                modifiers: UInt32(controlKey | optionKey)
            )
            if status == noErr {
                idToSnap[id] = snap
            }
            outcomes.append(CarbonRegistrationOutcome(chord: chord, status: status))
            nextStatuses[action.catalogID] = status == noErr ? .active : .failed(status)
        }

        lastOutcomes = outcomes
        statuses = nextStatuses
        BindingRegistry.shared.publishRegistered(outcomes)
        return outcomes
    }

    func stop() {
        lock.lock()
        defer { lock.unlock() }
        unregisterAllLocked()
        if let handlerRef {
            RemoveEventHandler(handlerRef)
            self.handlerRef = nil
        }
        statuses = statuses.mapValues { _ in .paused }
        BindingRegistry.shared.replace(BindingSnapshot())
    }

    func status(forCatalogID id: String) -> BindingStatus? {
        lock.lock()
        defer { lock.unlock() }
        return statuses[id]
    }

    func failedBindings() -> [(String, OSStatus)] {
        lock.lock()
        defer { lock.unlock() }
        return statuses.compactMap { key, value in
            if case let .failed(status) = value { return (key, status) }
            return nil
        }
        .sorted { $0.0 < $1.0 }
    }

    // MARK: - Private

    private func ensureHandlerLocked() {
        guard handlerRef == nil else { return }
        var spec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        _ = InstallEventHandler(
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
                let center = Unmanaged<CarbonHotKeyCenter>.fromOpaque(userData).takeUnretainedValue()
                center.handleHotKey(id: hotKeyID.id)
                return noErr
            },
            1,
            &spec,
            Unmanaged.passUnretained(self).toOpaque(),
            &handlerRef
        )
    }

    private func registerLocked(id: UInt32, keyCode: UInt16, modifiers: UInt32) -> OSStatus {
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(keyCode),
            modifiers,
            EventHotKeyID(signature: signature, id: id),
            GetApplicationEventTarget(),
            0,
            &ref
        )
        if status == noErr, let ref {
            hotKeyRefs[id] = ref
        }
        return status
    }

    private func unregisterAllLocked() {
        for (_, ref) in hotKeyRefs {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
        idToSnap.removeAll()
    }

    private func handleHotKey(id: UInt32) {
        if id == Self.panelID {
            let handler = onPanel
            DispatchQueue.main.async { handler?() }
            return
        }
        lock.lock()
        let snap = idToSnap[id]
        lock.unlock()
        guard let snap else { return }
        let sizeIndex = nextSizeIndex(for: snap)
        let handler = onSnap
        DispatchQueue.main.async { handler?(snap, sizeIndex) }
    }

    private func nextSizeIndex(for action: RectangleSnapAction) -> Int {
        let now = ProcessInfo.processInfo.systemUptime
        defer {
            lastSnap = action
            lastSnapAt = now
        }
        guard ChordFSM.cyclesSize(action) else {
            lastSizeIndex = 0
            return 0
        }
        if lastSnap == action, now - lastSnapAt <= continueWindow {
            let next = ChordFSM.nextSizeIndex(lastSizeIndex, for: action)
            lastSizeIndex = next
            return next
        }
        lastSizeIndex = 0
        return 0
    }
}
