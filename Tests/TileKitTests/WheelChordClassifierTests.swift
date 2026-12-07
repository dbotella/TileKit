import CoreGraphics
import Testing
@testable import TileKit

@Suite("Wheel chord classifier")
struct WheelChordClassifierTests {
    private func input(
        control: Bool = true,
        option: Bool = true,
        shift: Bool = false,
        command: Bool = false,
        leftOption: Bool? = nil,
        rightOption: Bool? = nil
    ) -> WheelChordInput {
        WheelChordInput(
            control: control,
            option: option,
            shift: shift,
            command: command,
            leftOption: leftOption,
            rightOption: rightOption
        )
    }

    private let placementOnly = WheelChordContext(
        pavingEnabled: false,
        placementEnabled: true,
        sideDistinctionEnabled: false
    )
    private let pavingOnly = WheelChordContext(
        pavingEnabled: true,
        placementEnabled: false,
        sideDistinctionEnabled: false
    )
    private let both = WheelChordContext(
        pavingEnabled: true,
        placementEnabled: true,
        sideDistinctionEnabled: false
    )
    private let bothSides = WheelChordContext(
        pavingEnabled: true,
        placementEnabled: true,
        sideDistinctionEnabled: true
    )

    // MARK: - Base chord / Hyper

    @Test("base chord ignores Shift; Hyper is inactive")
    func baseChordAndHyper() {
        #expect(WheelChordClassifier.baseChordActive(input()))
        #expect(WheelChordClassifier.baseChordActive(input(shift: true)))
        #expect(!WheelChordClassifier.baseChordActive(input(command: true)))
        #expect(!WheelChordClassifier.baseChordActive(input(shift: true, command: true)))
        #expect(!WheelChordClassifier.baseChordActive(input(control: false)))
        #expect(!WheelChordClassifier.baseChordActive(input(option: false)))
    }

    @Test("Hyper (⌃⌥⇧⌘) opens no wheel")
    func hyperExcluded() {
        let hyper = input(shift: true, command: true)
        #expect(WheelChordClassifier.kind(input: hyper, context: both) == nil)
        #expect(WheelChordClassifier.kind(input: hyper, context: placementOnly) == nil)
        #expect(WheelChordClassifier.kind(input: hyper, context: pavingOnly) == nil)
    }

    // MARK: - Profiles

    @Test("placement-only profile: ⌃⌥ and ⌃⌥⇧ both place")
    func placementProfile() {
        #expect(WheelChordClassifier.kind(input: input(), context: placementOnly) == .placement)
        #expect(WheelChordClassifier.kind(input: input(shift: true), context: placementOnly) == .placement)
    }

    @Test("paving-only profile: ⌃⌥ and ⌃⌥⇧ both pave")
    func pavingProfile() {
        #expect(WheelChordClassifier.kind(input: input(), context: pavingOnly) == .paving)
        #expect(WheelChordClassifier.kind(input: input(shift: true), context: pavingOnly) == .paving)
    }

    @Test("both profile: Shift selects placement")
    func bothProfileShift() {
        #expect(WheelChordClassifier.kind(input: input(), context: both) == .paving)
        #expect(WheelChordClassifier.kind(input: input(shift: true), context: both) == .placement)
    }

    @Test("neither wheel enabled → nil")
    func noneEnabled() {
        let none = WheelChordContext(
            pavingEnabled: false,
            placementEnabled: false,
            sideDistinctionEnabled: false
        )
        #expect(WheelChordClassifier.kind(input: input(), context: none) == nil)
        #expect(WheelChordClassifier.kind(input: input(shift: true), context: none) == nil)
    }

    // MARK: - Side distinction (advanced)

    @Test("side distinction: Option side decides; Shift still places")
    func sideDistinction() {
        #expect(
            WheelChordClassifier.kind(
                input: input(leftOption: true, rightOption: false),
                context: bothSides
            ) == .paving
        )
        #expect(
            WheelChordClassifier.kind(
                input: input(leftOption: false, rightOption: true),
                context: bothSides
            ) == .placement
        )
        // Mixed ⌃ left + ⌥ right → Option side wins → placement
        #expect(
            WheelChordClassifier.kind(
                input: input(leftOption: false, rightOption: true),
                context: bothSides
            ) == .placement
        )
        // Left Option + Shift → placement (Shift parallel path)
        #expect(
            WheelChordClassifier.kind(
                input: input(shift: true, leftOption: true, rightOption: false),
                context: bothSides
            ) == .placement
        )
    }

    // MARK: - Kind lock (arm once)

    @Test("locked kind ignores later Shift changes")
    func lockIgnoresShiftFlip() {
        var lock = WheelKindLock()
        #expect(lock.resolve(WheelChordClassifier.kind(input: input(), context: both)) == .paving)
        #expect(lock.kind == .paving)
        // Shift pressed after arming — still paving
        #expect(lock.resolve(WheelChordClassifier.kind(input: input(shift: true), context: both)) == .paving)
        lock.reset()
        #expect(lock.resolve(WheelChordClassifier.kind(input: input(shift: true), context: both)) == .placement)
        // Shift released after arming — still placement
        #expect(lock.resolve(WheelChordClassifier.kind(input: input(), context: both)) == .placement)
    }

    @Test("from CGEventFlags raw bits")
    func fromRawFlags() {
        let control = CGEventFlags.maskControl.rawValue
        let option = CGEventFlags.maskAlternate.rawValue
        let shift = CGEventFlags.maskShift.rawValue
        let command = CGEventFlags.maskCommand.rawValue
        let rightOpt = WheelChordClassifier.rightOptionBit

        #expect(
            WheelChordClassifier.kind(
                rawFlags: control | option,
                context: both
            ) == .paving
        )
        #expect(
            WheelChordClassifier.kind(
                rawFlags: control | option | shift,
                context: both
            ) == .placement
        )
        #expect(
            WheelChordClassifier.kind(
                rawFlags: control | option | shift | command,
                context: both
            ) == nil
        )
        #expect(
            WheelChordClassifier.kind(
                rawFlags: control | option | rightOpt,
                context: bothSides
            ) == .placement
        )
    }
}
