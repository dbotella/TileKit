import Testing
@testable import TileKit

@Suite("BSP never splits primary leaf")
struct BSPPrimaryLeafTests {
    private let area = LayoutRect(x: 0, y: 0, width: 1200, height: 800)

    @Test("third insert does not shrink primary leaf area")
    func protectPrimary() {
        let session = BSPSession(workArea: area, gap: 0, splitRatio: 0.66, autoBalance: false)
        session.insert(1)
        session.primaryWindowID = 1
        session.insert(2)
        let primaryAreaAfterSecond = session.area(of: 1)!.width * session.area(of: 1)!.height
        session.insert(3)
        let primaryAreaAfterThird = session.area(of: 1)!.width * session.area(of: 1)!.height
        #expect(abs(primaryAreaAfterThird - primaryAreaAfterSecond) < 1.0)
        #expect(session.windowCount == 3)
        #expect(session.contains(1) && session.contains(2) && session.contains(3))
    }

    @Test("largest leaf prefers area then top-left")
    func largestLeaf() {
        let session = BSPSession(workArea: area, gap: 0, splitRatio: 0.7, autoBalance: false)
        session.insert(1)
        session.insert(2)
        let largest = session.largestLeafWindowID()
        #expect(largest == 1 || largest == 2)
        if let largest, let frame = session.area(of: largest) {
            let other = largest == 1 ? UInt32(2) : 1
            let otherFrame = session.area(of: other)!
            let a = frame.width * frame.height
            let b = otherFrame.width * otherFrame.height
            #expect(a + 0.5 >= b)
        }
    }

    @Test("promote swaps into largest leaf")
    func promoteToLargest() {
        let session = BSPSession(workArea: area, gap: 0, splitRatio: 0.7, autoBalance: false)
        session.insert(1)
        session.insert(2)
        session.insert(3)
        let largest = session.largestLeafWindowID()!
        let other = session.orderedWindowIDs().first { $0 != largest }!
        #expect(session.promoteToLargestLeaf(other))
        #expect(session.largestLeafWindowID() == other)
    }
}
