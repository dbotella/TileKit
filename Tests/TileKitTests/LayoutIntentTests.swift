import Foundation
import Testing
@testable import TileKit

@Suite("LayoutIntent parametric registry")
struct LayoutIntentTests {
    private let area = LayoutRect(x: 0, y: 0, width: 1200, height: 800)
    private let config = LayoutConfig(gap: 8, padding: .zero, mainRatio: 0.6)
    private let windows: [LayoutWindow] = (1...4).map {
        LayoutWindow(id: UInt32($0), orderKey: UInt64($0))
    }

    @Test("every LayoutKind maps to an intent and back to a stable alias")
    func roundTripAlias() {
        for kind in LayoutKind.allCases {
            let intent = LayoutIntent.from(kind: kind, config: config)
            let alias = intent.closestAlias(config: config)
            #expect(alias == kind, "kind \(kind.rawValue) → intent → \(String(describing: alias?.rawValue))")
        }
    }

    @Test("intent compute matches LayoutKind frames for all aliases")
    func framesMatchAlias() {
        for kind in LayoutKind.allCases {
            let viaKind = LayoutEngine.compute(
                kind: kind,
                workArea: area,
                windows: windows,
                config: config
            )
            let intent = LayoutIntent.from(kind: kind, config: config)
            let viaIntent = LayoutEngine.compute(
                intent: intent,
                workArea: area,
                windows: windows,
                config: config
            )
            #expect(viaIntent.frames == viaKind.frames, "frames diverge for \(kind.rawValue)")
            #expect(viaIntent.orderedIDs == viaKind.orderedIDs)
        }
    }

    @Test("readable labels describe structure and proportion")
    func displayLabels() {
        #expect(LayoutIntent.main(edge: .left, ratio: 2.0 / 3.0).displayLabel(language: .french) == "à gauche, ⅔")
        #expect(LayoutIntent.equal(axis: .horizontal).displayLabel(language: .french) == "colonnes égales")
        #expect(LayoutIntent.bsp().displayLabel(language: .french) == "BSP")
        #expect(LayoutIntent.focus(.monocle).displayLabel(language: .french) == "monocle")
        #expect(LayoutIntent.main(edge: .left, ratio: 2.0 / 3.0).displayLabel(language: .english) == "left, ⅔")
        #expect(LayoutIntent.equal(axis: .horizontal).displayLabel(language: .english) == "equal columns")
    }

    @Test("ratio cycle walks the main-edge steps")
    func ratioCycle() {
        var intent = LayoutIntent.main(edge: .left, ratio: 0.5)
        intent = LayoutIntent.cycleRatio(intent)
        #expect(abs((intent.ratio ?? 0) - 0.6) < 0.001)
        intent = LayoutIntent.cycleRatio(intent)
        #expect(abs((intent.ratio ?? 0) - (2.0 / 3.0)) < 0.01)
        intent = LayoutIntent.cycleRatio(intent)
        #expect(abs((intent.ratio ?? 0) - 0.78) < 0.001)
        intent = LayoutIntent.cycleRatio(intent)
        #expect(abs((intent.ratio ?? 0) - 0.22) < 0.001)
        intent = LayoutIntent.cycleRatio(intent)
        #expect(abs((intent.ratio ?? 0) - 0.5) < 0.001)
    }

    @Test("arrow edge builds a main intent")
    func intentForEdge() {
        let left = LayoutIntent.forArrow(.left, ratio: 0.6)
        #expect(left.structure == .main)
        #expect(left.edge == .left)
        #expect(left.closestAlias(config: config) == .mainLeft)
    }
}
