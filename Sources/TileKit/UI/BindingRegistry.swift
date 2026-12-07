import Carbon.HIToolbox
import Foundation

/// `eventHotKeyExistsErr` (-9878) — another process already owns the combo.
public let carbonHotKeyExistsStatus = OSStatus(eventHotKeyExistsErr)

/// One exact chord owned by Carbon `RegisterEventHotKey` (ADR 029).
public struct CarbonChord: Hashable, Sendable, Equatable {
    public var keyCode: UInt16
    public var control: Bool
    public var option: Bool
    public var shift: Bool
    public var command: Bool

    public init(
        keyCode: UInt16,
        control: Bool,
        option: Bool,
        shift: Bool = false,
        command: Bool = false
    ) {
        self.keyCode = keyCode
        self.control = control
        self.option = option
        self.shift = shift
        self.command = command
    }

    public func matches(
        keyCode: Int,
        control: Bool,
        option: Bool,
        shift: Bool,
        command: Bool
    ) -> Bool {
        Int(self.keyCode) == keyCode
            && self.control == control
            && self.option == option
            && self.shift == shift
            && self.command == command
    }
}

/// Immutable view of Carbon-owned exacts. Replaced as a whole — never mutated in place.
public struct BindingSnapshot: Sendable, Equatable {
    public var chords: Set<CarbonChord>

    public init(chords: Set<CarbonChord> = []) {
        self.chords = chords
    }

    public init(chords: [CarbonChord]) {
        self.chords = Set(chords)
    }

    public func containsCarbonExact(
        keyCode: Int,
        control: Bool,
        option: Bool,
        shift: Bool,
        command: Bool
    ) -> Bool {
        chords.contains {
            $0.matches(
                keyCode: keyCode,
                control: control,
                option: option,
                shift: shift,
                command: command
            )
        }
    }

    /// Seed used until snaps migrate fully to Carbon: ⌃⌥T (panel / HotkeyMonitor).
    public static let panelT = BindingSnapshot(chords: [
        CarbonChord(keyCode: 17, control: true, option: true, shift: false, command: false),
    ])
}

/// Per-chord Carbon registration outcome (feeds Settings status + snapshot build).
public struct CarbonRegistrationOutcome: Sendable, Equatable {
    public var chord: CarbonChord
    public var status: OSStatus

    public init(chord: CarbonChord, status: OSStatus) {
        self.chord = chord
        self.status = status
    }

    public var succeeded: Bool { status == noErr }

    /// `eventHotKeyExistsErr` when another client already owns the combo.
    /// Provisional until scenario B confirms macOS actually returns -9878 for
    /// Rectangle conflicts (both registrations may succeed and both fire).
    public var isHotKeyExists: Bool { status == carbonHotKeyExistsStatus }
}

/// Main-thread writer / tap-thread reader for Carbon exacts (ADR 029).
///
/// `replace` always swaps the **entire** snapshot. When migrating snaps, register
/// the whole batch in Carbon first, then publish **only the chords that actually
/// registered** in one `replace` (or `publishRegistered`) — never call `replace`
/// once per shortcut or each call wipes the previous set.
public final class BindingRegistry: @unchecked Sendable {
    public static let shared = BindingRegistry(initial: .panelT)

    private let lock = NSLock()
    private var _snapshot: BindingSnapshot

    public init(initial: BindingSnapshot = BindingSnapshot()) {
        _snapshot = initial
    }

    /// Atomic publish — callers pass a fresh immutable snapshot.
    public func replace(_ snapshot: BindingSnapshot) {
        lock.lock()
        _snapshot = snapshot
        lock.unlock()
    }

    /// Publish only successfully registered chords (one shot after a batch register).
    @discardableResult
    public func publishRegistered(_ outcomes: [CarbonRegistrationOutcome]) -> BindingSnapshot {
        let snap = BindingSnapshot(chords: outcomes.filter(\.succeeded).map(\.chord))
        replace(snap)
        return snap
    }

    /// Frozen copy for the tap thread (safe to retain across a single event).
    public func snapshot() -> BindingSnapshot {
        lock.lock()
        defer { lock.unlock() }
        return _snapshot
    }
}
