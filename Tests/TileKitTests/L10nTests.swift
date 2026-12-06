import Testing
@testable import TileKit

@Suite("L10n FR / EN")
struct L10nTests {
    @Test("both catalogs define every L10nKey")
    func completeCatalogs() {
        #expect(L10n.hasCompleteCatalogs())
    }

    @Test("French and English differ on core UI strings")
    func frEnDiffer() {
        #expect(L10n.t(.menuSettings, language: .french) != L10n.t(.menuSettings, language: .english))
        #expect(L10n.t(.settingsGeneral, language: .french) == "Général")
        #expect(L10n.t(.settingsGeneral, language: .english) == "General")
        #expect(L10n.t(.intentEqualColumns, language: .french).contains("colonnes"))
        #expect(L10n.t(.intentEqualColumns, language: .english).contains("columns"))
    }

    @Test("language preference resolves keyboard chrome")
    func keyboardChromePerLanguage() {
        #expect(TileKitLanguage.french.keyboardChrome == .azerty)
        #expect(TileKitLanguage.english.keyboardChrome == .qwerty)
        #expect(TileKitLanguage.french.keyboardChrome.homeRow == "ZQSD")
        #expect(TileKitLanguage.english.keyboardChrome.homeRow == "WASD")
    }

    @Test("system preference follows preferred language list")
    func systemPreference() {
        #expect(AppLanguageStore.resolved(preference: .system, preferredLanguages: ["fr-FR"]) == .french)
        #expect(AppLanguageStore.resolved(preference: .system, preferredLanguages: ["en-US"]) == .english)
        #expect(AppLanguageStore.resolved(preference: .english, preferredLanguages: ["fr-FR"]) == .english)
        #expect(AppLanguageStore.resolved(preference: .french, preferredLanguages: ["en-US"]) == .french)
    }

    @Test("layout intent labels localize")
    func intentLabels() {
        let intent = LayoutIntent.equal(axis: .horizontal)
        let fr = intent.displayLabel(language: .french)
        let en = intent.displayLabel(language: .english)
        #expect(fr == "colonnes égales")
        #expect(en == "equal columns")
    }

    @Test("keybinding actions localize and inject home row")
    func keybindingActions() {
        let fr = L10n.keybindingAction("global.wheel", chrome: .azerty, language: .french)
        let en = L10n.keybindingAction("global.wheel", chrome: .qwerty, language: .english)
        #expect(fr.contains("ZQSD"))
        #expect(en.contains("WASD"))
        #expect(fr != en)
    }

    @Test("wheel legend lines localize")
    func wheelLegend() {
        let fr = WheelKeyChrome.azerty.legendLines(language: .french)
        let en = WheelKeyChrome.qwerty.legendLines(language: .english)
        #expect(fr[0].contains("ZQSD".prefix(1)) || fr[0].contains("Z"))
        #expect(en[0].contains("W"))
        #expect(fr[0].contains("Principal") || fr[0].contains("Grille"))
        #expect(en[0].contains("Main") || en[0].contains("Grid"))
    }

    @Test("keyboard dispositions map to AZERTY or QWERTY chrome")
    func keyboardDispositions() {
        #expect(KeyboardDisposition.azertyFR.homeRow == "ZQSD")
        #expect(KeyboardDisposition.azertyBE.homeRow == "ZQSD")
        #expect(KeyboardDisposition.qwertyUS.homeRow == "WASD")
        #expect(KeyboardDisposition.qwertyUK.homeRow == "WASD")
        #expect(KeyboardDisposition.qwertyCA.homeRow == "WASD")
        #expect(KeyboardDisposition.qwertz.homeRow == "WASD")
        #expect(KeyboardDisposition.offered(for: .french).contains(.azertyFR))
        #expect(KeyboardDisposition.offered(for: .french).contains(.qwertyUS))
        #expect(KeyboardDisposition.offered(for: .english).contains(.qwertyUS))
        #expect(KeyboardDisposition.offered(for: .english).contains(.azertyFR))
        #expect(KeyboardDisposition.azertyFR.previewChrome(language: .english).homeRow == "ZQSD")
        #expect(KeyboardDisposition.auto.previewChrome(language: .french).homeRow == "ZQSD")
        #expect(
            KeyboardDispositionStore.resolvedChrome(
                disposition: .azertyFR,
                language: .english,
                liveFromTIS: .qwerty
            ) == .azerty
        )
        #expect(
            KeyboardDispositionStore.resolvedChrome(
                disposition: .auto,
                language: .french,
                liveFromTIS: nil
            ) == .azerty
        )
    }
}
