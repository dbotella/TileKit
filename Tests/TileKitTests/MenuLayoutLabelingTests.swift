import Foundation
import Testing
@testable import TileKit

@Suite("Menu layout labeling")
struct MenuLayoutLabelingTests {
    @Test("main-left names the window and percent")
    func namesMainWindow() {
        let label = MenuLayoutLabeling.label(
            intent: .main(edge: .left, ratio: 0.6),
            mainOwnerName: "Claude",
            fallbackRatio: 0.5,
            language: .french
        )
        #expect(label == "Claude à gauche · 60 %")
    }

    @Test("grid two columns becomes Quarts in French")
    func quartersFrench() {
        let label = MenuLayoutLabeling.label(
            intent: .grid(columns: 2),
            mainOwnerName: "Claude",
            fallbackRatio: 0.6,
            language: .french
        )
        #expect(label == "Quarts")
    }

    @Test("LayoutMenuIcon is a template image")
    func layoutMenuIconTemplate() {
        let image = LayoutMenuIcon.image(for: .mainLeft, windowCount: 4, mainRatio: 0.6)
        #expect(image.isTemplate)
        #expect(image.size.width == 22)
        #expect(image.size.height == 14)
    }
}
