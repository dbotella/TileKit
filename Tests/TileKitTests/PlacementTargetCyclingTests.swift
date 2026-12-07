import Testing
@testable import TileKit

@Suite("Placement target cycling")
struct PlacementTargetCyclingTests {
    @Test("Tab walks the window ring forward and wraps")
    func forwardWraps() {
        let ids: [UInt32] = [10, 20, 30]
        #expect(PlacementTargetCycling.nextID(current: 10, among: ids, forward: true) == 20)
        #expect(PlacementTargetCycling.nextID(current: 20, among: ids, forward: true) == 30)
        #expect(PlacementTargetCycling.nextID(current: 30, among: ids, forward: true) == 10)
    }

    @Test("Shift-Tab walks backward and wraps")
    func backwardWraps() {
        let ids: [UInt32] = [10, 20, 30]
        #expect(PlacementTargetCycling.nextID(current: 10, among: ids, forward: false) == 30)
        #expect(PlacementTargetCycling.nextID(current: 30, among: ids, forward: false) == 20)
    }

    @Test("unknown current starts at first forward / last backward")
    func unknownCurrent() {
        let ids: [UInt32] = [10, 20]
        #expect(PlacementTargetCycling.nextID(current: nil, among: ids, forward: true) == 10)
        #expect(PlacementTargetCycling.nextID(current: 99, among: ids, forward: true) == 10)
        #expect(PlacementTargetCycling.nextID(current: nil, among: ids, forward: false) == 20)
    }

    @Test("empty ring yields nil")
    func emptyRing() {
        #expect(PlacementTargetCycling.nextID(current: 1, among: [], forward: true) == nil)
    }
}
