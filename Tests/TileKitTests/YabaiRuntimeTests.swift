import Testing
@testable import TileKit

@Suite("yabai SpaceView / WindowManager / rules / events")
struct YabaiRuntimeTests {
    private let bounds = LayoutRect(x: 0, y: 0, width: 1440, height: 900)

    @Test("SpaceView applies padding to work area")
    func spacePadding() {
        let view = SpaceView(
            spaceID: 1,
            displayBounds: bounds,
            paddingTop: 10,
            paddingBottom: 20,
            paddingLeft: 5,
            paddingRight: 15
        )
        #expect(view.workArea == LayoutRect(x: 5, y: 10, width: 1420, height: 870))
    }

    @Test("SpaceManager ensureView is idempotent")
    func spaceManager() {
        let sm = SpaceManager()
        let a = sm.ensureView(spaceID: 42, displayBounds: bounds)
        let b = sm.ensureView(spaceID: 42, displayBounds: bounds)
        #expect(a === b)
        #expect(sm.allViews().count == 1)
    }

    @Test("RuleEngine manage=off excludes apps")
    func rules() {
        let engine = RuleEngine()
        engine.add(WindowRule(appRegex: "Finder", manage: false))
        #expect(engine.shouldManage(context: RuleMatchContext(appName: "Finder", windowTitle: "Desktop")) == false)
        #expect(engine.shouldManage(context: RuleMatchContext(appName: "Safari", windowTitle: "Apple")) == true)
    }

    @Test("EventLoop drains handlers")
    func eventLoop() {
        final class Box: @unchecked Sendable {
            var seen: [YabaiEventKind] = []
        }
        let box = Box()
        let loop = YabaiEventLoop()
        loop.on(.windowCreated) { event in
            box.seen.append(event.kind)
        }
        loop.post(YabaiEvent(kind: .windowCreated, windowID: 7))
        #expect(loop.drain() == 1)
        #expect(box.seen == [.windowCreated])
        #expect(loop.processedCount == 1)
    }

    @Test("SignalRegistry emits matching signals")
    func signals() {
        let registry = SignalRegistry()
        registry.add(YabaiSignal(label: .windowFocused, action: "echo focused"))
        let fired = registry.emit(.windowFocused, windowID: 9)
        #expect(fired.count == 1)
        #expect(fired[0].action == "echo focused")
    }

    @Test("WindowManager reconcile builds BSP frames")
    func windowManagerReconcile() {
        let wm = WindowManager(dryRun: true)
        let report = WindowsReport(
            spaceCapability: .supported,
            spaceDetail: nil,
            currentSpaceIDs: [1],
            windows: [
                WindowInfo(
                    id: 10,
                    pid: 100,
                    ownerName: "A",
                    title: "a",
                    layer: 0,
                    isOnscreen: true,
                    frame: RectDTO(x: 0, y: 0, width: 400, height: 400),
                    spaceIDs: [1],
                    onCurrentSpace: true,
                    eligibility: .eligible,
                    exclusionReason: nil
                ),
                WindowInfo(
                    id: 11,
                    pid: 101,
                    ownerName: "B",
                    title: "b",
                    layer: 0,
                    isOnscreen: true,
                    frame: RectDTO(x: 400, y: 0, width: 400, height: 400),
                    spaceIDs: [1],
                    onCurrentSpace: true,
                    eligibility: .eligible,
                    exclusionReason: nil
                ),
            ]
        )
        let displays = [
            DisplayInfo(
                id: 1,
                uuid: nil,
                name: "Built-in",
                frame: RectDTO(x: 0, y: 0, width: 1440, height: 900),
                visibleFrame: RectDTO(x: 0, y: 25, width: 1440, height: 875),
                isMain: true,
                backingScaleFactor: 2
            ),
        ]
        wm.reconcile(windowsReport: report, displays: displays)
        #expect(wm.windows.count == 2)
        let frames = wm.plannedFrames(for: 1)
        #expect(frames.count == 2)
        let flush = wm.flush(apply: false)
        #expect(flush.planned == 2)
        #expect(flush.applied == 0)
    }

    @Test("MessageRouter parses yabai-like query")
    func messageParse() throws {
        let msg = try MessageRouter.parse(["query", "--windows"])
        #expect(msg == .queryWindows)
        let focus = try MessageRouter.parse(["window", "--focus", "east"])
        #expect(focus == .windowFocus(.east))
        let layout = try MessageRouter.parse(["space", "--layout", "bsp"])
        #expect(layout == .spaceLayout(.bsp))
    }

    @Test("MessageRouter config round-trip")
    @MainActor
    func messageConfig() {
        let wm = WindowManager(dryRun: true)
        let set = MessageRouter.dispatch(.config(key: "window_gap", value: "12"), runtime: wm)
        #expect(set.ok)
        #expect(wm.spaceManager.defaultGap == 12)
        let get = MessageRouter.dispatch(.config(key: "window_gap", value: nil), runtime: wm)
        #expect(get.message == "12.0" || get.message == "12")
    }
}
