import Foundation
import Testing
@testable import TileKit

@Suite("Snap Assist session")
struct SnapAssistSessionTests {
    private let screen = LayoutRect(x: 0, y: 0, width: 1440, height: 900)
    private let candidates = [
        SnapAssistCandidate(windowID: 10, ownerName: "Safari", title: "Home"),
        SnapAssistCandidate(windowID: 11, ownerName: "Mail", title: "Inbox"),
        SnapAssistCandidate(windowID: 12, ownerName: "Notes", title: ""),
    ]

    @Test("left half complements to right half")
    func complementZones() {
        #expect(EdgeSnapZone.leftHalf.snapAssistFillZone == .rightHalf)
        #expect(EdgeSnapZone.rightHalf.snapAssistFillZone == .leftHalf)
        #expect(EdgeSnapZone.maximize.snapAssistFillZone == nil)
        #expect(EdgeSnapZone.topLeft.snapAssistFillZone == nil)
    }

    @Test("starts selected on first candidate and previews it")
    func bootsWithPreview() {
        var session = SnapAssistSession(
            placedWindowID: 1,
            placedZone: .leftHalf,
            screen: screen,
            candidates: candidates
        )
        #expect(session.fillZone == .rightHalf)
        #expect(session.selectedIndex == 0)
        #expect(session.selected?.windowID == 10)
        let boot = session.feed(.appear)
        #expect(boot.contains(.showFillPreview(windowID: 10, zone: .rightHalf, screen: screen)))
    }

    @Test("arrows and wrap cycle selection")
    func arrowCycle() {
        var session = SnapAssistSession(
            placedWindowID: 1,
            placedZone: .rightHalf,
            screen: screen,
            candidates: candidates
        )
        _ = session.feed(.appear)
        let next = session.feed(.move(+1))
        #expect(session.selectedIndex == 1)
        #expect(next.contains(.showFillPreview(windowID: 11, zone: .leftHalf, screen: screen)))
        _ = session.feed(.move(+1))
        _ = session.feed(.move(+1))
        #expect(session.selectedIndex == 0)
        _ = session.feed(.move(-1))
        #expect(session.selectedIndex == 2)
    }

    @Test("digit 1…9 confirms matching candidate")
    func digitConfirm() {
        var session = SnapAssistSession(
            placedWindowID: 1,
            placedZone: .leftHalf,
            screen: screen,
            candidates: candidates
        )
        _ = session.feed(.appear)
        let actions = session.feed(.digit(2))
        #expect(actions.contains(.apply(windowID: 11, zone: .rightHalf, screen: screen)))
        #expect(actions.contains(.dismiss))
        #expect(session.isActive == false)
    }

    @Test("enter applies selection; escape dismisses")
    func enterAndEscape() {
        var session = SnapAssistSession(
            placedWindowID: 1,
            placedZone: .leftHalf,
            screen: screen,
            candidates: candidates
        )
        _ = session.feed(.appear)
        _ = session.feed(.move(+1))
        let applied = session.feed(.confirm)
        #expect(applied.contains(.apply(windowID: 11, zone: .rightHalf, screen: screen)))
        #expect(session.isActive == false)

        session = SnapAssistSession(
            placedWindowID: 1,
            placedZone: .leftHalf,
            screen: screen,
            candidates: candidates
        )
        _ = session.feed(.appear)
        let dismissed = session.feed(.cancel)
        #expect(dismissed == [.hideFillPreview, .dismiss])
        #expect(session.isActive == false)
    }

    @Test("highlight updates preview without applying")
    func highlightOnly() {
        var session = SnapAssistSession(
            placedWindowID: 1,
            placedZone: .leftHalf,
            screen: screen,
            candidates: candidates
        )
        _ = session.feed(.appear)
        let actions = session.feed(.highlight(index: 2))
        #expect(session.selectedIndex == 2)
        #expect(actions.contains(.showFillPreview(windowID: 12, zone: .rightHalf, screen: screen)))
        #expect(session.isActive)
    }

    @Test("empty candidates yield inactive session")
    func emptyPool() {
        var session = SnapAssistSession(
            placedWindowID: 1,
            placedZone: .leftHalf,
            screen: screen,
            candidates: []
        )
        #expect(session.isActive == false)
        #expect(session.feed(.appear).isEmpty)
    }
}
