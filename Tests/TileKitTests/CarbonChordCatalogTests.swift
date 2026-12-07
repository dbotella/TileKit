import Foundation
import Testing
@testable import TileKit

@Suite("Carbon chord catalog (ADR 029)")
struct CarbonChordCatalogTests {
    @Test("every snap action has a stable keyCode round-trip")
    func snapKeyCodeRoundTrip() {
        for action in RectangleSnapAction.allCases {
            let code = RectangleSnap.keyCode(for: action)
            #expect(RectangleSnap.action(keycode: Int(code)) == action)
        }
    }

    @Test("carbon chord for snap is ⌃⌥ + key, no shift")
    func snapChordShape() {
        let chord = CarbonChordCatalog.chord(for: .leftHalf)
        #expect(chord.keyCode == 123)
        #expect(chord.control)
        #expect(chord.option)
        #expect(!chord.shift)
        #expect(!chord.command)
    }

    @Test("panel T chord matches HotkeyMonitor")
    func panelT() {
        #expect(CarbonChordCatalog.panelT.keyCode == 17)
        #expect(CarbonChordCatalog.panelT.control && CarbonChordCatalog.panelT.option)
    }

    @Test("BindingStatus labels")
    func bindingStatus() {
        #expect(BindingStatus.active.isActive)
        #expect(!BindingStatus.failed(-9878).isActive)
        #expect(BindingStatus.failed(-9878).isHotKeyExists)
        #expect(BindingStatus.paused.isActive == false)
    }

    @Test("TapReenableGuard pauses after 5 within 2s and reports deferUntil")
    func reenableCap() {
        var gate = TapReenableGuard(maxCount: 5, windowSeconds: 2, pauseSeconds: 2)
        let d0 = gate.decide(at: 0)
        let d1 = gate.decide(at: 0.1)
        let d2 = gate.decide(at: 0.2)
        let d3 = gate.decide(at: 0.3)
        let d4 = gate.decide(at: 0.4)
        let blocked = gate.decide(at: 0.5) // 6th → pause until 2.5
        let still = gate.decide(at: 1.0)
        let after = gate.decide(at: 2.6)
        #expect(d0 == .allow)
        #expect(d1 == .allow)
        #expect(d2 == .allow)
        #expect(d3 == .allow)
        #expect(d4 == .allow)
        #expect(blocked == .deferUntil(2.5))
        #expect(gate.pausedUntil == 2.5)
        #expect(still == .deferUntil(2.5))
        #expect(after == .allow)
    }
}
