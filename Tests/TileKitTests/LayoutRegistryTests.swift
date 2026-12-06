import Testing
@testable import TileKit

@Suite("Layout registry")
struct LayoutRegistryTests {
    @Test("exposes every built-in layout id")
    func allBuiltIns() {
        let ids = Set(LayoutRegistry.all.map(\.id))
        #expect(ids.contains("bsp"))
        #expect(ids.contains("grid"))
        #expect(ids.contains("main-bottom"))
        #expect(ids.contains("float"))
        #expect(ids.contains("unmanaged"))
        #expect(LayoutRegistry.all.count == LayoutKind.allCases.count)
    }

    @Test("preview geometry comes from the engine")
    func previewUsesEngine() {
        let area = LayoutRect(x: 0, y: 0, width: 1000, height: 600)
        let plan = LayoutRegistry.previewPlan(
            kind: .mainLeft,
            workArea: area,
            windowCount: 3,
            config: LayoutConfig(gap: 0, padding: .zero, mainRatio: 0.6)
        )
        #expect(plan.frames.count == 3)
        #expect(plan.frames[1]?.width == 600)
    }

    @Test("main-bottom places primary under the stack")
    func mainBottom() {
        let plan = LayoutEngine.compute(
            kind: .mainBottom,
            workArea: LayoutRect(x: 0, y: 0, width: 1000, height: 800),
            windows: [
                LayoutWindow(id: 1, orderKey: 0),
                LayoutWindow(id: 2, orderKey: 1),
            ],
            config: LayoutConfig(gap: 0, padding: .zero, mainRatio: 0.5)
        )
        #expect(plan.frames[1] == LayoutRect(x: 0, y: 400, width: 1000, height: 400))
        #expect(plan.frames[2] == LayoutRect(x: 0, y: 0, width: 1000, height: 400))
    }

    @Test("float and unmanaged emit no frames")
    func nonMutating() {
        let windows = [LayoutWindow(id: 1, orderKey: 0)]
        let area = LayoutRect(x: 0, y: 0, width: 100, height: 100)
        let floatPlan = LayoutEngine.compute(kind: .float, workArea: area, windows: windows, config: .init())
        let unmanagedPlan = LayoutEngine.compute(kind: .unmanaged, workArea: area, windows: windows, config: .init())
        #expect(floatPlan.frames.isEmpty)
        #expect(unmanagedPlan.frames.isEmpty)
        #expect(LayoutRegistry.descriptor(for: .float).mutatesWindows == false)
        #expect(LayoutRegistry.descriptor(for: .unmanaged).mutatesWindows == false)
    }

    @Test("cliCommand reflects policy")
    func cliCommand() {
        #expect(
            LayoutRegistry.cliCommand(kind: .mainLeft, policy: .once, gap: 8, ratio: 0.65)
                == "tilectl apply main-left --once --gap 8 --ratio 0.65"
        )
        #expect(LayoutRegistry.cliCommand(kind: .unmanaged, policy: .unmanaged, gap: nil, ratio: nil) == "tilectl off")
    }
}
