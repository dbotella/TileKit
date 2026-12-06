import Foundation
import Testing
@testable import TileKit

@Suite("Layout sketch")
struct LayoutSketchTests {
    @Test("vertical then horizontal cut yields three cells")
    func twoCuts() {
        var sketch = LayoutSketch()
        sketch.cut(axis: .vertical, ratio: 0.5)
        #expect(sketch.leafCount == 2)
        sketch.cut(axis: .horizontal, ratio: 0.4, leafIndex: 1)
        #expect(sketch.leafCount == 3)
        let frames = sketch.frames(in: LayoutRect(x: 0, y: 0, width: 1000, height: 600), gap: 0)
        #expect(frames.count == 3)
        let areas = frames.map { $0.width * $0.height }.reduce(0, +)
        #expect(abs(areas - 1000 * 600) < 1)
    }

    @Test("nearest intent prefers equal columns after one vertical cut")
    func nearestIntent() {
        var sketch = LayoutSketch()
        sketch.cut(axis: .vertical, ratio: 0.5)
        #expect(sketch.nearestIntent()?.structure == .equal)
    }
}
