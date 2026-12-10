import Foundation
import Testing
@testable import TileKit

@Suite("Drag snap FSM")
struct DragSnapFSMTests {
    private let screen = LayoutRect(x: 0, y: 0, width: 1440, height: 900)
    private let start = LayoutRect(x: 200, y: 200, width: 400, height: 300)

    private mutating func feed(
        _ fsm: inout DragSnapFSM,
        _ event: DragSnapEvent
    ) -> [DragSnapAction] {
        fsm.feed(event)
    }

    @Test("idle mouseDown requests identify")
    func mouseDownIdentifies() {
        var fsm = DragSnapFSM()
        let actions = fsm.feed(.mouseDown)
        #expect(fsm.phase == .identifying)
        #expect(actions == [.requestIdentify])
    }

    @Test("text-drag style: no move → mouseUp does nothing")
    func noMoveNoApply() {
        var fsm = DragSnapFSM()
        _ = fsm.feed(.mouseDown)
        _ = fsm.feed(.identified(windowID: 7, frame: start))
        #expect(fsm.phase == .watching(windowID: 7, startFrame: start))
        _ = fsm.feed(.dragged(
            x: 8, y: 450,
            command: false,
            screens: [screen],
            now: 1,
            currentFrame: start,
            managedDesk: false
        ))
        #expect(fsm.phase == .watching(windowID: 7, startFrame: start))
        let up = fsm.feed(.mouseUp)
        #expect(fsm.phase == .idle)
        #expect(up.isEmpty)
    }

    @Test("real move to left edge arms preview then applies on mouseUp")
    func moveToEdgeApplies() {
        var fsm = DragSnapFSM()
        _ = fsm.feed(.mouseDown)
        _ = fsm.feed(.identified(windowID: 7, frame: start))
        let moved = LayoutRect(x: 40, y: 220, width: 400, height: 300)
        let drag = fsm.feed(.dragged(
            x: 8, y: 450,
            command: false,
            screens: [screen],
            now: 1,
            currentFrame: moved,
            managedDesk: false
        ))
        #expect(drag.contains(.showPreview(.leftHalf, screen)))
        guard case let .dragging(id, zone, _) = fsm.phase else {
            Issue.record("expected dragging")
            return
        }
        #expect(id == 7)
        #expect(zone == .leftHalf)

        let up = fsm.feed(.mouseUp)
        #expect(up.contains(.apply(windowID: 7, zone: .leftHalf, screen: screen)))
        #expect(up.contains(.snapAssist(windowID: 7, zone: .leftHalf)))
        #expect(fsm.phase == .idle)
    }

    @Test("⌘ suppresses snap while held")
    func commandSuppresses() {
        var fsm = DragSnapFSM()
        _ = fsm.feed(.mouseDown)
        _ = fsm.feed(.identified(windowID: 7, frame: start))
        let moved = LayoutRect(x: 40, y: 220, width: 400, height: 300)
        _ = fsm.feed(.dragged(
            x: 8, y: 450,
            command: false,
            screens: [screen],
            now: 1,
            currentFrame: moved,
            managedDesk: false
        ))
        let suppressed = fsm.feed(.dragged(
            x: 8, y: 450,
            command: true,
            screens: [screen],
            now: 1.1,
            currentFrame: moved,
            managedDesk: false
        ))
        #expect(suppressed.contains(.hidePreview))
        let up = fsm.feed(.mouseUp)
        #expect(!up.contains { if case .apply = $0 { return true }; return false })
    }

    @Test("shared edge needs dwell before arming")
    func sharedEdgeDwell() {
        let left = LayoutRect(x: 0, y: 0, width: 1440, height: 900)
        let right = LayoutRect(x: 1440, y: 0, width: 1440, height: 900)
        var fsm = DragSnapFSM()
        _ = fsm.feed(.mouseDown)
        _ = fsm.feed(.identified(windowID: 3, frame: start))
        let moved = LayoutRect(x: 1400, y: 200, width: 400, height: 300)
        let early = fsm.feed(.dragged(
            x: 1440, y: 450,
            command: false,
            screens: [left, right],
            now: 1.0,
            currentFrame: moved,
            managedDesk: false
        ))
        #expect(!early.contains { if case .showPreview = $0 { return true }; return false })

        let later = fsm.feed(.dragged(
            x: 1440, y: 450,
            command: false,
            screens: [left, right],
            now: 1.0 + EdgeSnapGeometry.sharedEdgeDwell + 0.01,
            currentFrame: moved,
            managedDesk: false
        ))
        #expect(later.contains { if case .showPreview = $0 { return true }; return false })
    }

    @Test("identify failure returns to idle")
    func identifyFails() {
        var fsm = DragSnapFSM()
        _ = fsm.feed(.mouseDown)
        let actions = fsm.feed(.identifyFailed)
        #expect(fsm.phase == .idle)
        #expect(actions.isEmpty)
    }

    @Test("managed desk ignores corners and thirds")
    func managedDeskFiltersZones() {
        var fsm = DragSnapFSM()
        _ = fsm.feed(.mouseDown)
        _ = fsm.feed(.identified(windowID: 7, frame: start))
        let moved = LayoutRect(x: 40, y: 220, width: 400, height: 300)
        // Bottom-left corner → would be quarter on a free desk.
        let corner = fsm.feed(.dragged(
            x: 8, y: 8,
            command: false,
            screens: [screen],
            now: 1,
            currentFrame: moved,
            managedDesk: true
        ))
        #expect(!corner.contains { if case .showPreview = $0 { return true }; return false })
        guard case let .dragging(_, zone, _) = fsm.phase else {
            Issue.record("expected dragging")
            return
        }
        #expect(zone == nil)

        // Left edge still arms.
        let left = fsm.feed(.dragged(
            x: 8, y: 450,
            command: false,
            screens: [screen],
            now: 1.1,
            currentFrame: moved,
            managedDesk: true
        ))
        #expect(left.contains(.showPreview(.leftHalf, screen)))
        let up = fsm.feed(.mouseUp)
        #expect(up.contains(.apply(windowID: 7, zone: .leftHalf, screen: screen)))
        // Snap Assist is free-desk only.
        #expect(!up.contains { if case .snapAssist = $0 { return true }; return false })
    }
}
