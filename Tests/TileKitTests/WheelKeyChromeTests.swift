import Foundation
import Testing
@testable import TileKit

@Suite("Wheel key chrome")
struct WheelKeyChromeTests {
    @Test("AZERTY home-row labels read ZQSD")
    func azertyLabels() {
        let chrome = WheelKeyChrome.azerty
        #expect(chrome.homeRow == "ZQSD")
        #expect(chrome.up == "Z")
        #expect(chrome.left == "Q")
        #expect(chrome.key(for: .top) == "Z")
        #expect(chrome.key(for: .center) == "␣")
    }

    @Test("QWERTY home-row labels read WASD")
    func qwertyLabels() {
        let chrome = WheelKeyChrome.qwerty
        #expect(chrome.homeRow == "WASD")
        #expect(chrome.key(for: .left) == "A")
        #expect(chrome.key(for: .right) == "D")
    }

    @Test("legend explains org keys then refine keys")
    func legendLines() {
        let fr = WheelKeyChrome.azerty.legendLines(language: .french)
        #expect(fr.count == 2)
        #expect(fr[0].contains("Z"))
        #expect(fr[0].contains("Principal"))
        #expect(fr[0].contains("Espace"))
        #expect(fr[1].contains("Tab"))
        #expect(fr[1].contains("Esc"))

        let en = WheelKeyChrome.azerty.legendLines(language: .english)
        #expect(en[0].contains("Main"))
        #expect(en[0].contains("Space") || en[0].contains("Suggest"))
    }
}
