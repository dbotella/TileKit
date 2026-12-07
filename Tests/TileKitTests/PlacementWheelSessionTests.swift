import Testing
@testable import TileKit

@Suite("Placement wheel compass")
struct PlacementWheelSessionTests {
    @Test("dead zone selects center maximize")
    func deadZoneIsMaximize() {
        var session = PlacementWheelSession()
        session.updatePointer(dx: 5, dy: 5)
        #expect(session.selected == .center)
        #expect(session.target.snapAction == .maximize)
        #expect(session.showsSizePills == false)
    }

    @Test("cardinals are halves at size ½")
    func cardinals() {
        var session = PlacementWheelSession()
        session.updatePointer(dx: 80, dy: 0)
        #expect(session.selected == .right)
        #expect(session.sizeIndex == 0)
        #expect(session.target.ratio == 0.5)
        #expect(session.showsSizePills)

        session.updatePointer(dx: -80, dy: 0)
        #expect(session.selected == .left)
        #expect(session.target.snapAction == .leftHalf)
    }

    @Test("diagonals are quarters without size pills")
    func diagonals() {
        var session = PlacementWheelSession()
        session.updatePointer(dx: 70, dy: -70)
        #expect(session.selected == .topRight)
        #expect(session.showsSizePills == false)
        #expect(session.target.snapAction == .topRight)
        session.cycleSize()
        #expect(session.sizeIndex == 0)
    }

    @Test("R cycles maximize → center on the hub")
    func cycleHub() {
        var session = PlacementWheelSession()
        #expect(session.target.snapAction == .maximize)
        session.cycleSize()
        #expect(session.target.snapAction == .center)
        session.cycleSize()
        #expect(session.target.snapAction == .maximize)
    }

    @Test("R cycles ½ → ⅔ → ⅓ on a cardinal")
    func cycleLeftSizes() {
        var session = PlacementWheelSession()
        session.updatePointer(dx: -90, dy: 0)
        #expect(session.sizeIndex == 0)
        #expect(session.target.ratio == 0.5)
        session.cycleSize()
        #expect(session.sizeIndex == 1)
        #expect(abs((session.target.ratio ?? 0) - 2.0 / 3.0) < 0.001)
        session.cycleSize()
        #expect(session.sizeIndex == 2)
        #expect(abs((session.target.ratio ?? 0) - 1.0 / 3.0) < 0.001)
        session.cycleSize()
        #expect(session.sizeIndex == 0)
    }

    @Test("changing direction resets size")
    func directionResetsSize() {
        var session = PlacementWheelSession()
        session.updatePointer(dx: -90, dy: 0)
        session.cycleSize()
        #expect(session.sizeIndex == 1)
        session.updatePointer(dx: 90, dy: 0)
        #expect(session.selected == .right)
        #expect(session.sizeIndex == 0)
    }

    @Test("left ⅔ frame sits on the left of the work area")
    func leftTwoThirdsGeometry() {
        let area = LayoutRect(x: 0, y: 0, width: 300, height: 100)
        var session = PlacementWheelSession()
        session.select(.left)
        session.cycleSize() // ⅔
        let frame = session.target.frame(in: area)
        #expect(abs(frame.x - 0) < 0.5)
        #expect(abs(frame.width - 200) < 0.5)
        #expect(abs(frame.height - 100) < 0.5)
    }

    @Test("size pill labels")
    func sizeLabels() {
        #expect(PlacementSizeStep.half.label == "½")
        #expect(PlacementSizeStep.twoThirds.label == "⅔")
        #expect(PlacementSizeStep.oneThird.label == "⅓")
    }
}
