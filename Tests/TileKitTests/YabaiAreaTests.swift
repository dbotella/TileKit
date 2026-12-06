import Testing
@testable import TileKit

/// Exact port of yabai `tests/src/area.c`.
@Suite("yabai area.c ports")
struct YabaiAreaTests {
    private static let displayList: [YabaiArea] = [
        YabaiArea(x: 0, y: 0, w: 2560, h: 1440),
        YabaiArea(x: -1728, y: 0, w: 1728, h: 1117),
        YabaiArea(x: 2560, y: 0, w: 1920, h: 1080),
    ]

    @Test("display_area_is_in_direction")
    func displayAreaIsInDirection() {
        let list = Self.displayList

        let t1 = list[0].isInDirection(of: list[1], direction: .west)
        #expect(t1 == true)

        let t2 = list[0].isInDirection(of: list[1], direction: .east)
        #expect(t2 == false)

        let t3 = list[0].isInDirection(of: list[2], direction: .west)
        #expect(t3 == false)

        let t4 = list[0].isInDirection(of: list[2], direction: .east)
        #expect(t4 == true)
    }

    @Test("closest_display_in_direction")
    func closestDisplayInDirection() {
        let list = Self.displayList

        #expect(YabaiAreaNavigation.closestIndex(in: list, source: 0, direction: .west) == 1)
        #expect(YabaiAreaNavigation.closestIndex(in: list, source: 1, direction: .west) == -1)
        #expect(YabaiAreaNavigation.closestIndex(in: list, source: 2, direction: .west) == 0)

        #expect(YabaiAreaNavigation.closestIndex(in: list, source: 0, direction: .east) == 2)
        #expect(YabaiAreaNavigation.closestIndex(in: list, source: 1, direction: .east) == 0)
        #expect(YabaiAreaNavigation.closestIndex(in: list, source: 2, direction: .east) == -1)
    }

    @Test("area_make_pair vertical split respects ratio and gap")
    func makePairVertical() {
        let parent = YabaiArea(x: 0, y: 0, w: 1000, h: 800)
        let pair = YabaiArea.makePair(split: .vertical, gap: 10, ratio: 0.5, parent: parent)
        #expect(pair.left.x == 0)
        #expect(pair.left.w == 495)
        #expect(pair.right.x == 505)
        #expect(pair.right.w == 495)
        #expect(pair.left.h == 800)
        #expect(pair.right.h == 800)
    }
}
