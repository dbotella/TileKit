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
        #expect(en[0].contains("Suggest"))
    }

    @Test("placement chrome labels cardinals, hub, and U/I/J/K corners")
    func placementSlotLabels() {
        let chrome = WheelKeyChrome.azerty
        #expect(chrome.placementKey(for: .top) == "Z")
        #expect(chrome.placementKey(for: .left) == "Q")
        #expect(chrome.placementKey(for: .center) == "␣")
        #expect(chrome.placementKey(for: .topLeft) == "U")
        #expect(chrome.placementKey(for: .topRight) == "I")
        #expect(chrome.placementKey(for: .bottomLeft) == "J")
        #expect(chrome.placementKey(for: .bottomRight) == "K")

        let lines = chrome.placementLegendLines(language: .french)
        #expect(lines.count == 2)
        #expect(lines[0].contains("Q"))
        #expect(lines[0].contains("taille") || lines[0].contains("quart"))
        #expect(lines[1].contains("Tab"))
    }
}
