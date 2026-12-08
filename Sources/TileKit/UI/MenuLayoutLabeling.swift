import Foundation

/// Human labels for layout suggestions — same wording on menu, selector, and catalog.
public enum MenuLayoutLabeling {
    public static func label(
        kind: LayoutKind,
        mainOwnerName: String?,
        fallbackRatio: Double,
        language: TileKitLanguage = AppLanguageStore.resolved(),
        config: LayoutConfig = LayoutConfig()
    ) -> String {
        label(
            intent: LayoutIntent.from(kind: kind, config: config),
            mainOwnerName: mainOwnerName,
            fallbackRatio: fallbackRatio,
            language: language
        )
    }

    public static func label(
        intent: LayoutIntent,
        mainOwnerName: String?,
        fallbackRatio: Double,
        language: TileKitLanguage = AppLanguageStore.resolved()
    ) -> String {
        switch intent.structure {
        case .main:
            let edge = intent.edge ?? .left
            let ratio = intent.ratio ?? fallbackRatio
            let edgePhrase = edgePhrase(edge, language: language)
            let ratioToken = ratioToken(ratio, language: language)
            if let mainOwnerName, !mainOwnerName.isEmpty {
                return "\(mainOwnerName) \(edgePhrase) · \(ratioToken)"
            }
            return intent.displayLabel(language: language)
        case .center:
            let ratio = intent.ratio ?? fallbackRatio
            let ratioToken = ratioToken(ratio, language: language)
            if let mainOwnerName, !mainOwnerName.isEmpty {
                let centered: String
                switch language {
                case .french: centered = "centré"
                case .spanish: centered = "centrado"
                case .portuguese: centered = "centrado"
                case .english: centered = "centered"
                }
                return "\(mainOwnerName) \(centered) · \(ratioToken)"
            }
            return intent.displayLabel(language: language)
        case .grid:
            // Quarts = true 2×2 only; do not describe 3-window half+stack packing as « Quarts ».
            if intent.columns == 2 {
                return L10n.t(.layoutQuarters, language: language)
            }
            if intent.columns == nil {
                return L10n.t(.layoutGrid, language: language)
            }
            return intent.displayLabel(language: language)
        default:
            return intent.displayLabel(language: language)
        }
    }

    private static func ratioToken(_ ratio: Double, language: TileKitLanguage) -> String {
        if abs(ratio - 0.5) < 0.02 { return L10n.t(.ratioHalf, language: language) }
        if abs(ratio - (2.0 / 3.0)) < 0.02 { return L10n.t(.ratioTwoThirds, language: language) }
        if abs(ratio - 0.6) < 0.02 { return L10n.t(.ratioThreeFifths, language: language) }
        if abs(ratio - 0.22) < 0.02 { return L10n.t(.ratioBand, language: language) }
        if abs(ratio - 0.28) < 0.02 { return L10n.t(.ratioBanner, language: language) }
        if abs(ratio - 0.78) < 0.02 { return L10n.t(.ratioWide, language: language) }
        let pct = Int((ratio * 100).rounded())
        return "\(pct) %"
    }

    private static func edgePhrase(_ edge: LayoutEdge, language: TileKitLanguage) -> String {
        switch (language, edge) {
        case (.french, .left): return "à gauche"
        case (.french, .right): return "à droite"
        case (.french, .top): return "en haut"
        case (.french, .bottom): return "en bas"
        case (.spanish, .left): return "a la izquierda"
        case (.spanish, .right): return "a la derecha"
        case (.spanish, .top): return "arriba"
        case (.spanish, .bottom): return "abajo"
        case (.portuguese, .left): return "à esquerda"
        case (.portuguese, .right): return "à direita"
        case (.portuguese, .top): return "em cima"
        case (.portuguese, .bottom): return "em baixo"
        case (.english, .left): return "on the left"
        case (.english, .right): return "on the right"
        case (.english, .top): return "on top"
        case (.english, .bottom): return "at the bottom"
        }
    }
}
