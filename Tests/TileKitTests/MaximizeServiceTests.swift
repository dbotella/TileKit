import Testing
@testable import TileKit

@Suite("Maximize service")
struct MaximizeServiceTests {
    @Test("target frame fills the work area")
    func fillsWorkArea() {
        let area = LayoutRect(x: 10, y: 30, width: 1400, height: 860)
        #expect(MaximizeService.targetFrame(workArea: area) == area)
    }

    @Test("approximatelyEqual detects maximized windows")
    func equality() {
        let a = LayoutRect(x: 0, y: 25, width: 1440, height: 875)
        let b = LayoutRect(x: 1, y: 26, width: 1439, height: 874)
        #expect(MaximizeService.approximatelyEqual(a, b))
        #expect(!MaximizeService.approximatelyEqual(a, LayoutRect(x: 0, y: 25, width: 700, height: 875)))
    }

    @Test("history toggles restore after maximize")
    func historyToggle() {
        var history = MaximizeHistory()
        let id: UInt32 = 42
        let previous = LayoutRect(x: 100, y: 100, width: 800, height: 600)
        let maximized = LayoutRect(x: 0, y: 25, width: 1440, height: 875)

        history.rememberPreMaximize(windowID: id, frame: previous)
        #expect(history.preMaximizeFrame(for: id) == previous)

        #expect(history.shouldRestore(windowID: id, current: maximized, workArea: maximized))
        history.clear(windowID: id)
        #expect(!history.shouldRestore(windowID: id, current: maximized, workArea: maximized))
    }
}
