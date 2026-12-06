import Foundation
import Testing
@testable import TileKit

@Suite("Layout wheel hierarchical refine")
struct LayoutWheelRefineTests {
    @Test("deep flick on Principal enters refine and picks an edge")
    func mainRefineByDepth() {
        var session = LayoutWheelSession(
            suggestions: [.equal(axis: .horizontal)],
            ratio: 0.6
        )
        // Reach Principal petal.
        session.updatePointer(dx: -80, dy: 0)
        #expect(session.organization == .main)
        #expect(session.layer == .organization)
        // Push further left → refine, edge stays left.
        session.updatePointer(dx: -160, dy: 0)
        #expect(session.layer == .refine)
        #expect(session.mainEdge == .left)
        // Within refine, aim up → top edge (pure angle).
        session.updatePointer(dx: -40, dy: -160)
        #expect(session.layer == .refine)
        #expect(session.mainEdge == .top)
        #expect(session.selectedIntent.edge == .top)
    }

    @Test("pulling back toward hub leaves refine")
    func leaveRefine() {
        var session = LayoutWheelSession(suggestions: [], ratio: 0.6)
        session.updatePointer(dx: -160, dy: 0)
        #expect(session.layer == .refine)
        session.updatePointer(dx: -70, dy: 0)
        #expect(session.layer == .organization)
        #expect(session.organization == .main)
    }
}
