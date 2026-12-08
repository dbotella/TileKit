import Foundation
import Testing
@testable import TileKit

@Suite("Main side preference")
struct MainSidePreferenceTests {
    @Test("auto picks left on landscape and top on portrait")
    func autoResolution() {
        #expect(MainSidePreference.auto.resolvedEdge(aspectWidthOverHeight: 1.6) == .left)
        #expect(MainSidePreference.auto.resolvedEdge(aspectWidthOverHeight: 1.0) == .left)
        #expect(MainSidePreference.auto.resolvedEdge(aspectWidthOverHeight: 0.75) == .top)
    }

    @Test("explicit sides resolve to themselves")
    func explicitSides() {
        #expect(MainSidePreference.left.resolvedEdge(aspectWidthOverHeight: 0.5) == .left)
        #expect(MainSidePreference.right.resolvedEdge(aspectWidthOverHeight: 2.0) == .right)
        #expect(MainSidePreference.top.resolvedEdge(aspectWidthOverHeight: 2.0) == .top)
        #expect(MainSidePreference.bottom.resolvedEdge(aspectWidthOverHeight: 0.5) == .bottom)
    }

    @Test("menu main-stack keeps preferred half, two-thirds, and center only")
    func menuKindsPreferSide() {
        #expect(
            MainSideCatalog.menuMainStackKinds(edge: .left)
                == [.halfLeft, .twoThirdsLeft, .centerMain]
        )
        #expect(
            MainSideCatalog.menuMainStackKinds(edge: .right)
                == [.halfRight, .twoThirdsRight, .centerMain]
        )
        #expect(
            MainSideCatalog.menuMainStackKinds(edge: .top)
                == [.mainTop, .centerMain]
        )
        #expect(
            MainSideCatalog.menuMainStackKinds(edge: .bottom)
                == [.mainBottom, .centerMain]
        )
    }

    @Test("selector main-stack lists preferred edge first, then the rest")
    func selectorOrdersPreferredFirst() {
        let leftFirst = MainSideCatalog.selectorMainStackKinds(edge: .left)
        #expect(Array(leftFirst.prefix(3)) == [.halfLeft, .twoThirdsLeft, .centerMain])
        #expect(leftFirst.contains(.halfRight))
        #expect(leftFirst.contains(.mainTop))
        #expect(Set(leftFirst).count == leftFirst.count)

        let topFirst = MainSideCatalog.selectorMainStackKinds(edge: .top)
        #expect(topFirst.first == .mainTop)
        #expect(topFirst.contains(.halfLeft))
    }

    @Test("⌥←→ flips to the opposite edge")
    func flipEdge() {
        #expect(MainSideCatalog.flipped(.left) == .right)
        #expect(MainSideCatalog.flipped(.right) == .left)
        #expect(MainSideCatalog.flipped(.top) == .bottom)
        #expect(MainSideCatalog.flipped(.bottom) == .top)
    }

    @Test("advisor candidates keep preferred-edge mains and center")
    func advisorFiltersToPreferredSide() {
        let left = MainSideCatalog.filterMainIntents(
            LayoutAdvisor.candidateIntents(config: LayoutConfig()),
            edge: .left
        )
        let mainEdges = left.compactMap(\.edge)
        #expect(mainEdges.allSatisfy { $0 == .left || $0 == nil })
        #expect(left.contains(where: { $0.structure == .center }))
        #expect(left.contains(where: { $0.structure == .equal }))
    }
}

@Suite("Unified layout labels")
struct UnifiedLayoutLabelTests {
    @Test("kind label names the window like the menu")
    func kindLabelNamesWindow() {
        let label = MenuLayoutLabeling.label(
            kind: .halfLeft,
            mainOwnerName: "Grok Build",
            fallbackRatio: 0.6,
            language: .english
        )
        #expect(label == "Grok Build on the left · ½")
    }

    @Test("center main names the window")
    func centerNamesWindow() {
        let label = MenuLayoutLabeling.label(
            kind: .centerMain,
            mainOwnerName: "Grok Build",
            fallbackRatio: 0.6,
            language: .english
        )
        #expect(label == "Grok Build centered · ⅗")
    }

    @Test("selector hint uses L10n keys, not mixed French")
    func selectorHintLocalized() {
        let en = KeybindingCatalog.selectorHint(usesPrimaryPane: true, chrome: .qwerty, language: .english)
        #expect(!en.contains("bord"))
        #expect(!en.contains("aide"))
        #expect(en.contains("edge") || en.contains("main"))
        let fr = KeybindingCatalog.selectorHint(usesPrimaryPane: true, chrome: .azerty, language: .french)
        #expect(fr.contains("bord") || fr.contains("aide"))
    }
}
