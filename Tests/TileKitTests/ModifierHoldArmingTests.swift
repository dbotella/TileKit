import Foundation
import Testing
@testable import TileKit

@Suite("Modifier hold arming")
struct ModifierHoldArmingTests {
    @Test("clean hold past delay begins the wheel")
    func cleanHoldBegins() {
        var arm = ModifierHoldArming()
        #expect(arm.modifiersChanged(active: true) == .scheduleBegin)
        #expect(arm.delayElapsed() == .beginHold)
        #expect(arm.phase == .holding)
    }

    @Test("panel chord T cancels arming and never begins")
    func panelChordCancels() {
        var arm = ModifierHoldArming()
        #expect(arm.modifiersChanged(active: true) == .scheduleBegin)
        #expect(arm.keyPressed(kind: .panelChord) == .cancelScheduled)
        #expect(arm.delayElapsed() == .none)
        #expect(arm.phase == .suppressed)
        #expect(arm.modifiersChanged(active: false) == .none)
    }

    @Test("foreign shortcut while armed contaminates and does not consume intent")
    func foreignShortcutContaminates() {
        var arm = ModifierHoldArming()
        _ = arm.modifiersChanged(active: true)
        // ⌃⌥← for Rectangle: suppress wheel, leave event to the system.
        #expect(arm.keyPressed(kind: .foreignShortcut) == .cancelScheduled)
        #expect(arm.phase == .suppressed)
        #expect(arm.shouldConsumeKeys == false)
    }

    @Test("home-row sector while armed commits expert without HUD")
    func expertSectorKey() {
        var arm = ModifierHoldArming()
        _ = arm.modifiersChanged(active: true)
        #expect(arm.keyPressed(kind: .expertSector(.left)) == .commitExpert)
        #expect(arm.phase == .expert)
        #expect(arm.pendingSector == .left)
        #expect(arm.shouldConsumeKeys == true)
        #expect(arm.modifiersChanged(active: false) == .endExpertApply(.left))
    }

    @Test("mouse flick past threshold commits expert sector")
    func expertMouseFlick() {
        var arm = ModifierHoldArming()
        _ = arm.modifiersChanged(active: true)
        #expect(arm.pointerMoved(dx: -50, dy: 0, threshold: 40) == .commitExpert)
        #expect(arm.phase == .expert)
        #expect(arm.pendingSector == .left)
        #expect(arm.delayElapsed() == .none)
        #expect(arm.modifiersChanged(active: false) == .endExpertApply(.left))
    }

    @Test("small mouse jitter before threshold stays armed")
    func mouseJitter() {
        var arm = ModifierHoldArming()
        _ = arm.modifiersChanged(active: true)
        #expect(arm.pointerMoved(dx: 10, dy: 5, threshold: 40) == .none)
        #expect(arm.phase == .armed)
    }

    @Test("release while holding applies")
    func releaseApply() {
        var arm = ModifierHoldArming()
        _ = arm.modifiersChanged(active: true)
        _ = arm.delayElapsed()
        #expect(arm.modifiersChanged(active: false) == .endApply)
    }

    @Test("clean release before delay does nothing")
    func cleanEarlyRelease() {
        var arm = ModifierHoldArming()
        _ = arm.modifiersChanged(active: true)
        #expect(arm.modifiersChanged(active: false) == .cancelScheduled)
    }

    @Test("shouldConsumeKeys only when holding or expert")
    func consumeGate() {
        var arm = ModifierHoldArming()
        #expect(arm.shouldConsumeKeys == false)
        _ = arm.modifiersChanged(active: true)
        #expect(arm.shouldConsumeKeys == false)
        _ = arm.delayElapsed()
        #expect(arm.shouldConsumeKeys == true)
    }

    @Test("suppress after apply clears to idle on release so next hold can arm")
    func suppressAfterApply() {
        var arm = ModifierHoldArming()
        _ = arm.modifiersChanged(active: true)
        _ = arm.delayElapsed()
        arm.suppressAfterApply()
        #expect(arm.phase == .suppressed)
        #expect(arm.modifiersChanged(active: false) == .none)
        #expect(arm.phase == .idle)
        #expect(arm.modifiersChanged(active: true) == .scheduleBegin)
        #expect(arm.phase == .armed)
    }
}
