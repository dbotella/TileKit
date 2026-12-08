import Testing
@testable import TileKit

@Suite("L10n FR / EN / ES / PT")
struct L10nTests {
    @Test("shipped catalogs define every L10nKey")
    func completeCatalogs() {
        #expect(L10n.hasCompleteCatalogs())
        #expect(L10n.missingKeys().isEmpty)
        #expect(L10n.shippedLanguages == [.french, .english, .spanish, .portuguese])
    }

    @Test("French and English differ on core UI strings")
    func frEnDiffer() {
        #expect(L10n.t(.menuSettings, language: .french) != L10n.t(.menuSettings, language: .english))
        #expect(L10n.t(.settingsGeneral, language: .french) == "Général")
        #expect(L10n.t(.settingsGeneral, language: .english) == "General")
        #expect(L10n.t(.intentEqualColumns, language: .french).contains("colonnes"))
        #expect(L10n.t(.intentEqualColumns, language: .english).contains("columns"))
        #expect(L10n.t(.noRecipes, language: .french).contains("recette"))
        #expect(L10n.t(.noRecipes, language: .english).contains("recipe") || L10n.t(.noRecipes, language: .english).contains("saved"))
    }

    @Test("Spanish and Portuguese catalogs are distinct from English")
    func esPtDifferFromEnglish() {
        #expect(L10n.t(.settingsGeneral, language: .spanish) == "General")
        #expect(L10n.t(.settingsGeneral, language: .portuguese) == "Geral")
        #expect(L10n.t(.menuSettings, language: .spanish) != L10n.t(.menuSettings, language: .english))
        #expect(L10n.t(.menuSettings, language: .portuguese) != L10n.t(.menuSettings, language: .english))
        #expect(L10n.t(.intentEqualColumns, language: .spanish).contains("columnas"))
        #expect(L10n.t(.intentEqualColumns, language: .portuguese).contains("colunas"))
        #expect(L10n.t(.noRecipes, language: .spanish).contains("recetas"))
        #expect(L10n.t(.noRecipes, language: .portuguese).contains("receita"))
        #expect(AppLanguagePreference.choosable.contains(.spanish))
        #expect(AppLanguagePreference.choosable.contains(.portuguese))
    }

    @Test("system preference resolves ES / PT")
    func spanishPortugueseSystem() {
        #expect(AppLanguageStore.resolved(preference: .system, preferredLanguages: ["es-ES"]) == .spanish)
        #expect(AppLanguageStore.resolved(preference: .system, preferredLanguages: ["pt-BR"]) == .portuguese)
        #expect(AppLanguageStore.resolved(preference: .spanish, preferredLanguages: ["en-US"]) == .spanish)
        #expect(TileKitLanguage.spanish.bcp47 == "es")
        #expect(TileKitLanguage.portuguese.bcp47 == "pt")
        #expect(TileKitLanguage.spanish.keyboardChrome == .qwerty)
        #expect(TileKitLanguage.portuguese.keyboardChrome == .qwerty)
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
        #expect(intent.displayLabel(language: .spanish) == "columnas iguales")
        #expect(intent.displayLabel(language: .portuguese) == "colunas iguais")
    }

    @Test("keybinding actions localize and inject home row")
    func keybindingActions() {
        let fr = L10n.keybindingAction("global.wheel", chrome: .azerty, language: .french)
        let en = L10n.keybindingAction("global.wheel", chrome: .qwerty, language: .english)
        let es = L10n.keybindingAction("global.wheel", chrome: .qwerty, language: .spanish)
        let pt = L10n.keybindingAction("global.wheel", chrome: .qwerty, language: .portuguese)
        #expect(fr.contains("ZQSD"))
        #expect(en.contains("WASD"))
        #expect(es.contains("WASD"))
        #expect(es.contains("rueda") || es.contains("mosaico"))
        #expect(pt.contains("roda") || pt.contains("mosaico"))
        #expect(fr != en)
        #expect(es != en)
    }

    @Test("wheel legend lines localize")
    func wheelLegend() {
        let fr = WheelKeyChrome.azerty.legendLines(language: .french)
        let en = WheelKeyChrome.qwerty.legendLines(language: .english)
        let es = WheelKeyChrome.qwerty.legendLines(language: .spanish)
        #expect(fr[0].contains("ZQSD".prefix(1)) || fr[0].contains("Z"))
        #expect(en[0].contains("W"))
        #expect(fr[0].contains("Principal") || fr[0].contains("Grille"))
        #expect(en[0].contains("Main") || en[0].contains("Grid"))
        #expect(es[0].contains("Principal") || es[0].contains("Cuadrícula"))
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
        #expect(KeyboardDisposition.offered(for: .spanish).first == .auto)
        #expect(KeyboardDisposition.offered(for: .portuguese).contains(.qwertyUS))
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
