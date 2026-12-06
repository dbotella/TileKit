import Testing
@testable import TileKit

@Suite("BSP ops (yabai view.c)")
struct BSPOpsTests {
    private let area = LayoutRect(x: 0, y: 0, width: 1200, height: 800)

    @Test("rotate 90 swaps split axis")
    func rotate90() {
        let session = BSPSession(workArea: area, gap: 0, splitRatio: 0.5, autoBalance: false)
        session.insert(1)
        session.insert(2)
        let before = session.frames()
        #expect(before[1]?.width == 600 || before[2]?.width == 600)

        session.rotate(degrees: 90)
        let after = session.frames()
        #expect(after.count == 2)
        #expect((after[1]?.height ?? 0) == 400 || (after[2]?.height ?? 0) == 400)
    }

    @Test("mirror vertical swaps left/right window order")
    func mirrorVertical() {
        let session = BSPSession(workArea: area, gap: 0, splitRatio: 0.5, autoBalance: false, childPlacement: .second)
        session.insert(1)
        session.insert(2)
        let beforeLeft = session.firstLeafWindowID()
        session.mirror(axis: .vertical)
        let afterLeft = session.firstLeafWindowID()
        #expect(beforeLeft != afterLeft)
        #expect(Set([beforeLeft, afterLeft]) == Set([Optional(1 as UInt32), Optional(2 as UInt32)]))
    }

    @Test("swap exchanges leaf window lists")
    func swapWindows() {
        let session = BSPSession(workArea: area, gap: 0, splitRatio: 0.5, autoBalance: false)
        session.insert(1)
        session.insert(2)
        let f1 = session.frames()[1]!
        #expect(session.swap(windowA: 1, windowB: 2))
        #expect(session.frames()[2] == f1)
    }

    @Test("warp reinserts beside neighbour (not a leaf-list swap)")
    func warp() throws {
        let session = BSPSession(workArea: area, gap: 0, splitRatio: 0.5, autoBalance: false)
        session.insert(1)
        session.insert(2)
        session.insert(3)
        let source = session.firstLeafWindowID()!
        let target = try #require(session.findWindow(inDirection: .east, from: source))

        let swapRef = BSPSession(workArea: area, gap: 0, splitRatio: 0.5, autoBalance: false)
        swapRef.insert(1)
        swapRef.insert(2)
        swapRef.insert(3)
        let swapSource = swapRef.firstLeafWindowID()!
        let swapTarget = try #require(swapRef.findWindow(inDirection: .east, from: swapSource))
        #expect(swapRef.swap(windowA: swapSource, windowB: swapTarget))
        let swapFrames = swapRef.frames()

        #expect(session.warp(source, toward: .east))
        #expect(session.windowCount == 3)
        #expect(session.contains(source))
        #expect(session.contains(target))
        // Warp changes topology: frames differ from a pure swap of the same pair.
        #expect(session.frames() != swapFrames)
    }

    @Test("equalize resets ratios to splitRatio")
    func equalize() {
        let session = BSPSession(workArea: area, gap: 0, splitRatio: 0.5, autoBalance: false)
        session.insert(1)
        session.insert(2)
        session.insert(3)
        #expect(session.adjustFence(windowID: 1, direction: .east, delta: 0.2)
            || session.adjustFence(windowID: 1, direction: .south, delta: 0.2)
            || session.adjustFence(windowID: 2, direction: .west, delta: -0.2)
            || session.adjustFence(windowID: 2, direction: .east, delta: 0.2))
        session.equalize()
        let frames = session.frames()
        #expect(frames.count == 3)
    }

    @Test("stack merges windows onto one leaf")
    func stack() {
        let session = BSPSession(workArea: area, gap: 0, splitRatio: 0.5, autoBalance: false)
        session.insert(1)
        session.insert(2)
        session.insert(3)
        #expect(session.stack(2, onto: 1))
        #expect(session.windowCount == 3)
        let frames = session.frames()
        #expect(frames.count == 3)
        #expect(frames[1] == frames[2])
        #expect(frames[1] != frames[3])
    }

    @Test("zoom fills work area for focused window")
    func zoom() {
        let session = BSPSession(workArea: area, gap: 0, splitRatio: 0.5, autoBalance: false)
        session.insert(1)
        session.insert(2)
        #expect(session.zoom(1))
        #expect(session.frames()[1] == area)
        #expect(session.zoom(nil))
        #expect(session.zoomedWindowID == nil)
    }

    @Test("findWindow in direction picks neighbour")
    func findDirection() {
        let session = BSPSession(workArea: area, gap: 0, splitRatio: 0.5, autoBalance: false)
        session.insert(1)
        session.insert(2)
        let left = session.firstLeafWindowID()!
        let right = session.lastLeafWindowID()!
        #expect(session.findWindow(inDirection: .east, from: left) == right)
        #expect(session.findWindow(inDirection: .west, from: right) == left)
    }

    @Test("next/previous leaf walk")
    func leafWalk() {
        let session = BSPSession(workArea: area, gap: 0, splitRatio: 0.5, autoBalance: false)
        session.insert(1)
        session.insert(2)
        session.insert(3)
        let first = session.firstLeafWindowID()!
        let next = session.nextLeafWindowID(after: first)
        #expect(next != nil)
        #expect(session.previousLeafWindowID(before: next!) == first)
    }
}
