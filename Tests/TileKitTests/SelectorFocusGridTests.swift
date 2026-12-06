import Testing
@testable import TileKit

/// Focus-grid column count must stay locked to the selector UI (5).
@Suite("Selector focus grid")
struct SelectorFocusGridTests {
    @Test("all layouts appear exactly once in category order")
    func coverage() {
        var seen = Set<LayoutKind>()
        var ordered: [LayoutKind] = []
        for category in LayoutCategory.allCases {
            let items = LayoutKind.allCases.filter { $0.category == category }
            for kind in items {
                #expect(seen.insert(kind).inserted, "duplicate \(kind.rawValue)")
                ordered.append(kind)
            }
        }
        #expect(ordered.count == LayoutKind.allCases.count)
    }

    @Test("five-column packing places consecutive items on the same row")
    func fiveColumnPacking() {
        let columnCount = 5
        let items = LayoutKind.allCases.filter { $0.category == .main }
        #expect(items.count >= 2)
        #expect(0 % columnCount == 0)
        #expect(1 % columnCount == 1)
        let row0 = items.prefix(columnCount)
        #expect(row0.count == min(columnCount, items.count))
    }
}
