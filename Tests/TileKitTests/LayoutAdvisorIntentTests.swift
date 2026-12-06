import Foundation
import Testing
@testable import TileKit

@Suite("Layout advisor intents")
struct LayoutAdvisorIntentTests {
    private func context(windows: Int, width: Double = 1600, height: Double = 1000) -> AdvisorContext {
        AdvisorContext(
            windowCount: windows,
            workArea: LayoutRect(x: 0, y: 0, width: width, height: height),
            minimumSizes: Array(repeating: LayoutSize(width: 280, height: 200), count: max(windows, 0)),
            config: LayoutConfig(gap: 8, padding: .zero, mainRatio: 0.6)
        )
    }

    @Test("suggested intents expose readable labels")
    func readableSuggestions() {
        let suggestions = LayoutAdvisor.suggestedIntents(context: context(windows: 3), limit: 3)
        #expect(!suggestions.isEmpty)
        #expect(suggestions.allSatisfy { !$0.label.isEmpty })
        #expect(suggestions.allSatisfy { $0.kind == $0.intent.resolveAlias(config: context(windows: 3).config) })
    }

    @Test("empty desk suggests unmanaged intent")
    func emptyDesk() {
        let suggestions = LayoutAdvisor.suggestedIntents(context: context(windows: 0))
        #expect(suggestions.count == 1)
        #expect(suggestions[0].intent.structure == .free)
        #expect(suggestions[0].kind == .unmanaged)
    }

    @Test("landscape three windows prefer a readable main or columns intent")
    func landscapeThree() {
        let suggestions = LayoutAdvisor.suggestedIntents(context: context(windows: 3), limit: 3)
        let structures = Set(suggestions.map(\.intent.structure))
        #expect(structures.contains(.main) || structures.contains(.equal) || structures.contains(.bsp))
        #expect(suggestions[0].label != suggestions[0].kind.rawValue)
    }

    @Test("suggestedKinds stays bridged from intents")
    func kindsBridge() {
        let ctx = context(windows: 2)
        let kinds = LayoutAdvisor.suggestedKinds(context: ctx, limit: 3)
        let fromIntents = LayoutAdvisor.suggestedIntents(context: ctx, limit: 3).map(\.kind)
        #expect(kinds == fromIntents)
    }

    @Test("four windows do not suggest duplicate geometries")
    func noDuplicateGeometry() {
        let ctx = context(windows: 4)
        let suggestions = LayoutAdvisor.suggestedIntents(context: ctx, limit: 3)
        #expect(suggestions.count <= 3)
        let plans = suggestions.map { suggestion in
            LayoutRegistry.previewPlan(
                kind: suggestion.kind,
                workArea: ctx.workArea,
                windowCount: ctx.windowCount,
                config: ctx.config
            )
        }
        func fingerprint(_ plan: LayoutPlan) -> String {
            plan.frames.values
                .map { f in
                    "\(Int((f.x / 4).rounded())),\(Int((f.y / 4).rounded())),\(Int((f.width / 4).rounded())),\(Int((f.height / 4).rounded()))"
                }
                .sorted()
                .joined(separator: "|")
        }
        let prints = plans.map(fingerprint)
        #expect(Set(prints).count == prints.count)
    }
}
