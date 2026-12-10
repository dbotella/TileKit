import Foundation
import Testing
@testable import TileKit

@Suite("Edge snap geometry")
struct EdgeSnapGeometryTests {
    private let screen = LayoutRect(x: 0, y: 0, width: 1440, height: 900)
    private let left = LayoutRect(x: 0, y: 0, width: 1440, height: 900)
    private let right = LayoutRect(x: 1440, y: 0, width: 1440, height: 900)

    @Test("left / right edges resolve to halves")
    func edgeHalves() {
        #expect(EdgeSnapGeometry.hit(x: 8, y: 450, screens: [screen])?.zone == .leftHalf)
        #expect(EdgeSnapGeometry.hit(x: 1432, y: 450, screens: [screen])?.zone == .rightHalf)
    }

    @Test("top edge maximizes; corners are quarters")
    func topAndCorners() {
        #expect(EdgeSnapGeometry.hit(x: 720, y: 892, screens: [screen])?.zone == .maximize)
        #expect(EdgeSnapGeometry.hit(x: 8, y: 892, screens: [screen])?.zone == .topLeft)
        #expect(EdgeSnapGeometry.hit(x: 1432, y: 8, screens: [screen])?.zone == .bottomRight)
    }

    @Test("bottom edge splits into thirds")
    func bottomThirds() {
        #expect(EdgeSnapGeometry.hit(x: 200, y: 8, screens: [screen])?.zone == .firstThird)
        #expect(EdgeSnapGeometry.hit(x: 720, y: 8, screens: [screen])?.zone == .centerThird)
        #expect(EdgeSnapGeometry.hit(x: 1200, y: 8, screens: [screen])?.zone == .lastThird)
    }

    @Test("center of screen is not a snap zone")
    func notCenter() {
        #expect(EdgeSnapGeometry.hit(x: 720, y: 450, screens: [screen]) == nil)
    }

    @Test("shared display edge is ignored until allowed")
    func sharedEdgeBlocked() {
        let blocked = EdgeSnapGeometry.hit(
            x: 1440,
            y: 450,
            screens: [left, right],
            allowSharedEdges: false
        )
        #expect(blocked == nil)
        #expect(EdgeSnapGeometry.isOnSharedEdge(x: 1440, y: 450, screens: [left, right]))

        let allowed = EdgeSnapGeometry.hit(
            x: 1440,
            y: 450,
            screens: [left, right],
            allowSharedEdges: true
        )
        #expect(allowed?.zone == .rightHalf || allowed?.zone == .leftHalf)
    }

    @Test("moving keeps size; resize is not a move")
    func moveVsResize() {
        let start = LayoutRect(x: 100, y: 100, width: 400, height: 300)
        let moved = LayoutRect(x: 180, y: 140, width: 400, height: 300)
        let resized = LayoutRect(x: 100, y: 100, width: 500, height: 300)
        #expect(EdgeSnapGeometry.isMovingNotResizing(start: start, current: moved))
        #expect(!EdgeSnapGeometry.isMovingNotResizing(start: start, current: resized))
        #expect(!EdgeSnapGeometry.isMovingNotResizing(start: start, current: start))
    }

    @Test("managed desk only allows halves and maximize")
    func managedAvailability() {
        #expect(EdgeSnapZone.leftHalf.isAvailableWhenManaged)
        #expect(EdgeSnapZone.rightHalf.isAvailableWhenManaged)
        #expect(EdgeSnapZone.maximize.isAvailableWhenManaged)
        #expect(!EdgeSnapZone.topLeft.isAvailableWhenManaged)
        #expect(!EdgeSnapZone.bottomRight.isAvailableWhenManaged)
        #expect(!EdgeSnapZone.firstThird.isAvailableWhenManaged)
        #expect(!EdgeSnapZone.centerThird.isAvailableWhenManaged)
        #expect(!EdgeSnapZone.lastThird.isAvailableWhenManaged)
    }
}
