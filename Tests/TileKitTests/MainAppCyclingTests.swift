import Foundation
import Testing
@testable import TileKit

@Suite("Main app cycling")
struct MainAppCyclingTests {
    @Test("forward walks frontmost then each eligible app, then back to frontmost")
    func forwardCycle() {
        let names = ["Cursor", "Ghostty", "Safari"]
        #expect(MainAppCycling.next(current: nil, among: names, forward: true) == "Cursor")
        #expect(MainAppCycling.next(current: "Cursor", among: names, forward: true) == "Ghostty")
        #expect(MainAppCycling.next(current: "Ghostty", among: names, forward: true) == "Safari")
        #expect(MainAppCycling.next(current: "Safari", among: names, forward: true) == nil)
    }

    @Test("backward walks the ring the other way")
    func backwardCycle() {
        let names = ["Cursor", "Ghostty"]
        #expect(MainAppCycling.next(current: nil, among: names, forward: false) == "Ghostty")
        #expect(MainAppCycling.next(current: "Ghostty", among: names, forward: false) == "Cursor")
        #expect(MainAppCycling.next(current: "Cursor", among: names, forward: false) == nil)
    }

    @Test("unknown current snaps into the ring")
    func unknownCurrent() {
        let names = ["Cursor", "Safari"]
        #expect(MainAppCycling.next(current: "Terminal", among: names, forward: true) == "Cursor")
    }

    @Test("empty list stays on frontmost")
    func emptyList() {
        #expect(MainAppCycling.next(current: nil, among: [], forward: true) == nil)
        #expect(MainAppCycling.next(current: "Cursor", among: [], forward: true) == nil)
    }

    @Test("main and center structures use a primary pane")
    func primaryPane() {
        #expect(LayoutIntent.main(edge: .left, ratio: 0.6).usesPrimaryPane)
        #expect(LayoutIntent.center(ratio: 0.6).usesPrimaryPane)
        #expect(LayoutIntent.bsp().usesPrimaryPane)
        #expect(!LayoutIntent.equal(axis: .horizontal).usesPrimaryPane)
        #expect(!LayoutIntent.grid(columns: 2).usesPrimaryPane)
    }
}
