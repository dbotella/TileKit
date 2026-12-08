import Testing
@testable import TileKit

@Suite("Placement managed plan")
struct PlacementManagedPlanTests {
    @Test("corners are unavailable on a tiled desk")
    func cornersUnavailable() {
        for slot in [
            PlacementWheelSlot.topLeft,
            .topRight,
            .bottomLeft,
            .bottomRight,
        ] {
            let target = PlacementCompassTarget(slot: slot)
            #expect(PlacementManagedPlan.resolve(target) == nil)
            #expect(PlacementManagedPlan.isAvailable(target) == false)
        }
    }

    @Test("cardinals map to main-* with size ratio")
    func cardinals() {
        let leftHalf = PlacementCompassTarget(slot: .left, sizeIndex: 0)
        #expect(PlacementManagedPlan.resolve(leftHalf) == .layout(kind: .halfLeft, ratio: 0.5))

        let rightTwoThirds = PlacementCompassTarget(slot: .right, sizeIndex: 1)
        #expect(PlacementManagedPlan.resolve(rightTwoThirds) == .layout(kind: .twoThirdsRight, ratio: 2.0 / 3.0))

        let topThird = PlacementCompassTarget(slot: .top, sizeIndex: 2)
        #expect(PlacementManagedPlan.resolve(topThird) == .layout(kind: .mainTop, ratio: 1.0 / 3.0))

        let bottom = PlacementCompassTarget(slot: .bottom, sizeIndex: 0)
        #expect(PlacementManagedPlan.resolve(bottom) == .layout(kind: .mainBottom, ratio: 0.5))
    }

    @Test("hub maximize → monocle; hub center → center-main")
    func hub() {
        let maximize = PlacementCompassTarget(slot: .center, sizeIndex: 0)
        #expect(PlacementManagedPlan.resolve(maximize) == .layout(kind: .monocle, ratio: nil))

        let center = PlacementCompassTarget(slot: .center, sizeIndex: 1)
        #expect(PlacementManagedPlan.resolve(center) == .layout(kind: .centerMain, ratio: 0.6))
    }
}

@Suite("Placement compass preview scene")
struct PlacementCompassPreviewTests {
    private let work = LayoutRect(x: 0, y: 0, width: 1200, height: 800)
    private let current = LayoutRect(x: 100, y: 100, width: 400, height: 300)

    @Test("free desk preview is only the proposed zone")
    func freeDesk() {
        let proposed = LayoutRect(x: 600, y: 0, width: 600, height: 800)
        let scene = PlacementCompassPreview.scene(
            current: current,
            proposed: proposed,
            workArea: work,
            ownerName: "Ghostty",
            label: "Moitié droite · ½",
            siblingCount: 3,
            managed: false,
            unavailable: false
        )
        #expect(scene.remainderCount == 0)
        #expect(scene.remainderFrame == nil)
        #expect(scene.proposed == proposed)
        #expect(scene.unavailable == false)
    }

    @Test("managed cardinal shows one grey remainder block")
    func managedRemainder() {
        let proposed = LayoutRect(x: 0, y: 0, width: 600, height: 800)
        let scene = PlacementCompassPreview.scene(
            current: current,
            proposed: proposed,
            workArea: work,
            ownerName: "Cursor",
            label: "Moitié gauche · ½",
            siblingCount: 3,
            managed: true,
            unavailable: false
        )
        #expect(scene.remainderCount == 3)
        guard let rem = scene.remainderFrame else {
            Issue.record("expected remainder frame")
            return
        }
        #expect(abs(rem.x - 600) < 0.5)
        #expect(abs(rem.width - 600) < 0.5)
        #expect(abs(rem.height - 800) < 0.5)
    }

    @Test("managed unavailable has no proposed zone")
    func managedCorner() {
        let scene = PlacementCompassPreview.scene(
            current: current,
            proposed: LayoutRect(x: 600, y: 0, width: 600, height: 400),
            workArea: work,
            ownerName: "Safari",
            label: "Quart HD",
            siblingCount: 2,
            managed: true,
            unavailable: true
        )
        #expect(scene.unavailable)
        #expect(scene.remainderCount == 0)
        #expect(scene.proposed == nil)
    }

    @Test("liveScene free desk draws snap frame")
    func liveFreeDesk() {
        let target = PlacementCompassTarget(slot: .right, sizeIndex: 0)
        let scene = PlacementCompassPreview.liveScene(
            target: target,
            current: current,
            workArea: work,
            ownerName: "Ghostty",
            siblingCount: 2,
            managed: false,
            gap: 0
        )
        #expect(scene.unavailable == false)
        #expect(scene.remainderFrame == nil)
        #expect(scene.proposed == target.frame(in: work))
        #expect(scene.label == target.shortLabel)
    }

    @Test("liveScene managed left draws main + stack remainder")
    func liveManagedLeft() {
        let target = PlacementCompassTarget(slot: .left, sizeIndex: 0)
        let scene = PlacementCompassPreview.liveScene(
            target: target,
            current: current,
            workArea: work,
            ownerName: "Cursor",
            siblingCount: 3,
            managed: true,
            gap: 0
        )
        #expect(scene.unavailable == false)
        #expect(scene.remainderCount == 3)
        guard let proposed = scene.proposed, let rem = scene.remainderFrame else {
            Issue.record("expected main + remainder")
            return
        }
        #expect(proposed.width + rem.width <= work.width + 1)
        #expect(abs(proposed.height - work.height) < 1)
    }

    @Test("liveScene managed corner is unavailable")
    func liveManagedCorner() {
        let target = PlacementCompassTarget(slot: .topRight)
        let scene = PlacementCompassPreview.liveScene(
            target: target,
            current: current,
            workArea: work,
            ownerName: "Safari",
            siblingCount: 1,
            managed: true,
            gap: 0
        )
        #expect(scene.unavailable)
        #expect(scene.proposed == nil)
    }
}
