import Foundation

/// Pure rules for whether TileKit may swallow a key event.
/// Goal: never interfere with Option-generated characters (AZERTY `|`, `\\`, `@`, …).
public enum KeyboardConsumePolicy {
    public struct Flags: Equatable, Sendable {
        public var control: Bool
        public var option: Bool
        public var shift: Bool
        public var command: Bool

        public init(control: Bool, option: Bool, shift: Bool, command: Bool) {
            self.control = control
            self.option = option
            self.shift = shift
            self.command = command
        }

        /// TileKit’s wheel chord: Control+Option without Command.
        public var isWheelChord: Bool {
            control && option && !command
        }

        /// Option typing (possibly with Shift) and no Control — must always pass.
        public var isOptionTyping: Bool {
            option && !control && !command
        }
    }

    public enum Phase: String, Sendable, Equatable {
        case idle
        case armed
        case expert
        case holding
        case suppressed
    }

    /// Whether a keyDown may be consumed (swallowed). Pass-through is the default.
    public static func mayConsumeKeyDown(
        flags: Flags,
        phase: Phase,
        isWheelOwnedKey: Bool,
        snapsEnabled: Bool,
        isSnapKey: Bool,
        interceptionSuspended: Bool
    ) -> Bool {
        if interceptionSuspended { return false }
        // Never touch Option-generated characters (pipe, brackets, …).
        if flags.isOptionTyping { return false }
        if !flags.isWheelChord {
            // Without ⌃⌥, only an already-active HUD/expert session may own keys.
            switch phase {
            case .holding, .expert:
                return isWheelOwnedKey
            case .idle, .armed, .suppressed:
                return false
            }
        }
        // ⌃⌥ chord present:
        if snapsEnabled, isSnapKey, phase != .holding, phase != .expert {
            return true
        }
        switch phase {
        case .holding, .expert:
            return isWheelOwnedKey
        case .armed, .idle, .suppressed:
            // Contaminate / expert commit paths swallow only after expert commit
            // (handled by caller returning phase==expert). Default: do not swallow.
            return false
        }
    }
}
