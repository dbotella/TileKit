import Testing
@testable import TileKit

@Suite("BSP session (yabai-inspired topology)")
struct BSPSessionTests {
    private let area = LayoutRect(x: 0, y: 0, width: 1200, height: 800)

    @Test("empty session has no frames")
    func empty() {
        let session = BSPSession(workArea: area, gap: 0, splitRatio: 0.5, autoBalance: true)
        #expect(session.frames().isEmpty)
        #expect(session.windowCount == 0)
    }

    @Test("single window fills work area")
    func singleWindow() {
        let session = BSPSession(workArea: area, gap: 0, splitRatio: 0.5, autoBalance: true)
        session.insert(1)
        #expect(session.frames()[1] == area)
    }

    @Test("insert splits the target leaf")
    func insertSplits() {
        let session = BSPSession(workArea: area, gap: 0, splitRatio: 0.5, autoBalance: false)
        session.insert(1)
        session.insert(2)
        let frames = session.frames()
        #expect(frames.count == 2)
        // Auto split: area is wider than tall → vertical split (left/right).
        #expect(frames[1]?.width == 600 || frames[2]?.width == 600)
        #expect((frames[1]?.height ?? 0) == 800)
        #expect((frames[2]?.height ?? 0) == 800)
        #expect(session.windowCount == 2)
    }

    @Test("insert three windows keeps persistent topology")
    func threeWindows() {
        let session = BSPSession(workArea: area, gap: 0, splitRatio: 0.5, autoBalance: true)
        session.insert(1)
        session.insert(2)
        session.insert(3)
        let frames = session.frames()
        #expect(frames.count == 3)
        #expect(Set(frames.keys) == [1, 2, 3])
        // Areas should cover roughly the full work area (gap-free).
        let areaSum = frames.values.reduce(0.0) { $0 + $1.width * $1.height }
        #expect(abs(areaSum - area.width * area.height) < 2.0)
    }

    @Test("remove collapses sibling into parent")
    func removeCollapses() {
        let session = BSPSession(workArea: area, gap: 0, splitRatio: 0.5, autoBalance: true)
        session.insert(1)
        session.insert(2)
        session.insert(3)
        #expect(session.remove(2))
        let frames = session.frames()
        #expect(frames.count == 2)
        #expect(frames[2] == nil)
        #expect(Set(frames.keys) == [1, 3])
    }

    @Test("remove last window clears session")
    func removeLast() {
        let session = BSPSession(workArea: area, gap: 0, splitRatio: 0.5, autoBalance: true)
        session.insert(1)
        #expect(session.remove(1))
        #expect(session.windowCount == 0)
        #expect(session.frames().isEmpty)
    }

    @Test("gap reduces leaf sizes")
    func gaps() {
        let session = BSPSession(workArea: area, gap: 20, splitRatio: 0.5, autoBalance: false)
        session.insert(1)
        session.insert(2)
        let frames = session.frames()
        let widths = frames.values.map(\.width).sorted()
        #expect(widths[0] + widths[1] + 20 == 1200)
    }

    @Test("reconcile inserts and removes to match membership")
    func reconcile() {
        let session = BSPSession(workArea: area, gap: 0, splitRatio: 0.5, autoBalance: true)
        session.insert(1)
        session.insert(2)
        session.reconcile(with: [2, 3, 4])
        #expect(Set(session.frames().keys) == [2, 3, 4])
    }
}
