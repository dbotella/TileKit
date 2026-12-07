import Foundation
import Testing
@testable import TileKit

@Suite("Chord FSM (ADR 028)")
struct ChordFSMTests {
    private func bothCtx(snaps: Set<RectangleSnapAction> = []) -> ChordContext {
        ChordContext(
            pavingEnabled: true,
            placementEnabled: true,
            accessibilityTrusted: true,
            enabledSnaps: snaps
        )
    }

    private func feed(
        _ fsm: inout ChordFSM,
        _ event: ChordEvent,
        context: inout ChordContext,
        now: TimeInterval = 0
    ) -> ChordFeedResult {
        fsm.feed(event, context: &context, now: now)
    }

    // MARK: - Happy paths

    @Test("clean hold past delay begins paving HUD")
    func cleanHoldBegins() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        #expect(feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx).actions == [.scheduleDelay])
        #expect(fsm.phase == .armed)
        #expect(fsm.kindCandidate == .paving)
        let r = feed(&fsm, .delayElapsed, context: &ctx)
        #expect(fsm.phase == .holding)
        #expect(fsm.lockedKind == .paving)
        #expect(r.actions.contains(.showHUD(.paving)))
        #expect(r.actions.contains { if case .requestPreview = $0 { return true }; return false })
    }

    @Test("Shift after ChordDown updates candidate before lock")
    func shiftAfterChordDown() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        #expect(fsm.kindCandidate == .paving)
        _ = feed(&fsm, .shiftChanged(down: true), context: &ctx)
        #expect(fsm.kindCandidate == .placement)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        #expect(fsm.lockedKind == .placement)
        #expect(fsm.phase == .holding)
    }

    @Test("Shift after Holding is ignored")
    func shiftIgnoredAfterLock() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        _ = feed(&fsm, .shiftChanged(down: true), context: &ctx)
        #expect(fsm.lockedKind == .paving)
    }

    @Test("mouse flick commits expert without HUD")
    func expertFlick() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        let r = feed(&fsm, .pointerMoved(dx: -50, dy: 0, threshold: 40), context: &ctx)
        #expect(fsm.phase == .expert)
        #expect(r.actions == [.cancelDelay])
        #expect(!r.actions.contains { if case .showHUD = $0 { return true }; return false })
        let up = feed(&fsm, .chordUp, context: &ctx)
        #expect(fsm.phase == .idle)
        #expect(up.actions.contains { if case .apply = $0 { return true }; return false })
    }

    @Test("expert sector key is consumed on the committing KeyDown")
    func expertSectorConsumes() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        let r = feed(&fsm, .keyDown(.expertSector(.left), keycode: 0), context: &ctx) // A
        #expect(fsm.phase == .expert)
        #expect(r.consume)
        #expect(fsm.swallowedKeycodes.contains(0))
        #expect(r.actions == [.cancelDelay])
    }

    // MARK: - Armed mouse / foreign

    @Test("mouse down while Armed suppresses without consume")
    func armedClickSuppresses() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        let r = feed(&fsm, .mouseDown, context: &ctx)
        #expect(fsm.phase == .suppressed)
        #expect(r.consume == false)
        #expect(r.actions == [.cancelDelay])
        let up = feed(&fsm, .chordUp, context: &ctx)
        #expect(fsm.phase == .idle)
        #expect(!up.actions.contains { if case .apply = $0 { return true }; return false })
    }

    @Test("foreign shortcut while Armed suppresses")
    func foreignSuppresses() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        let r = feed(&fsm, .keyDown(.foreign, keycode: 123), context: &ctx)
        #expect(fsm.phase == .suppressed)
        #expect(r.consume == false)
    }

    // MARK: - Quasimode consume

    @Test("Holding consumes unknown keys (quasimode)")
    func holdingConsumesUnknown() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        let r = feed(&fsm, .keyDown(.quasimodeIgnore, keycode: 12), context: &ctx) // Q
        #expect(r.consume)
        #expect(fsm.swallowedKeycodes.contains(12))
        #expect(fsm.phase == .holding)
    }

    @Test("MainPin while Holding is consumed and ignored")
    func mainPinInHoldingIgnored() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        // Classifier would return quasimodeIgnore for M while holding; simulate that.
        let r = feed(&fsm, .keyDown(.quasimodeIgnore, keycode: 46), context: &ctx)
        #expect(r.consume)
        #expect(!r.actions.contains(.pinMain))
    }

    // MARK: - Panel T / M / O

    @Test("Panel T consumes and opens panel")
    func panelT() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        let r = feed(&fsm, .keyDown(.panelT, keycode: 17), context: &ctx)
        #expect(r.consume)
        #expect(r.actions.contains(.openPanel))
        #expect(fsm.phase == .suppressed)
    }

    @Test("MainPin outside quasimode pins")
    func mainPinArmed() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        let r = feed(&fsm, .keyDown(.mainPin, keycode: 46), context: &ctx)
        #expect(r.consume)
        #expect(r.actions == [.pinMain])
        #expect(fsm.phase == .armed)
    }

    @Test("StopTiling suppresses and emits stop")
    func stopTiling() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        let r = feed(&fsm, .keyDown(.stopTiling, keycode: 31), context: &ctx)
        #expect(r.consume)
        #expect(r.actions.contains(.stopTiling))
        #expect(fsm.phase == .suppressed)
    }

    @Test("GuardChordReleased while Holding applies then returns Idle (unstick)")
    func guardUnsticksHolding() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        #expect(fsm.phase == .holding)
        let r = feed(&fsm, .guardChordReleased, context: &ctx)
        #expect(fsm.phase == .idle)
        #expect(r.actions.contains { if case .apply = $0 { return true }; return false })
    }

    // MARK: - PendingApply / guard

    @Test("Return while Holding paving → PendingApply; ChordUp applies once")
    func pendingApplyOnConfirm() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        let conf = feed(&fsm, .keyDown(.wheelOwned(.confirm), keycode: 36), context: &ctx)
        #expect(fsm.phase == .pendingApply)
        #expect(conf.actions == [.hideHUD, .hidePreview])
        let up = feed(&fsm, .chordUp, context: &ctx)
        #expect(fsm.phase == .idle)
        #expect(up.actions.filter { if case .apply = $0 { return true }; return false }.count == 1)
    }

    @Test("Esc in PendingApply cancels without apply")
    func escCancelsPending() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        _ = feed(&fsm, .keyDown(.wheelOwned(.confirm), keycode: 36), context: &ctx)
        _ = feed(&fsm, .keyDown(.wheelOwned(.escape), keycode: 53), context: &ctx)
        #expect(fsm.phase == .suppressed)
        let up = feed(&fsm, .chordUp, context: &ctx)
        #expect(!up.actions.contains { if case .apply = $0 { return true }; return false })
    }

    @Test("GuardChordReleased from PendingApply applies")
    func guardReleaseApplies() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        _ = feed(&fsm, .keyDown(.wheelOwned(.confirm), keycode: 36), context: &ctx)
        let r = feed(&fsm, .guardChordReleased, context: &ctx)
        #expect(fsm.phase == .idle)
        #expect(r.actions.contains { if case .apply = $0 { return true }; return false })
    }

    @Test("TapDisabled from PendingApply does not apply")
    func tapDisabledDropsPending() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        _ = feed(&fsm, .keyDown(.wheelOwned(.confirm), keycode: 36), context: &ctx)
        let r = feed(&fsm, .tapDisabled, context: &ctx)
        #expect(fsm.phase == .idle)
        #expect(!r.actions.contains { if case .apply = $0 { return true }; return false })
        #expect(r.actions.contains(.reenableTap))
    }

    @Test("Sleep from PendingApply does not apply")
    func sleepDropsPending() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        _ = feed(&fsm, .clickConfirm, context: &ctx) // paving → suppressed actually
        // Force pending via confirm path again with placement
        fsm = ChordFSM()
        _ = feed(&fsm, .chordDown(shift: true, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        #expect(fsm.lockedKind == .placement)
        _ = feed(&fsm, .clickConfirm, context: &ctx)
        #expect(fsm.phase == .pendingApply)
        let r = feed(&fsm, .sleep, context: &ctx)
        #expect(fsm.phase == .idle)
        #expect(!r.actions.contains { if case .apply = $0 { return true }; return false })
        #expect(r.actions.contains(.disableTap))
    }

    // MARK: - Swallowed symmetry

    @Test("swallowed keys survive Idle until KeyUp")
    func swallowedSurvivesIdle() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .keyDown(.expertSector(.left), keycode: 0), context: &ctx)
        _ = feed(&fsm, .chordUp, context: &ctx)
        #expect(fsm.phase == .idle)
        #expect(fsm.swallowedKeycodes.contains(0))
        let up = feed(&fsm, .keyUp(keycode: 0), context: &ctx)
        #expect(up.consume)
        #expect(fsm.swallowedKeycodes.isEmpty)
    }

    @Test("GuardKeysReleased purges keys that are up")
    func guardKeysPurge() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .keyDown(.expertSector(.left), keycode: 0), context: &ctx)
        _ = feed(&fsm, .chordUp, context: &ctx)
        _ = feed(&fsm, .guardKeysReleased(stillDown: []), context: &ctx)
        #expect(fsm.swallowedKeycodes.isEmpty)
    }

    // MARK: - One-shot snaps

    @Test("one-shot snap PendingApply cycles size then applies on ChordUp")
    func oneShotCycle() {
        var fsm = ChordFSM()
        var ctx = bothCtx(snaps: [.leftHalf])
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        let r1 = feed(&fsm, .keyDown(.oneShotSnap(.leftHalf), keycode: 123), context: &ctx, now: 1)
        #expect(fsm.phase == .pendingApply)
        #expect(r1.consume)
        #expect(r1.actions.contains(.showZonePreview(.leftHalf, sizeIndex: 0)))
        let r2 = feed(&fsm, .keyDown(.oneShotSnap(.leftHalf), keycode: 123), context: &ctx, now: 1.1)
        #expect(r2.actions.contains(.showZonePreview(.leftHalf, sizeIndex: 1)))
        let up = feed(&fsm, .chordUp, context: &ctx, now: 1.2)
        #expect(up.actions.contains {
            if case let .apply(.oneShot(action, sizeIndex, _, _)) = $0 {
                return action == .leftHalf && sizeIndex == 1
            }
            return false
        })
        #expect(ctx.lastOneShot == .leftHalf)
        #expect(ctx.lastOneShotSizeIndex == 1)
    }

    @Test("one-shot continues size across chords within window")
    func oneShotCrossChord() {
        var fsm = ChordFSM()
        var ctx = bothCtx(snaps: [.leftHalf])
        ctx.lastOneShot = .leftHalf
        ctx.lastOneShotSizeIndex = 0
        ctx.lastOneShotAt = 10
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        let r = feed(&fsm, .keyDown(.oneShotSnap(.leftHalf), keycode: 123), context: &ctx, now: 10.5)
        #expect(r.actions.contains(.showZonePreview(.leftHalf, sizeIndex: 1)))
    }

    // MARK: - Classifier

    @Test("classifier first-consumer order")
    func classifierOrder() {
        let snapOn: (RectangleSnapAction) -> Bool = { _ in true }
        #expect(
            ChordKeyClassifier.classify(
                keycode: 17, shift: false, phase: .armed, lockedKind: nil, snapEnabled: { _ in false }
            ) == .panelT
        )
        #expect(
            ChordKeyClassifier.classify(
                keycode: 46, shift: false, phase: .armed, lockedKind: nil, snapEnabled: snapOn
            ) == .mainPin
        )
        #expect(
            ChordKeyClassifier.classify(
                keycode: 123, shift: false, phase: .holding, lockedKind: .paving, snapEnabled: snapOn
            ) == .wheelOwned(.selectPaving(.left))
        )
        #expect(
            ChordKeyClassifier.classify(
                keycode: 12, shift: false, phase: .holding, lockedKind: .paving, snapEnabled: snapOn
            ) == .quasimodeIgnore
        )
        #expect(
            ChordKeyClassifier.classify(
                keycode: 0, shift: false, phase: .armed, lockedKind: nil, snapEnabled: { _ in false }
            ) == .expertSector(.left)
        )
    }

    // MARK: - Invariant sequences (level 2 samples)

    @Test("at most one Apply per chord cycle")
    func atMostOneApply() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        var applies = 0
        func count(_ r: ChordFeedResult) {
            applies += r.actions.filter { if case .apply = $0 { return true }; return false }.count
        }
        count(feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx))
        count(feed(&fsm, .delayElapsed, context: &ctx))
        count(feed(&fsm, .keyDown(.wheelOwned(.confirm), keycode: 36), context: &ctx))
        count(feed(&fsm, .chordUp, context: &ctx))
        #expect(applies == 1)
        #expect(fsm.phase == .idle)
    }

    @Test("random-ish sequence ends Idle after ChordUp and never applies while PendingApply without release")
    func sequenceInvariants() {
        var fsm = ChordFSM()
        var ctx = bothCtx(snaps: [.leftHalf])
        let events: [ChordEvent] = [
            .chordDown(shift: false, leftOption: nil, rightOption: nil),
            .shiftChanged(down: true),
            .pointerMoved(dx: 5, dy: 5, threshold: 40),
            .mouseDown,
            .chordUp,
            .chordDown(shift: false, leftOption: nil, rightOption: nil),
            .keyDown(.expertSector(.right), keycode: 2),
            .keyUp(keycode: 2),
            .chordUp,
            .chordDown(shift: false, leftOption: nil, rightOption: nil),
            .delayElapsed,
            .keyDown(.quasimodeIgnore, keycode: 12),
            .keyUp(keycode: 12),
            .chordUp,
        ]
        for e in events {
            let before = fsm.phase
            let r = feed(&fsm, e, context: &ctx)
            if before == .pendingApply {
                let appliedEarly = r.actions.contains { if case .apply = $0 { return true }; return false }
                if case .chordUp = e { } else if case .guardChordReleased = e { } else {
                    #expect(!appliedEarly)
                }
            }
        }
        #expect(fsm.phase == .idle)
    }

    @Test("no wheel arm when accessibility not trusted")
    func noArmWithoutTrust() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        ctx.accessibilityTrusted = false
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        #expect(fsm.phase == .suppressed)
        let r = feed(&fsm, .delayElapsed, context: &ctx)
        #expect(r.actions.isEmpty)
        #expect(fsm.phase == .suppressed)
    }

    @Test("Holding paving R emits refine")
    func pavingRefine() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        let r = feed(&fsm, .keyDown(.wheelOwned(.cycle), keycode: 15), context: &ctx)
        #expect(r.consume)
        #expect(r.actions == [.refine])
    }

    @Test("Holding Tab / peek / X emit dedicated actions")
    func pavingQuasimodeExtras() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        #expect(feed(&fsm, .keyDown(.wheelOwned(.tabForward), keycode: 48), context: &ctx).actions == [.cycleMain(forward: true)])
        #expect(feed(&fsm, .keyDown(.wheelOwned(.peek), keycode: 35), context: &ctx).actions == [.peekChanged(true)])
        #expect(feed(&fsm, .keyDown(.wheelOwned(.sketchCut), keycode: 7), context: &ctx).actions == [.sketchCut])
    }

    @Test("Holding placement: Tab advances app even when Shift is held for the chord")
    func placementTabIgnoresChordShift() {
        #expect(
            ChordKeyClassifier.classify(
                keycode: 48,
                shift: true,
                phase: .holding,
                lockedKind: .placement,
                snapEnabled: { _ in false },
                carbonExacts: BindingSnapshot()
            ) == .wheelOwned(.tabForward)
        )
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: true, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        #expect(fsm.lockedKind == .placement)
        let r = feed(&fsm, .keyDown(.wheelOwned(.tabForward), keycode: 48), context: &ctx)
        #expect(r.actions == [.cycleMain(forward: true)])
        #expect(r.consume)
    }

    @Test("profileChanged suppresses Armed when both wheels disabled")
    func profileDisablesWheels() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        #expect(fsm.phase == .armed)
        ctx.pavingEnabled = false
        ctx.placementEnabled = false
        let r = feed(&fsm, .profileChanged, context: &ctx)
        #expect(fsm.phase == .suppressed)
        #expect(r.actions == [.cancelDelay])
    }

    // MARK: - Carbon exacts (ADR 029 measure)

    @Test("Holding then Carbon exact → Suppressed, consume=false, no action")
    func carbonExactWhileHoldingSuppressesWithoutConsume() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        #expect(fsm.phase == .holding)
        let r = feed(&fsm, .keyDown(.carbonExact, keycode: 17), context: &ctx) // ⌃⌥T
        #expect(r.consume == false)
        #expect(r.actions == [.hideHUD, .hidePreview])
        #expect(fsm.phase == .suppressed)
        #expect(!fsm.swallowedKeycodes.contains(17))
    }

    @Test("ChordUp after Carbon suppress → Idle, no apply")
    func carbonExactThenReleaseNoApply() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        _ = feed(&fsm, .keyDown(.carbonExact, keycode: 17), context: &ctx)
        let up = feed(&fsm, .chordUp, context: &ctx)
        #expect(fsm.phase == .idle)
        #expect(up.actions.isEmpty)
        #expect(!up.actions.contains { if case .apply = $0 { return true }; return false })
    }

    @Test("Carbon exact keyUp is not consumed (only swallowed keys)")
    func carbonExactKeyUpPasses() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .keyDown(.carbonExact, keycode: 17), context: &ctx)
        let up = feed(&fsm, .keyUp(keycode: 17), context: &ctx)
        #expect(up.consume == false)
        #expect(fsm.swallowedKeycodes.isEmpty)
    }

    @Test("classifier: HUD visible → wheelOwned beats Carbon arrows; Armed → Carbon wins")
    func classifierWheelOwnsArrowsWhenHolding() {
        let carbon = BindingSnapshot(chords: [
            CarbonChord(keyCode: 123, control: true, option: true, shift: false, command: false),
            CarbonChord(keyCode: 17, control: true, option: true, shift: false, command: false),
        ])
        #expect(
            ChordKeyClassifier.classify(
                keycode: 123,
                shift: false,
                phase: .holding,
                lockedKind: .paving,
                snapEnabled: { _ in true },
                carbonExacts: carbon
            ) == .wheelOwned(.selectPaving(.left))
        )
        #expect(
            ChordKeyClassifier.classify(
                keycode: 123,
                shift: false,
                phase: .armed,
                lockedKind: nil,
                snapEnabled: { _ in true },
                carbonExacts: carbon
            ) == .carbonExact
        )
        // T is not wheel-owned → Carbon still wins even while Holding.
        #expect(
            ChordKeyClassifier.classify(
                keycode: 17,
                shift: false,
                phase: .holding,
                lockedKind: .paving,
                snapEnabled: { _ in false },
                carbonExacts: carbon
            ) == .carbonExact
        )
    }

    @Test("Holding pointerMoved with same petal emits nothing")
    func holdingPointerSameSelectionIsNoop() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        #expect(fsm.phase == .holding)
        #expect(fsm.selection == .paving(.center))
        // Identical center vector twice → no HUD thrash.
        let first = feed(&fsm, .pointerMoved(dx: 0, dy: 0, threshold: 40), context: &ctx)
        #expect(first.actions.isEmpty)
        let again = feed(&fsm, .pointerMoved(dx: 0, dy: 0, threshold: 40), context: &ctx)
        #expect(again.actions.isEmpty)
        #expect(fsm.selection == .paving(.center))
    }

    @Test("Holding keyboard left then same-point polls keep left")
    func holdingKeyboardBeatsStationaryPointer() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        let left = feed(&fsm, .keyDown(.wheelOwned(.selectPaving(.left)), keycode: 123), context: &ctx)
        #expect(left.consume)
        #expect(fsm.selection == .paving(.left))
        #expect(fsm.pointerResumeDistance == 12)
        // Three stationary polls (dx/dy under resume gate) → no HUD thrash, stay left.
        for _ in 0 ..< 3 {
            let r = feed(&fsm, .pointerMoved(dx: 0, dy: 0, threshold: 40), context: &ctx)
            #expect(r.actions.isEmpty)
        }
        #expect(fsm.selection == .paving(.left))
    }

    @Test("Holding keyboard left then 20pt pointer move yields to pointer")
    func holdingPointerResumesAfterKeyboard() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: false, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        _ = feed(&fsm, .keyDown(.wheelOwned(.selectPaving(.left)), keycode: 123), context: &ctx)
        let r = feed(&fsm, .pointerMoved(dx: 80, dy: 0, threshold: 40), context: &ctx)
        #expect(fsm.pointerResumeDistance == 0)
        #expect(fsm.selection == .paving(.right))
        #expect(r.actions.contains { if case .updateHUD(.paving(.right)) = $0 { return true }; return false })
    }

    @Test("placementSlot maps arrows, WASD, space, and U/I/J/K corners")
    func placementSlotKeyboardMap() {
        #expect(ChordKeyClassifier.placementSlot(keycode: 123) == .left)
        #expect(ChordKeyClassifier.placementSlot(keycode: 124) == .right)
        #expect(ChordKeyClassifier.placementSlot(keycode: 126) == .top)
        #expect(ChordKeyClassifier.placementSlot(keycode: 125) == .bottom)
        #expect(ChordKeyClassifier.placementSlot(keycode: 0) == .left) // A
        #expect(ChordKeyClassifier.placementSlot(keycode: 2) == .right) // D
        #expect(ChordKeyClassifier.placementSlot(keycode: 13) == .top) // W
        #expect(ChordKeyClassifier.placementSlot(keycode: 1) == .bottom) // S
        #expect(ChordKeyClassifier.placementSlot(keycode: 49) == .center) // Space
        #expect(ChordKeyClassifier.placementSlot(keycode: 32) == .topLeft) // U
        #expect(ChordKeyClassifier.placementSlot(keycode: 34) == .topRight) // I
        #expect(ChordKeyClassifier.placementSlot(keycode: 38) == .bottomLeft) // J
        #expect(ChordKeyClassifier.placementSlot(keycode: 40) == .bottomRight) // K
        #expect(ChordKeyClassifier.placementSlot(keycode: 15) == nil) // R = cycle, not a slot
    }

    @Test("Holding placement owns WASD and corner keys over Carbon")
    func classifierPlacementOwnsKeyboardWhenHolding() {
        let carbon = BindingSnapshot(chords: [
            CarbonChord(keyCode: 13, control: true, option: true, shift: false, command: false), // W
            CarbonChord(keyCode: 32, control: true, option: true, shift: false, command: false), // U
        ])
        #expect(
            ChordKeyClassifier.classify(
                keycode: 13,
                shift: false,
                phase: .holding,
                lockedKind: .placement,
                snapEnabled: { _ in true },
                carbonExacts: carbon
            ) == .wheelOwned(.selectPlacement(.top))
        )
        #expect(
            ChordKeyClassifier.classify(
                keycode: 32,
                shift: false,
                phase: .holding,
                lockedKind: .placement,
                snapEnabled: { _ in true },
                carbonExacts: carbon
            ) == .wheelOwned(.selectPlacement(.topLeft))
        )
    }

    @Test("Holding placement keyboard picks corner and R cycles size")
    func holdingPlacementKeyboardAndCycle() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: true, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)
        #expect(fsm.lockedKind == .placement)
        let corner = feed(
            &fsm,
            .keyDown(.wheelOwned(.selectPlacement(.topLeft)), keycode: 32),
            context: &ctx
        )
        #expect(corner.consume)
        #expect(fsm.selection == .placement(PlacementCompassTarget(slot: .topLeft, sizeIndex: 0)))
        #expect(corner.actions.contains {
            if case .updateHUD(.placement(let t)) = $0 { return t.slot == .topLeft }
            return false
        })

        _ = feed(
            &fsm,
            .keyDown(.wheelOwned(.selectPlacement(.left)), keycode: 123),
            context: &ctx
        )
        #expect(fsm.selection == .placement(PlacementCompassTarget(slot: .left, sizeIndex: 0)))
        let cycle = feed(&fsm, .keyDown(.wheelOwned(.cycle), keycode: 15), context: &ctx)
        #expect(fsm.selection == .placement(PlacementCompassTarget(slot: .left, sizeIndex: 1)))
        #expect(cycle.actions.contains {
            if case .updateHUD(.placement(let t)) = $0 {
                return t.slot == .left && t.sizeIndex == 1
            }
            return false
        })
    }

    @Test("Holding placement: repeat arrow cycles size; perpendicular makes quarter")
    func holdingPlacementArrowCompose() {
        var fsm = ChordFSM()
        var ctx = bothCtx()
        _ = feed(&fsm, .chordDown(shift: true, leftOption: nil, rightOption: nil), context: &ctx)
        _ = feed(&fsm, .delayElapsed, context: &ctx)

        _ = feed(&fsm, .keyDown(.wheelOwned(.selectPlacement(.left)), keycode: 123), context: &ctx)
        #expect(fsm.selection == .placement(PlacementCompassTarget(slot: .left, sizeIndex: 0)))

        let again = feed(
            &fsm,
            .keyDown(.wheelOwned(.selectPlacement(.left)), keycode: 123),
            context: &ctx
        )
        #expect(fsm.selection == .placement(PlacementCompassTarget(slot: .left, sizeIndex: 1)))
        #expect(again.actions.contains {
            if case .updateHUD(.placement(let t)) = $0 { return t.sizeIndex == 1 }
            return false
        })

        let third = feed(
            &fsm,
            .keyDown(.wheelOwned(.selectPlacement(.left)), keycode: 123),
            context: &ctx
        )
        #expect(fsm.selection == .placement(PlacementCompassTarget(slot: .left, sizeIndex: 2)))
        #expect(third.consume)

        let quarter = feed(
            &fsm,
            .keyDown(.wheelOwned(.selectPlacement(.top)), keycode: 126),
            context: &ctx
        )
        #expect(fsm.selection == .placement(PlacementCompassTarget(slot: .topLeft, sizeIndex: 0)))
        #expect(quarter.actions.contains {
            if case .updateHUD(.placement(let t)) = $0 { return t.slot == .topLeft }
            return false
        })
    }
}
