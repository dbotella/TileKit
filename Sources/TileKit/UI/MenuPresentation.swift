import Foundation

/// Snapshot of the menu bar panel at open time — computed once, separate from `AppModel` mutation.
public struct MenuPresentation: Equatable, Sendable {
    public var desk: Desk
    public var currentWindow: CurrentWindow?
    public var candidates: [WindowInfo]
    public var paving: Paving
    public var placement: Placement

    public struct Desk: Equatable, Sendable {
        public var title: String
        public var stateLabel: String
        public var isManaged: Bool
        public var canPause: Bool
        public var windowCountLabel: String

        public init(
            title: String,
            stateLabel: String,
            isManaged: Bool,
            canPause: Bool,
            windowCountLabel: String
        ) {
            self.title = title
            self.stateLabel = stateLabel
            self.isManaged = isManaged
            self.canPause = canPause
            self.windowCountLabel = windowCountLabel
        }

        /// Managed: `Bureau 4 · BSP`. Untiled: `Desktop 5 · 3 windows` (tiling state lives under TILING).
        public var headline: String {
            if isManaged {
                return "\(title) · \(stateLabel)"
            }
            return "\(title) · \(windowCountLabel)"
        }
    }

    public struct CurrentWindow: Equatable, Sendable {
        public var id: UInt32
        public var pid: Int32
        public var ownerName: String
        public var title: String?
        public var source: MainWindowPin.Source
        public var displayName: String

        public init(
            id: UInt32,
            pid: Int32,
            ownerName: String,
            title: String?,
            source: MainWindowPin.Source,
            displayName: String
        ) {
            self.id = id
            self.pid = pid
            self.ownerName = ownerName
            self.title = title
            self.source = source
            self.displayName = displayName
        }
    }

    public struct PavingRow: Equatable, Sendable {
        public var kind: LayoutKind
        public var label: String
        public var rank: Int?

        public init(kind: LayoutKind, label: String, rank: Int? = nil) {
            self.kind = kind
            self.label = label
            self.rank = rank
        }
    }

    public struct Paving: Equatable, Sendable {
        public var current: PavingRow?
        public var untiledLabel: String?
        public var suggestions: [PavingRow]
        public var showStop: Bool

        public init(
            current: PavingRow?,
            untiledLabel: String?,
            suggestions: [PavingRow],
            showStop: Bool
        ) {
            self.current = current
            self.untiledLabel = untiledLabel
            self.suggestions = suggestions
            self.showStop = showStop
        }
    }

    public struct PlacementRow: Equatable, Sendable {
        public var action: PlacementAction
        public var label: String

        public init(action: PlacementAction, label: String) {
            self.action = action
            self.label = label
        }
    }

    public struct Placement: Equatable, Sendable {
        public var sectionTitle: String
        public var windowOwnerName: String?
        public var available: Bool
        public var currentAction: PlacementAction?
        public var currentLabel: String
        public var suggestions: [PlacementRow]
        public var deskManaged: Bool

        public init(
            sectionTitle: String,
            windowOwnerName: String?,
            available: Bool,
            currentAction: PlacementAction?,
            currentLabel: String,
            suggestions: [PlacementRow],
            deskManaged: Bool
        ) {
            self.sectionTitle = sectionTitle
            self.windowOwnerName = windowOwnerName
            self.available = available
            self.currentAction = currentAction
            self.currentLabel = currentLabel
            self.suggestions = suggestions
            self.deskManaged = deskManaged
        }
    }

    public enum DeskState: Equatable, Sendable {
        case managed(kind: LayoutKind)
        case untiled
        case daemonStopped
        case unavailable
    }

    public init(
        desk: Desk,
        currentWindow: CurrentWindow?,
        candidates: [WindowInfo],
        paving: Paving,
        placement: Placement
    ) {
        self.desk = desk
        self.currentWindow = currentWindow
        self.candidates = candidates
        self.paving = paving
        self.placement = placement
    }

    public static func build(
        deskTitle: String,
        deskState: DeskState,
        windowCount: Int,
        currentWindow: WindowInfo?,
        currentSource: MainWindowPin.Source,
        candidates: [WindowInfo],
        activeKind: LayoutKind?,
        pavingSuggestions: [LayoutKind],
        pavingLabels: [LayoutKind: String],
        workArea: LayoutRect,
        deskManaged: Bool,
        showPlacement: Bool,
        language: TileKitLanguage = AppLanguageStore.resolved()
    ) -> MenuPresentation {
        let stateLabel: String
        let isManaged: Bool
        switch deskState {
        case .managed(let kind):
            stateLabel = kind.rawValue.uppercased() == kind.rawValue
                ? kind.rawValue
                : displayKind(kind, language: language)
            isManaged = true
        case .untiled:
            stateLabel = language == .french ? "non pavé" : "untiled"
            isManaged = false
        case .daemonStopped:
            stateLabel = L10n.t(.daemonStopped, language: language)
            isManaged = false
        case .unavailable:
            stateLabel = L10n.t(.spacesUnavailable, language: language)
            isManaged = false
        }

        // Prefer a short layout name for managed desks (bsp → BSP).
        let refinedState: String = {
            if case .managed(let kind) = deskState {
                return shortKindLabel(kind, language: language)
            }
            return stateLabel
        }()

        let desk = Desk(
            title: deskTitle,
            stateLabel: refinedState,
            isManaged: isManaged,
            canPause: isManaged,
            windowCountLabel: windowCountLabel(windowCount, language: language)
        )

        let current: CurrentWindow? = currentWindow.map { window in
            let titleBit = MainWindowService.truncatedTitle(window.title)
            let display: String
            if let titleBit {
                display = "\(window.ownerName) — \(titleBit)"
            } else {
                display = window.ownerName
            }
            return CurrentWindow(
                id: window.id,
                pid: window.pid,
                ownerName: window.ownerName,
                title: window.title,
                source: currentSource,
                displayName: display
            )
        }

        let pavingCurrent: PavingRow?
        let untiledLabel: String?
        if let activeKind {
            let owner = current?.ownerName
            let fallback = pavingLabels[activeKind]
                ?? defaultPavingLabel(kind: activeKind, owner: owner, language: language)
            pavingCurrent = PavingRow(kind: activeKind, label: fallback)
            untiledLabel = nil
        } else {
            pavingCurrent = nil
            untiledLabel = L10n.t(.menuUntiled, language: language)
        }

        var suggestionKinds = pavingSuggestions.filter { $0 != activeKind }
        if suggestionKinds.count > 3 {
            suggestionKinds = Array(suggestionKinds.prefix(3))
        }
        let pavingRows: [PavingRow] = suggestionKinds.enumerated().map { index, kind in
            let label = pavingLabels[kind]
                ?? defaultPavingLabel(kind: kind, owner: current?.ownerName, language: language)
            return PavingRow(kind: kind, label: label, rank: index + 1)
        }

        let paving = Paving(
            current: pavingCurrent,
            untiledLabel: untiledLabel,
            suggestions: pavingRows,
            showStop: isManaged
        )

        let placement = buildPlacement(
            window: currentWindow,
            ownerName: current?.ownerName,
            workArea: workArea,
            deskManaged: deskManaged,
            showPlacement: showPlacement,
            language: language
        )

        return MenuPresentation(
            desk: desk,
            currentWindow: current,
            candidates: candidates,
            paving: paving,
            placement: placement
        )
    }

    private static func buildPlacement(
        window: WindowInfo?,
        ownerName: String?,
        workArea: LayoutRect,
        deskManaged: Bool,
        showPlacement: Bool,
        language: TileKitLanguage
    ) -> Placement {
        let available = showPlacement && window != nil
        let sectionTitle: String = {
            let name = ownerName ?? "—"
            if deskManaged {
                return language == .french
                    ? "Détacher et placer · \(name)"
                    : "Detach & place · \(name)"
            }
            return language == .french
                ? "Placement · \(name)"
                : "Placement · \(name)"
        }()

        guard let window, showPlacement else {
            return Placement(
                sectionTitle: sectionTitle,
                windowOwnerName: ownerName,
                available: false,
                currentAction: nil,
                currentLabel: language == .french ? "Aucune fenêtre" : "No window",
                suggestions: [],
                deskManaged: deskManaged
            )
        }

        let frame = PlacementGeometryMatch.layoutRect(from: window.frame)
        let currentAction = PlacementGeometryMatch.match(frame: frame, in: workArea)
        let baseCurrentLabel: String = {
            if let currentAction {
                return placementLabel(currentAction, language: language)
            }
            return L10n.t(.menuPlacementFree, language: language)
        }()
        let currentSuffix = L10n.t(.menuPlacementCurrentSuffix, language: language)
        let currentLabel = "\(baseCurrentLabel) · \(currentSuffix)"

        let actions = PlacementSuggestionRanker.suggestions(
            current: currentAction,
            deskManaged: deskManaged,
            limit: 4
        )
        let rows = actions.map {
            PlacementRow(action: $0, label: placementLabel($0, language: language))
        }

        return Placement(
            sectionTitle: sectionTitle,
            windowOwnerName: ownerName,
            available: available,
            currentAction: currentAction,
            currentLabel: currentLabel,
            suggestions: rows,
            deskManaged: deskManaged
        )
    }

    private static func placementLabel(
        _ action: PlacementAction,
        language: TileKitLanguage
    ) -> String {
        L10n.keybindingAction(action.catalogID, chrome: .azerty, language: language)
    }

    private static func windowCountLabel(_ count: Int, language: TileKitLanguage) -> String {
        switch count {
        case 0: return L10n.t(.windowsNone, language: language)
        case 1: return L10n.t(.windowsOne, language: language)
        default: return L10n.t(.windowsMany, count, language: language)
        }
    }

    private static func shortKindLabel(_ kind: LayoutKind, language: TileKitLanguage) -> String {
        switch kind {
        case .bsp: return "BSP"
        case .grid, .quarters: return L10n.t(.layoutQuarters, language: language)
        case .quartersRight: return L10n.t(.layoutQuartersRight, language: language)
        case .halfLeft: return L10n.t(.layoutHalfLeft, language: language)
        case .halfRight: return L10n.t(.layoutHalfRight, language: language)
        case .twoThirdsLeft: return L10n.t(.layoutTwoThirdsLeft, language: language)
        case .twoThirdsRight: return L10n.t(.layoutTwoThirdsRight, language: language)
        case .columns: return L10n.t(.layoutColumns, language: language)
        case .rows: return L10n.t(.layoutRows, language: language)
        case .monocle: return "monocle"
        case .stack: return language == .french ? "pile" : "stack"
        default:
            return displayKind(kind, language: language)
        }
    }

    private static func displayKind(_ kind: LayoutKind, language: TileKitLanguage) -> String {
        LayoutIntent.from(kind: kind, config: LayoutConfig()).displayLabel(language: language)
    }

    private static func defaultPavingLabel(
        kind: LayoutKind,
        owner: String?,
        language: TileKitLanguage
    ) -> String {
        let intent = LayoutIntent.from(kind: kind, config: LayoutConfig())
        return MenuLayoutLabeling.label(
            intent: intent,
            mainOwnerName: owner,
            fallbackRatio: 0.6,
            language: language
        )
    }
}
