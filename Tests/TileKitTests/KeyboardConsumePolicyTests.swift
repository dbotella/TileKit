import Foundation
import Testing
@testable import TileKit

@Suite("Keyboard consume policy")
struct KeyboardConsumePolicyTests {
    private let optionTyping = KeyboardConsumePolicy.Flags(
        control: false, option: true, shift: true, command: false
    )
    private let wheelChord = KeyboardConsumePolicy.Flags(
        control: true, option: true, shift: false, command: false
    )
    private let bare = KeyboardConsumePolicy.Flags(
        control: false, option: false, shift: false, command: false
    )

    @Test("Option+Shift never consumed — AZERTY pipe and friends")
    func optionTypingSafe() {
        for phase in [KeyboardConsumePolicy.Phase.idle, .armed, .holding, .expert] {
            let consume = KeyboardConsumePolicy.mayConsumeKeyDown(
                flags: optionTyping,
                phase: phase,
                isWheelOwnedKey: true,
                snapsEnabled: true,
                isSnapKey: true,
                interceptionSuspended: false
            )
            #expect(!consume, "phase \(phase) must not swallow Option typing")
        }
    }

    @Test("bare key never consumed when idle")
    func bareIdle() {
        #expect(!KeyboardConsumePolicy.mayConsumeKeyDown(
            flags: bare, phase: .idle, isWheelOwnedKey: true,
            snapsEnabled: false, isSnapKey: false, interceptionSuspended: false
        ))
    }

    @Test("suspension blocks all consumption")
    func suspended() {
        #expect(!KeyboardConsumePolicy.mayConsumeKeyDown(
            flags: wheelChord, phase: .holding, isWheelOwnedKey: true,
            snapsEnabled: true, isSnapKey: true, interceptionSuspended: true
        ))
    }

    @Test("wheel-owned key may be consumed while holding with chord")
    func holdingOwns() {
        #expect(KeyboardConsumePolicy.mayConsumeKeyDown(
            flags: wheelChord, phase: .holding, isWheelOwnedKey: true,
            snapsEnabled: false, isSnapKey: false, interceptionSuspended: false
        ))
        #expect(!KeyboardConsumePolicy.mayConsumeKeyDown(
            flags: wheelChord, phase: .holding, isWheelOwnedKey: false,
            snapsEnabled: false, isSnapKey: false, interceptionSuspended: false
        ))
    }

    @Test("snap key consumed only when snaps enabled and not holding")
    func snapOptIn() {
        #expect(KeyboardConsumePolicy.mayConsumeKeyDown(
            flags: wheelChord, phase: .armed, isWheelOwnedKey: false,
            snapsEnabled: true, isSnapKey: true, interceptionSuspended: false
        ))
        #expect(!KeyboardConsumePolicy.mayConsumeKeyDown(
            flags: wheelChord, phase: .armed, isWheelOwnedKey: false,
            snapsEnabled: false, isSnapKey: true, interceptionSuspended: false
        ))
    }
}
