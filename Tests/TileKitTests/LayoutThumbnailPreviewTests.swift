import Testing
@testable import TileKit

@Suite("Layout thumbnail preview")
struct LayoutThumbnailPreviewTests {
    @Test("preview work area matches screen aspect")
    func previewAspect() {
        let area = LayoutThumbnail.previewWorkArea(aspectWidthOverHeight: 3840.0 / 2036.0)
        #expect(abs(area.width / area.height - 3840.0 / 2036.0) < 0.01)
        #expect(area.width == 240)
    }

    @Test("preview gap is large enough to stay visible at glyph size")
    func previewGapVisible() {
        let gap = LayoutThumbnail.previewGap(glyphWidth: 78, visualGap: 2, referenceWidth: 240)
        // Engine gap projected onto 78pt glyph ≈ visualGap.
        let projected = gap * 78 / 240
        #expect(projected >= 1.9)
        #expect(projected <= 2.2)
    }

    @Test("display thumbnails for bsp and thirds differ with five windows")
    func bspDiffersFromThirds() {
        let aspect = 3840.0 / 2036.0
        let bsp = LayoutThumbnail.makeForDisplay(kind: .bsp, windowCount: 5, aspectWidthOverHeight: aspect)
        let thirds = LayoutThumbnail.makeForDisplay(kind: .thirds, windowCount: 5, aspectWidthOverHeight: aspect)
        #expect(bsp.cells.count == 5)
        #expect(thirds.cells.count == 5)
        #expect(bsp.cells != thirds.cells)
    }

    @Test("user-facing reason has no debug jargon")
    func userFacingReasons() {
        let ctx = AdvisorContext(
            windowCount: 5,
            workArea: LayoutRect(x: 0, y: 0, width: 3840, height: 2036),
            minimumSizes: Array(repeating: LayoutSize(width: 280, height: 200), count: 5)
        )
        let evaluation = LayoutAdvisor.evaluate(kind: .bsp, context: ctx)
        let blurb = LayoutAdvisor.userFacingReason(evaluation: evaluation, context: ctx)
        #expect(!blurb.lowercased().contains("window-count"))
        #expect(!blurb.lowercased().contains("base "))
        #expect(!blurb.isEmpty)
    }
}
