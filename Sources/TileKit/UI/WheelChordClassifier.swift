import CoreGraphics
import Foundation

/// Which wheel a hold / expert flick should open.
public enum WheelChordKind: String, Sendable, Equatable {
    case paving
    case placement
}

/// Modifier snapshot for classification (pure — no event tap).
public struct WheelChordInput: Equatable, Sendable {
    public var control: Bool
    public var option: Bool
    public var shift: Bool
    public var command: Bool
    /// Device-dependent Option side when known (`nil` = unknown / not distinguished).
    public var leftOption: Bool?
    public var rightOption: Bool?

    public init(
        control: Bool,
        option: Bool,
        shift: Bool,
        command: Bool,
        leftOption: Bool? = nil,
        rightOption: Bool? = nil
    ) {
        self.control = control
        self.option = option
        self.shift = shift
        self.command = command
        self.leftOption = leftOption
        self.rightOption = rightOption
    }

    public static func from(rawFlags: UInt64) -> WheelChordInput {
        let leftBit = (rawFlags & WheelChordClassifier.leftOptionBit) != 0
        let rightBit = (rawFlags & WheelChordClassifier.rightOptionBit) != 0
        return WheelChordInput(
            control: (rawFlags & CGEventFlags.maskControl.rawValue) != 0,
            option: (rawFlags & CGEventFlags.maskAlternate.rawValue) != 0,
            shift: (rawFlags & CGEventFlags.maskShift.rawValue) != 0,
            command: (rawFlags & CGEventFlags.maskCommand.rawValue) != 0,
            leftOption: leftBit || rightBit ? leftBit : nil,
            rightOption: leftBit || rightBit ? rightBit : nil
        )
    }

    public static func from(flags: CGEventFlags) -> WheelChordInput {
        from(rawFlags: flags.rawValue)
    }
}

/// Which wheels may arm, plus the advanced left/right Option option.
public struct WheelChordContext: Equatable, Sendable {
    public var pavingEnabled: Bool
    public var placementEnabled: Bool
    public var sideDistinctionEnabled: Bool

    public init(
        pavingEnabled: Bool,
        placementEnabled: Bool,
        sideDistinctionEnabled: Bool
    ) {
        self.pavingEnabled = pavingEnabled
        self.placementEnabled = placementEnabled
        self.sideDistinctionEnabled = sideDistinctionEnabled
    }

    public static func fromSettings(
        defaults: UserDefaults = .standard
    ) -> WheelChordContext {
        WheelChordContext(
            pavingEnabled: WheelHoldSettings.isEnabled(defaults: defaults),
            placementEnabled: PlacementWheelHoldSettings.isEnabled(defaults: defaults),
            sideDistinctionEnabled: WheelSideDistinctionSettings.isEnabled(defaults: defaults)
        )
    }
}

/// Locks the wheel kind at arming / expert commit so later Shift flips are ignored.
public struct WheelKindLock: Equatable, Sendable {
    public private(set) var kind: WheelChordKind?

    public init(kind: WheelChordKind? = nil) {
        self.kind = kind
    }

    @discardableResult
    public mutating func resolve(_ candidate: WheelChordKind?) -> WheelChordKind? {
        if let kind { return kind }
        kind = candidate
        return kind
    }

    public mutating func reset() {
        kind = nil
    }
}

/// Classifies ⌃⌥(+⇧) holds into paving vs placement.
///
/// - Hyper (⌃⌥⇧⌘) is excluded: `command` must be absent.
/// - Shift is ignored for *chord presence* (release Shift first does not end the gesture).
/// - Kind is chosen from modifiers at arm / expert time; callers lock with `WheelKindLock`.
public enum WheelChordClassifier {
    /// From `IOLLEvent.h` (`NX_DEVICE*KEYMASK`).
    public static let leftControlBit: UInt64 = 0x0000_0001
    public static let rightControlBit: UInt64 = 0x0000_2000
    public static let leftOptionBit: UInt64 = 0x0000_0020
    public static let rightOptionBit: UInt64 = 0x0000_0040

    /// ⌃+⌥ without ⌘. Shift does **not** affect activity (rule 3).
    public static func baseChordActive(_ input: WheelChordInput) -> Bool {
        input.control && input.option && !input.command
    }

    public static func kind(
        input: WheelChordInput,
        context: WheelChordContext
    ) -> WheelChordKind? {
        guard baseChordActive(input) else { return nil }
        guard context.pavingEnabled || context.placementEnabled else { return nil }

        if context.pavingEnabled, !context.placementEnabled {
            return .paving
        }
        if context.placementEnabled, !context.pavingEnabled {
            return .placement
        }

        // Both enabled.
        if input.shift {
            return .placement
        }
        if context.sideDistinctionEnabled, input.rightOption == true {
            return .placement
        }
        return .paving
    }

    public static func kind(
        rawFlags: UInt64,
        context: WheelChordContext
    ) -> WheelChordKind? {
        kind(input: .from(rawFlags: rawFlags), context: context)
    }

    public static func kind(
        flags: CGEventFlags,
        context: WheelChordContext
    ) -> WheelChordKind? {
        kind(rawFlags: flags.rawValue, context: context)
    }
}

public enum WheelSideDistinctionSettings {
    public static let defaultsKey = "wheelSideDistinctionEnabled"

    public static func isEnabled(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: defaultsKey)
    }

    public static func setEnabled(_ enabled: Bool, defaults: UserDefaults = .standard) {
        defaults.set(enabled, forKey: defaultsKey)
    }
}
