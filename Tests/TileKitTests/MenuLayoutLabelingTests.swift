import Foundation
import Testing
@testable import TileKit

@Suite("Menu layout labeling")
struct MenuLayoutLabelingTests {
    @Test("main at ⅗ uses the fraction token")
    func namesMainWindowThreeFifths() {
        let label = MenuLayoutLabeling.label(
            intent: .main(edge: .left, ratio: 0.6),
            mainOwnerName: "Claude",
            fallbackRatio: 0.5,
            language: .french
        )
        #expect(label == "Claude à gauche · ⅗")
    }

    @Test("half main names the window with ½")
    func namesHalfMain() {
        let label = MenuLayoutLabeling.label(
            intent: .main(edge: .left, ratio: 0.5),
            mainOwnerName: "Grok Build",
            fallbackRatio: 0.6,
            language: .french
        )
        #expect(label == "Grok Build à gauche · ½")
    }

    @Test("grid two columns is Quarts 2×2")
    func quartersFrench() {
        let label = MenuLayoutLabeling.label(
            intent: .grid(columns: 2),
            mainOwnerName: "Claude",
            fallbackRatio: 0.6,
            language: .french
        )
        #expect(label == "Quarts (2×2)")
    }

    @Test("LayoutMenuIcon is a template image")
    func layoutMenuIconTemplate() {
        let image = LayoutMenuIcon.image(for: .halfLeft, windowCount: 4, mainRatio: 0.5)
        #expect(image.isTemplate)
        #expect(image.size.width == 22)
        #expect(image.size.height == 14)
    }
}
