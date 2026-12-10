import Foundation
import Testing
@testable import TileKit

@Suite("Layout wheel session")
struct LayoutWheelSessionTests {
    private let suggestions: [LayoutIntent] = [
        .main(edge: .left, ratio: 2.0 / 3.0),
        .equal(axis: .horizontal),
        .bsp(),
    ]

    /// Past the default hub dead-zone (48).
    private let petalReach: Double = 80

    @Test("center is advisor organization, not a forced main-edge")
    func centerIsAdvisor() {
        var session = LayoutWheelSession(suggestions: suggestions, ratio: 0.6)
        #expect(session.selectedSector == .center)
        #expect(session.organization == .advisor)
        #expect(session.selectedIntent.displayLabel(language: .french) == "à gauche, ⅔")
        #expect(session.selectedIntent.displayLabel(language: .english) == "left, ⅔")
        #expect(session.selectedIntent.structure == .main)
    }

    @Test("petals pick organization types first")
    func petalsAreOrganizations() {
        var session = LayoutWheelSession(suggestions: suggestions, ratio: 0.6)
        session.updatePointer(dx: -petalReach, dy: 0)
        #expect(session.organization == .main)
        #expect(session.selectedIntent.structure == .main)

        session.updatePointer(dx: petalReach, dy: 0)
        #expect(session.organization == .equal)
        #expect(session.selectedIntent.structure == .equal)

        session.updatePointer(dx: 0, dy: -petalReach)
        #expect(session.organization == .grid)
        #expect(session.selectedIntent.structure == .grid)

        session.updatePointer(dx: 0, dy: petalReach)
        #expect(session.organization == .bsp)
        #expect(session.selectedIntent.structure == .bsp)
    }

    @Test("dead zone keeps advisor at center")
    func deadZone() {
        var session = LayoutWheelSession(suggestions: suggestions, ratio: 0.6)
        session.updatePointer(dx: 5, dy: 5)
        #expect(session.organization == .advisor)
        session.updatePointer(dx: 40, dy: 0)
        #expect(session.organization == .advisor)
    }

    @Test("dominant-axis aim forgives diagonal wobble")
    func dominantAxisAim() {
        var session = LayoutWheelSession(suggestions: suggestions, ratio: 0.6)
        // Mostly left, a bit up — should still be Principal, not Grille.
        session.updatePointer(dx: -petalReach, dy: -20)
        #expect(session.organization == .main)
    }

    @Test("keyboard select jumps to a petal and aims the pointer")
    func keyboardSelect() {
        var session = LayoutWheelSession(suggestions: suggestions, ratio: 0.6)
        session.select(.right)
        #expect(session.organization == .equal)
        #expect(session.pointerDX > 0)
        session.select(.center)
        #expect(session.organization == .advisor)
        #expect(session.pointerDistance == 0)
    }

    @Test("R on main cycles edge, not another organization")
    func refineMainEdge() {
        var session = LayoutWheelSession(suggestions: suggestions, ratio: 0.6)
        session.updatePointer(dx: -petalReach, dy: 0)
        #expect(session.selectedIntent.edge == .left)
        session.cycleRefine()
        #expect(session.selectedIntent.edge == .right)
        #expect(session.organization == .main)
    }

    @Test("R on equal toggles columns/rows")
    func refineEqualAxis() {
        var session = LayoutWheelSession(suggestions: suggestions, ratio: 0.6)
        session.updatePointer(dx: petalReach, dy: 0)
        #expect(session.selectedIntent.axis == .horizontal)
        session.cycleRefine()
        #expect(session.selectedIntent.axis == .vertical)
    }

    @Test("scroll-style ratio cycle on main changes proportion")
    func cycleRatioOnMain() {
        var session = LayoutWheelSession(suggestions: suggestions, ratio: 0.6)
        session.updatePointer(dx: -petalReach, dy: 0)
        let first = session.selectedIntent.ratio ?? 0
        session.cycleRatio()
        let second = session.selectedIntent.ratio ?? 0
        #expect(abs(first - second) > 0.01)
        #expect(session.organization == .main)
    }

    @Test("empty suggestions fall back to main-left via advisor")
    func emptyFallback() {
        let session = LayoutWheelSession(suggestions: [], ratio: 0.55)
        #expect(session.selectedIntent.structure == .main)
        #expect(session.selectedIntent.edge == .left)
    }

    @Test("Tab-style cycle rotates the main app on the intent")
    func cycleMainApp() {
        var session = LayoutWheelSession(
            suggestions: suggestions,
            ratio: 0.6,
            availableMains: ["Cursor", "Ghostty", "Safari"],
            preferredMain: "Ghostty"
        )
        #expect(session.mainApp == "Ghostty")
        #expect(session.selectedIntent.mainApp == "Ghostty")
        session.cycleMainApp()
        #expect(session.mainApp == "Safari")
        session.cycleMainApp(forward: false)
        #expect(session.mainApp == "Ghostty")
        #expect(session.label.contains("Ghostty"))
    }

    @Test("preferred main fuzzy-matches Grok → Grok Desktop (not Ghostty)")
    func preferredMainFuzzyNotAlphabetical() {
        let session = LayoutWheelSession(
            suggestions: suggestions,
            ratio: 0.6,
            availableMains: ["Cursor", "Ghostty", "Grok Desktop", "Safari"],
            preferredMain: "Grok"
        )
        #expect(session.mainApp == "Grok Desktop")
        #expect(session.selectedIntent.mainApp == "Grok Desktop")
        #expect(session.mainApp != "Ghostty")
    }

    @Test("indexOfPreferred prefers exact then containment")
    func indexOfPreferred() {
        let names = ["Cursor", "Ghostty", "Grok Desktop", "Safari"]
        #expect(LayoutWheelSession.indexOfPreferred("Ghostty", in: names) == 1)
        #expect(LayoutWheelSession.indexOfPreferred("grok", in: names) == 2)
        #expect(LayoutWheelSession.indexOfPreferred("Grok Desktop", in: names) == 2)
        #expect(LayoutWheelSession.indexOfPreferred("Terminal", in: names) == nil)
    }

    @Test("leaving the hub for a non-recommended petal is flagged")
    func leavingRecommendation() {
        var session = LayoutWheelSession(suggestions: suggestions, ratio: 0.6)
        #expect(session.followsRecommendation)
        #expect(session.recommendedSector == .left) // tip is main
        session.select(.right) // Égal — not the tip
        #expect(!session.followsRecommendation)
        // Label is locale-dependent (CI runners are often en_US).
        let marked = ["reco était", "reco was", "sugerencia era", "sugestão era"]
        #expect(marked.contains(where: { session.label.contains($0) }))
        session.select(.left) // Principal matches tip structure
        #expect(session.followsRecommendation)
        #expect(session.selectedIntent.edge == .left)
        #expect(abs((session.selectedIntent.ratio ?? 0) - 2.0 / 3.0) < 0.01)
    }
}
