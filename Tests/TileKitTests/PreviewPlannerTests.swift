import Testing
@testable import TileKit

@Suite("Preview planner")
struct PreviewPlannerTests {
    @Test("builds proposed frames for eligible current-space windows")
    func buildsPreview() {
        let windows = [
            WindowInfo(
                id: 10, pid: 1, ownerName: "A", title: "one", layer: 0, isOnscreen: true,
                frame: RectDTO(x: 0, y: 0, width: 100, height: 100),
                spaceIDs: [1], onCurrentSpace: true, eligibility: .eligible, exclusionReason: nil
            ),
            WindowInfo(
                id: 11, pid: 2, ownerName: "B", title: "two", layer: 0, isOnscreen: true,
                frame: RectDTO(x: 200, y: 0, width: 100, height: 100),
                spaceIDs: [1], onCurrentSpace: true, eligibility: .eligible, exclusionReason: nil
            ),
            WindowInfo(
                id: 12, pid: 3, ownerName: "Dock", title: nil, layer: 20, isOnscreen: true,
                frame: RectDTO(x: 0, y: 0, width: 10, height: 10),
                spaceIDs: [1], onCurrentSpace: true, eligibility: .excluded, exclusionReason: "non-zero-layer"
            ),
        ]
        let workArea = LayoutRect(x: 0, y: 50, width: 1000, height: 700)
        let report = PreviewPlanner.plan(
            kind: .columns,
            windows: windows,
            workArea: workArea,
            config: LayoutConfig(gap: 0, padding: .zero, mainRatio: 0.5),
            spaceCapability: .supported,
            currentSpaceIDs: [1]
        )
        #expect(report.movedWindows == false)
        #expect(report.entries.count == 2)
        #expect(report.entries[0].windowID == 10)
        #expect(report.entries[0].proposed == LayoutRect(x: 0, y: 50, width: 500, height: 700))
        #expect(report.entries[1].proposed == LayoutRect(x: 500, y: 50, width: 500, height: 700))
    }

    @Test("reports empty when no eligible windows")
    func emptyEligible() {
        let report = PreviewPlanner.plan(
            kind: .grid,
            windows: [],
            workArea: LayoutRect(x: 0, y: 0, width: 800, height: 600),
            config: .init(),
            spaceCapability: .supported,
            currentSpaceIDs: [1]
        )
        #expect(report.entries.isEmpty)
        #expect(report.detail == "No eligible windows on the current Space.")
    }
}
