import Foundation
import Testing
@testable import TileKit

@Suite("Sticky window order")
struct StickyWindowOrderTests {
    @Test("keeps existing order when frontmost preference changes")
    func keepsOrder() {
        var sticky = StickyWindowOrder(ids: [10, 20, 30])
        // Incoming preferred order would put 30 first (focus changed).
        let result = sticky.reconcile(incoming: [30, 10, 20], primaryID: nil)
        #expect(result == [10, 20, 30])
    }

    @Test("appends new windows at the end")
    func appendsNew() {
        var sticky = StickyWindowOrder(ids: [10, 20])
        let result = sticky.reconcile(incoming: [20, 10, 40], primaryID: nil)
        #expect(result == [10, 20, 40])
    }

    @Test("drops destroyed windows")
    func dropsGone() {
        var sticky = StickyWindowOrder(ids: [10, 20, 30])
        let result = sticky.reconcile(incoming: [30, 10], primaryID: nil)
        #expect(result == [10, 30])
    }

    @Test("promotes primary without reshuffling the rest")
    func promotesPrimary() {
        var sticky = StickyWindowOrder(ids: [10, 20, 30])
        let result = sticky.reconcile(incoming: [10, 20, 30], primaryID: 30)
        #expect(result == [30, 10, 20])
    }

    @Test("empty sticky seeds from incoming")
    func seeds() {
        var sticky = StickyWindowOrder()
        let result = sticky.reconcile(incoming: [5, 6, 7], primaryID: 6)
        #expect(result == [6, 5, 7])
    }
}
