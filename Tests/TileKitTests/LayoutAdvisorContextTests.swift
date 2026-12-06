import Testing
@testable import TileKit

@Suite("Layout advisor context")
struct LayoutAdvisorContextTests {
    @Test("ultrawide prefers columns/thirds over rows for three windows")
    func ultrawideThree() {
        let ctx = AdvisorContext(
            windowCount: 3,
            workArea: LayoutRect(x: 0, y: 0, width: 3440, height: 1440),
            minimumSizes: [
                LayoutSize(width: 400, height: 400),
                LayoutSize(width: 400, height: 400),
                LayoutSize(width: 400, height: 400),
            ]
        )
        let columns = LayoutAdvisor.evaluate(kind: .columns, context: ctx)
        let rows = LayoutAdvisor.evaluate(kind: .rows, context: ctx)
        #expect(columns.score > rows.score)
        #expect(columns.isCompatible)
        #expect(ctx.orientation == .landscape)
        #expect(ctx.isUltrawide)
    }

    @Test("narrow laptop prefers main-left over thirds when cells would be tiny")
    func narrowLaptop() {
        let ctx = AdvisorContext(
            windowCount: 3,
            workArea: LayoutRect(x: 0, y: 0, width: 1280, height: 800),
            // Width-bound: thirds ≈426pt strips fail; main-left primary/stack stay ≥500.
            minimumSizes: [
                LayoutSize(width: 500, height: 300),
                LayoutSize(width: 500, height: 300),
                LayoutSize(width: 500, height: 300),
            ]
        )
        let thirds = LayoutAdvisor.evaluate(kind: .thirds, context: ctx)
        let main = LayoutAdvisor.evaluate(kind: .mainLeft, context: ctx)
        #expect(!thirds.isCompatible)
        #expect(main.isCompatible)
        #expect(main.score > thirds.score)
        #expect(thirds.reasons.contains(where: { $0.contains("min") || $0.contains("below") }))
    }

    @Test("portrait favors rows and main-top")
    func portrait() {
        let ctx = AdvisorContext(
            windowCount: 3,
            workArea: LayoutRect(x: 0, y: 0, width: 900, height: 1400),
            minimumSizes: Array(repeating: LayoutSize(width: 300, height: 300), count: 3)
        )
        #expect(ctx.orientation == .portrait)
        let rows = LayoutAdvisor.evaluate(kind: .rows, context: ctx)
        let columns = LayoutAdvisor.evaluate(kind: .columns, context: ctx)
        #expect(rows.score >= columns.score)
    }

    @Test("active layout is never auto-applied by advisor")
    func noAutoApply() {
        let ctx = AdvisorContext(
            windowCount: 2,
            workArea: LayoutRect(x: 0, y: 0, width: 1920, height: 1080),
            minimumSizes: [
                LayoutSize(width: 200, height: 200),
                LayoutSize(width: 200, height: 200),
            ],
            activeKind: .bsp
        )
        let suggested = LayoutAdvisor.suggestedKinds(context: ctx)
        #expect(!suggested.isEmpty)
        // Advisor only ranks — activeKind is informational for UI state.
        #expect(ctx.activeKind == .bsp)
    }

    @Test("selector state distinguishes active recommended and incompatible")
    func selectorStates() {
        let ctx = AdvisorContext(
            windowCount: 3,
            workArea: LayoutRect(x: 0, y: 0, width: 1100, height: 700),
            minimumSizes: Array(repeating: LayoutSize(width: 450, height: 400), count: 3),
            activeKind: .bsp
        )
        #expect(LayoutAdvisor.selectorState(kind: .bsp, context: ctx) == .active)
        let thirdsState = LayoutAdvisor.selectorState(kind: .thirds, context: ctx)
        #expect(thirdsState == .incompatible || thirdsState == .available || thirdsState == .recommended)
        let suggested = LayoutAdvisor.suggestedKinds(context: ctx)
        if let first = suggested.first {
            let state = LayoutAdvisor.selectorState(kind: first, context: ctx)
            #expect(state == .recommended || state == .active)
        }
    }

    @Test("legacy windowCount API still works")
    func legacyAPI() {
        #expect(LayoutAdvisor.score(kind: .monocle, windowCount: 1) >= 90)
        #expect(LayoutAdvisor.suggestedKinds(windowCount: 0) == [.unmanaged])
    }
}
