import Foundation

/// Human menu labels for layout suggestions — names the main window when relevant.
public enum MenuLayoutLabeling {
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
            let pct = Int((ratio * 100).rounded())
            let edgePhrase = edgePhrase(edge, language: language)
            if let mainOwnerName, !mainOwnerName.isEmpty {
                return "\(mainOwnerName) \(edgePhrase) · \(pct) %"
            }
            return intent.displayLabel(language: language)
        case .center:
            let ratio = intent.ratio ?? fallbackRatio
            let pct = Int((ratio * 100).rounded())
            if let mainOwnerName, !mainOwnerName.isEmpty {
                let centered = language == .french ? "centré" : "centered"
                return "\(mainOwnerName) \(centered) · \(pct) %"
            }
            return intent.displayLabel(language: language)
        case .grid:
            if intent.columns == 2 || intent.columns == nil {
                return language == .french ? "Quarts" : "Quarters"
            }
            return intent.displayLabel(language: language)
        default:
            return intent.displayLabel(language: language)
        }
    }

    private static func edgePhrase(_ edge: LayoutEdge, language: TileKitLanguage) -> String {
        switch (language, edge) {
        case (.french, .left): return "à gauche"
        case (.french, .right): return "à droite"
        case (.french, .top): return "en haut"
        case (.french, .bottom): return "en bas"
        case (.english, .left): return "on the left"
        case (.english, .right): return "on the right"
        case (.english, .top): return "on top"
        case (.english, .bottom): return "at the bottom"
        }
    }
}
