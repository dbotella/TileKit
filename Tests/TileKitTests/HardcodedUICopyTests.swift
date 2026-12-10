import Testing
@testable import TileKit

@Suite("Hardcoded UI copy → L10n")
struct HardcodedUICopyTests {
    @Test("leftover keys ship in every catalog")
    func leftoverKeysPresent() {
        let samples: [L10nKey] = [
            .saveAction, .gotIt, .suggestionsSection, .composerNewRecipe,
            .wheelCornerDragBanner, .menuDetachAndPlace, .themeProtanopia,
            .applyCouldNotLayout, .keyTokenSpace, .mainMenuNamed,
        ]
        for language in L10n.shippedLanguages {
            for key in samples {
                let value = L10n.t(key, language: language)
                #expect(!value.isEmpty)
                #expect(value != key.rawValue)
            }
        }
        #expect(L10n.hasCompleteCatalogs())
    }

    @Test("RectangleSnap labels follow language")
    func snapLabelsLocalized() {
        #expect(RectangleSnap.displayLabel(for: .leftHalf, language: .french) == "Moitié gauche")
        #expect(RectangleSnap.displayLabel(for: .leftHalf, language: .english) == "Left half")
        #expect(RectangleSnap.displayLabel(for: .leftHalf, language: .spanish) == "Mitad izquierda")
        #expect(RectangleSnap.displayLabel(for: .maximize, language: .portuguese).contains("Maximizar"))
    }

    @Test("WheelThemePreset uses L10n")
    func themePresetLocalized() {
        #expect(WheelThemePreset.system.displayName(language: .french) == L10n.t(.themeSystem, language: .french))
        #expect(WheelThemePreset.system.displayName(language: .english) == L10n.t(.themeSystem, language: .english))
        #expect(WheelThemePreset.protanopia.displayName(language: .spanish) == L10n.t(.themeProtanopia, language: .spanish))
        #expect(WheelThemePreset.system.detail(language: .english) == L10n.t(.themeSystemDetail, language: .english))
    }

    @Test("Main window lines localize")
    func mainWindowLines() {
        let empty = MainWindowPin.Resolved(window: nil, source: .zorder, spaceID: nil)
        #expect(MainWindowService.menuLine(empty, language: .french) == L10n.t(.mainMenuEmpty, language: .french))
        #expect(MainWindowService.menuLine(empty, language: .english) == L10n.t(.mainMenuEmpty, language: .english))
        #expect(MainWindowService.humanLine(empty, language: .spanish).contains("ninguna")
                || MainWindowService.humanLine(empty, language: .spanish).contains("Principal"))
    }
}
