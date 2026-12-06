import Testing
@testable import TileKit

@Suite("Window classifier")
struct WindowClassifierTests {
    @Test("marks standard on-screen layer-0 window eligible")
    func eligibleWindow() {
        let (eligibility, reason) = WindowClassifier.classify(
            ownerName: "Terminal",
            layer: 0,
            isOnscreen: true,
            frame: RectDTO(x: 0, y: 0, width: 800, height: 600),
            onCurrentSpace: true
        )
        #expect(eligibility == .eligible)
        #expect(reason == nil)
    }

    @Test("excludes Dock")
    func excludesDock() {
        let (eligibility, reason) = WindowClassifier.classify(
            ownerName: "Dock",
            layer: 0,
            isOnscreen: true,
            frame: RectDTO(x: 0, y: 0, width: 800, height: 120),
            onCurrentSpace: true
        )
        #expect(eligibility == .excluded)
        #expect(reason == "system-owner")
    }

    @Test("excludes non-zero layer")
    func excludesLayer() {
        let (eligibility, reason) = WindowClassifier.classify(
            ownerName: "Finder",
            layer: 25,
            isOnscreen: true,
            frame: RectDTO(x: 0, y: 0, width: 100, height: 100),
            onCurrentSpace: true
        )
        #expect(eligibility == .excluded)
        #expect(reason == "non-zero-layer")
    }

    @Test("excludes other space when known")
    func excludesOtherSpace() {
        let (eligibility, reason) = WindowClassifier.classify(
            ownerName: "Safari",
            layer: 0,
            isOnscreen: true,
            frame: RectDTO(x: 0, y: 0, width: 100, height: 100),
            onCurrentSpace: false
        )
        #expect(eligibility == .excluded)
        #expect(reason == "other-space")
    }

    @Test("keeps unknown space membership eligible if otherwise valid")
    func unknownSpaceStillEligible() {
        let (eligibility, reason) = WindowClassifier.classify(
            ownerName: "Safari",
            layer: 0,
            isOnscreen: true,
            frame: RectDTO(x: 0, y: 0, width: 100, height: 100),
            onCurrentSpace: nil
        )
        #expect(eligibility == .eligible)
        #expect(reason == nil)
    }

    @Test("excludes thin panel chrome")
    func excludesTooSmall() {
        let (eligibility, reason) = WindowClassifier.classify(
            ownerName: "Launcher",
            layer: 0,
            isOnscreen: true,
            frame: RectDTO(x: 0, y: 30, width: 3840, height: 44),
            onCurrentSpace: true
        )
        #expect(eligibility == .excluded)
        #expect(reason == "too-small")
    }

    @Test("excludes TileKit selector and menu-bar chrome")
    func excludesSelf() {
        let (eligibility, reason) = WindowClassifier.classify(
            ownerName: "TileKit",
            layer: 0,
            isOnscreen: true,
            frame: RectDTO(x: 100, y: 100, width: 520, height: 420),
            onCurrentSpace: true
        )
        #expect(eligibility == .excluded)
        #expect(reason == "system-owner")
    }
}
