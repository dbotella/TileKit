import Foundation
import Testing
@testable import TileKit

@Suite("Half main presets")
struct HalfMainLayoutTests {
    private let config = LayoutConfig(gap: 0, padding: .zero, mainRatio: 0.6)
    private let area = LayoutRect(x: 0, y: 0, width: 1200, height: 800)

    @Test("half-left is main at ½ and round-trips")
    func halfLeftAlias() {
        let intent = LayoutIntent.from(kind: .halfLeft, config: config)
        #expect(intent.structure == .main)
        #expect(intent.edge == .left)
        #expect(abs((intent.ratio ?? 0) - 0.5) < 0.001)
        #expect(intent.closestAlias(config: config) == .halfLeft)
        #expect(intent.resolveAlias(config: config) == .halfLeft)
    }

    @Test("half-right mirrors on the right")
    func halfRightGeometry() {
        let plan = LayoutRegistry.previewPlan(
            kind: .halfRight,
            workArea: area,
            windowCount: 3,
            config: config
        )
        let frames = plan.orderedIDs.compactMap { plan.frames[$0] }
        #expect(frames.count == 3)
        // Primary (first) occupies the right half.
        #expect(abs(frames[0].x - 600) < 1)
        #expect(abs(frames[0].width - 600) < 1)
        #expect(abs(frames[0].height - 800) < 1)
        // Stack on the left is two quarters.
        #expect(frames[1].x < 100)
        #expect(frames[2].x < 100)
        #expect(abs(frames[1].width - 600) < 1)
    }

    @Test("menu label names the window with ½ not percent")
    func menuLabelHalf() {
        let label = MenuLayoutLabeling.label(
            intent: .main(edge: .left, ratio: 0.5),
            mainOwnerName: "Grok Build",
            fallbackRatio: 0.6,
            language: .french
        )
        #expect(label == "Grok Build à gauche · ½")
    }

    @Test("menu label for two-thirds uses ⅔")
    func menuLabelTwoThirds() {
        let label = MenuLayoutLabeling.label(
            intent: .main(edge: .right, ratio: 2.0 / 3.0),
            mainOwnerName: "Grok Build",
            fallbackRatio: 0.6,
            language: .french
        )
        #expect(label == "Grok Build à droite · ⅔")
    }

    @Test("quarters needs four windows in the reference menu")
    func quartersNeedsFour() {
        #expect(LayoutReferenceMenuModel.minimumWindowCount(for: .quarters) == 4)
        #expect(LayoutReferenceMenuModel.isEnabled(.quarters, windowCount: 3) == false)
        #expect(LayoutReferenceMenuModel.isEnabled(.quarters, windowCount: 4))
        #expect(LayoutReferenceMenuModel.isEnabled(.halfLeft, windowCount: 2))
    }

    @Test("reference main section lists preferred half then two-thirds then center")
    func referenceMainOrder() {
        let main = LayoutReferenceMenuModel.sections.first { $0.id == "main" }
        #expect(main?.kinds == [.halfLeft, .twoThirdsLeft, .centerMain])
        #expect(
            LayoutReferenceMenuModel.sections(preferredEdge: .right).first { $0.id == "main" }?.kinds
                == [.halfRight, .twoThirdsRight, .centerMain]
        )
        let grid = LayoutReferenceMenuModel.sections.first { $0.id == "grid" }
        #expect(grid?.kinds == [.columns, .thirds, .quarters])
        #expect(grid?.kinds.contains(.quartersRight) != true)
    }

    @Test("quarters is incompatible below four windows")
    func quartersIncompatibleAtThree() {
        let ctx = AdvisorContext(
            windowCount: 3,
            workArea: area,
            minimumSizes: [],
            activeKind: nil,
            config: config
        )
        let evaluation = LayoutAdvisor.evaluate(kind: .quarters, context: ctx)
        #expect(evaluation.isCompatible == false)
    }
}
