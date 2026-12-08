import Foundation
import Testing
@testable import TileKit

@Suite("Placement geometry match")
struct PlacementGeometryMatchTests {
    private let area = LayoutRect(x: 0, y: 0, width: 1200, height: 800)

    @Test("left half matches")
    func leftHalf() {
        let frame = RectangleSnap.frame(for: .leftHalf, in: area)
        #expect(PlacementGeometryMatch.match(frame: frame, in: area) == .leftHalf)
    }

    @Test("two-thirds left still matches leftHalf")
    func twoThirdsLeft() {
        let frame = RectangleSnap.frame(for: .leftHalf, ratio: 2.0 / 3.0, in: area)
        #expect(PlacementGeometryMatch.match(frame: frame, in: area) == .leftHalf)
    }

    @Test("top-left quarter matches")
    func topLeft() {
        let frame = RectangleSnap.frame(for: .topLeft, in: area)
        #expect(PlacementGeometryMatch.match(frame: frame, in: area) == .topLeft)
    }

    @Test("maximize matches full work area")
    func maximize() {
        #expect(PlacementGeometryMatch.match(frame: area, in: area) == .maximize)
    }

    @Test("arbitrary free frame returns nil")
    func free() {
        let frame = LayoutRect(x: 80, y: 90, width: 500, height: 400)
        #expect(PlacementGeometryMatch.match(frame: frame, in: area) == nil)
    }
}

@Suite("Placement suggestion ranker")
struct PlacementSuggestionRankerTests {
    @Test("excludes the current placement")
    func excludesCurrent() {
        let suggestions = PlacementSuggestionRanker.suggestions(
            current: .leftHalf,
            deskManaged: false,
            limit: 4
        )
        #expect(!suggestions.contains(.leftHalf))
        #expect(suggestions.first == .rightHalf)
        #expect(suggestions.contains(.maximize))
    }

    @Test("free desk gets halves and maximize first")
    func freeDefaults() {
        let suggestions = PlacementSuggestionRanker.suggestions(
            current: nil,
            deskManaged: false,
            limit: 4
        )
        #expect(suggestions == [.leftHalf, .rightHalf, .maximize, .topLeft])
    }

    @Test("managed desk drops unavailable corners")
    func managedFiltersCorners() {
        let suggestions = PlacementSuggestionRanker.suggestions(
            current: .leftHalf,
            deskManaged: true,
            limit: 6
        )
        #expect(!suggestions.contains(.topLeft))
        #expect(!suggestions.contains(.topRight))
        #expect(suggestions.contains(.rightHalf))
        #expect(suggestions.contains(.maximize))
    }
}
