import Foundation
import Testing
@testable import TileKit

@Suite("Rectangle snap geometry")
struct RectangleSnapTests {
    private let area = LayoutRect(x: 0, y: 0, width: 1200, height: 800)

    @Test("halves split the work area")
    func halves() {
        let left = RectangleSnap.frame(for: .leftHalf, in: area)
        #expect(abs(left.width - 600) < 0.1)
        #expect(abs(left.height - 800) < 0.1)
        let right = RectangleSnap.frame(for: .rightHalf, in: area)
        #expect(abs(right.x - 600) < 0.1)
        // CG / AX: y grows down — top half starts at area.y
        let top = RectangleSnap.frame(for: .topHalf, in: area)
        #expect(abs(top.height - 400) < 0.1)
        #expect(abs(top.y - 0) < 0.1)
        let bottom = RectangleSnap.frame(for: .bottomHalf, in: area)
        #expect(abs(bottom.y - 400) < 0.1)
    }

    @Test("quarters land in corners (CG top-left)")
    func quarters() {
        let tl = RectangleSnap.frame(for: .topLeft, in: area)
        #expect(abs(tl.width - 600) < 0.1)
        #expect(abs(tl.height - 400) < 0.1)
        #expect(abs(tl.y - 0) < 0.1)
        let tr = RectangleSnap.frame(for: .topRight, in: area)
        #expect(abs(tr.x - 600) < 0.1)
        #expect(abs(tr.y - 0) < 0.1)
        let br = RectangleSnap.frame(for: .bottomRight, in: area)
        #expect(abs(br.x - 600) < 0.1)
        #expect(abs(br.y - 400) < 0.1)
    }

    @Test("repeated left cycles half → two-thirds → third")
    func leftCycle() {
        var current = RectangleSnap.frame(for: .leftHalf, in: area)
        current = RectangleSnap.cycle(current: current, action: .leftHalf, in: area)
        #expect(abs(current.width - 800) < 1) // 2/3
        current = RectangleSnap.cycle(current: current, action: .leftHalf, in: area)
        #expect(abs(current.width - 400) < 1) // 1/3
        current = RectangleSnap.cycle(current: current, action: .leftHalf, in: area)
        #expect(abs(current.width - 600) < 1) // half again
    }

    @Test("thirds span full height")
    func thirds() {
        let mid = RectangleSnap.frame(for: .centerThird, in: area)
        #expect(abs(mid.x - 400) < 0.1)
        #expect(abs(mid.width - 400) < 0.1)
        #expect(abs(mid.height - 800) < 0.1)
    }

    @Test("action from keycode matches Rectangle defaults")
    func keycodes() {
        #expect(RectangleSnap.action(keycode: 123, shift: false) == .leftHalf) // left arrow
        #expect(RectangleSnap.action(keycode: 124, shift: false) == .rightHalf)
        #expect(RectangleSnap.action(keycode: 126, shift: false) == .topHalf)
        #expect(RectangleSnap.action(keycode: 125, shift: false) == .bottomHalf)
        #expect(RectangleSnap.action(keycode: 8, shift: false) == .center) // C
        #expect(RectangleSnap.action(keycode: 6, shift: false) == .maximize) // Z
        #expect(RectangleSnap.action(keycode: 46, shift: false) == nil) // M = main pin, not snap
        #expect(RectangleSnap.action(keycode: 36, shift: false) == nil) // Return never snaps
        #expect(RectangleSnap.action(keycode: 18, shift: false) == nil) // 1 never snaps
        #expect(RectangleSnap.action(keycode: 14, shift: false) == .firstThird) // E
        #expect(RectangleSnap.action(keycode: 32, shift: false) == .topLeft) // U
    }
}
