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
        let lines = WheelKeyChrome.azerty.legendLines
        #expect(lines.count == 2)
        #expect(lines[0].contains("Z"))
        #expect(lines[0].contains("Principal"))
        #expect(lines[0].contains("Espace"))
        #expect(lines[1].contains("Tab"))
        #expect(lines[1].contains("Esc"))
    }
}
