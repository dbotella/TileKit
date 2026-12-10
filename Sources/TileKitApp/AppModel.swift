import AppKit
import Foundation
import Observation
import TileKit

enum DeskChromeState: Equatable {
    case daemonStopped
    case unmanaged
    case managed(LayoutKind, policy: String)
    case unavailable
}

@MainActor
@Observable
final class AppModel {
    var status: DaemonStatusReport = ServiceController.status()
    var lastMessage: String = ""
    var lastError: String = ""
    var isBusy = false
    var operationState = OperationState()
    var gap: Double = UserDefaults.standard.object(forKey: "layoutGap") as? Double ?? 8
    var ratio: Double = UserDefaults.standard.object(forKey: "layoutRatio") as? Double ?? 0.6
    var mainSidePreference: MainSidePreference = MainSidePreference.current()
    var previewWindowCount: Int = 0
    var currentSpaceIDs: [UInt64] = []
    var workArea: LayoutRect = LayoutRect(x: 0, y: 0, width: 1440, height: 900)
    var minimumSizes: [LayoutSize] = []
    var focusedKind: LayoutKind?
    var hotkeyStatus: String = "⌃⌥T"
    /// Secure Event Input active (Ghostty / password fields) — holds/tap mute, Carbon snaps may live.
    var secureInputActive: Bool = false
    /// Catalog IDs whose Carbon registration failed (e.g. conflict with Rectangle).
    var carbonBindingFailures: [(id: String, status: OSStatus)] = []
    var spaceNames = SpaceIdentityStore.loadOrEmpty()
    var spaceConfigs = SpaceConfigStore.loadOrEmpty()
    /// Preferred primary-pane app owner for this Space (nil = frontmost).
    var mainApp: String? = nil
    /// Eligible owner names on the current Space (for the Main picker).
    var eligibleOwnerNames: [String] = []
    var canUndo = false
    var undoLabel: String = L10n.t(.menuUndo)
    var menuBarIcon: NSImage = MenuBarGlyphRenderer.image(state: .unmanaged, windowCount: 0)
    var spaceLabelIndex: Int? = nil
    /// Rectangle-style green button → maximize (opt-in; default off).
    var greenButtonMaximizeEnabled: Bool = UserDefaults.standard.bool(forKey: "greenButtonMaximizeOptIn")
    /// Bumps when a placement toggle changes so SwiftUI refreshes.
    var placementBindingsEpoch: Int = 0
    /// Frontmost eligible window captured when the menu panel opens (avoid targeting TileKit).
    var placementTargetWindowID: UInt32?
    var placementTargetPID: Int32?
    var placementTargetAvailable: Bool = false
    var showPlacementInMenu: Bool = PlacementBindingStore.showInMenu()
    var showUsageOnboarding: Bool = false
    var usageConfirmManagedCount: Int = 0
    var pendingUsagePreset: UsagePreset?
    var wheelThemeSettings: WheelThemeSettings = {
        let settings = WheelThemeStore.load()
        AppChromeStore.apply(settings: settings)
        return settings
    }()
    /// UI language (FR / EN) — drives copy and keyboard-disposition fallback.
    var languagePreference: AppLanguagePreference = AppLanguageStore.load()
    /// Wheel key labels: Auto / AZERTY / QWERTY / QWERTZ variants.
    var keyboardDisposition: KeyboardDisposition = KeyboardDispositionStore.load()
    /// Competing window managers currently running (doctor-style).
    var competingWindowManagers: [String] = []
    /// Kill switch for CGEvent taps / Carbon hotkey (0.16).
    var inputInterceptionSuspended: Bool = InputInterceptionSettings.isSuspended
    /// Global automation enable (wheels / Carbon / green button). Menu stays reachable.
    var masterEnabled: Bool = MasterEnableSettings.isEnabled()
    /// Menu-bar accessory visibility (`MenuBarExtra(isInserted:)`).
    var menuBarIconVisible: Bool = MenuBarVisibilitySettings.isVisible()
    /// Epoch bump when ignored-apps set changes (menu checkmarks).
    var ignoredAppsEpoch: Int = 0
    var deskRecipes = DeskRecipeStore.loadOrEmpty()
    var showDiscoverySheet = false
    var showWorkspaceComposer = false
    var showDeskFill = false
    var deskFill: DeskFillSession?
    var composerEditingRecipeID: UUID?
    /// HotkeyClash-style panel text scale (⌘+ / ⌘−), 1.0…1.5.
    var panelTextScale: Double = PanelTextSize.clamped(
        UserDefaults.standard.object(forKey: PanelTextSize.defaultsKey) as? Double ?? 1.0
    )
    /// Brief undo affordance after apply (idea 7).
    var undoToastVisible = false
    @ObservationIgnored private var undoToastTask: Task<Void, Never>?
    /// Live Accessibility (AX) trust — required to move windows / run the wheel.
    var accessibilityTrusted = false
    /// Eligible windows on the current Space (for composer assignment).
    var eligibleWindows: [WindowInfo] = []
    /// Opt-in launch at login (`SMAppService`) — never auto-enabled.
    var launchAtLogin = LaunchAtLoginController()

    @ObservationIgnored private var lastRefreshAt: Date = .distantPast
    @ObservationIgnored private var refreshInFlight = false
    @ObservationIgnored private var spaceObserver: NSObjectProtocol?
    @ObservationIgnored private var frontmostObserver: NSObjectProtocol?
    @ObservationIgnored private var spaceRefreshTask: Task<Void, Never>?
    @ObservationIgnored private var cachedThumbnails: [LayoutKind: LayoutThumbnail] = [:]
    @ObservationIgnored private let operations = OperationCoordinator(timeoutSeconds: 8)
    @ObservationIgnored private var inFlightTask: Task<Void, Never>?
    @ObservationIgnored private var accessibilityPollTask: Task<Void, Never>?
    @ObservationIgnored private var loadedConfigSpaceID: UInt64?
    /// Frontmost app before the selector stole focus — used as main fallback.
    @ObservationIgnored private var rememberedFrontmostPID: Int32?
    private let refreshInterval: TimeInterval = 0.75
    private static let greenButtonKey = "greenButtonMaximizeOptIn"
    private static let gapKey = "layoutGap"
    private static let ratioKey = "layoutRatio"
    private static let discoveryKey = "tilekitDidShowDiscovery_0_10"

    // MARK: - Usage preset (derived display)

    var derivedUsagePreset: UsagePreset {
        _ = placementBindingsEpoch
        return UsagePresetStore.derivedPreset()
    }

    var placeMenuStyle: PlaceMenuStyle {
        _ = placementBindingsEpoch
        return UsagePresetStore.placeMenuStyle()
    }

    var showPaveMenu: Bool {
        _ = placementBindingsEpoch
        return UsagePresetStore.showPaveMenu()
    }

    var showChangeSuggestions: Bool {
        _ = placementBindingsEpoch
        return UsagePresetStore.showChangeSuggestions()
    }

    var showDesksSection: Bool {
        _ = placementBindingsEpoch
        return UsagePresetStore.showDesksSection()
    }

    var showVerdictHeader: Bool {
        _ = placementBindingsEpoch
        return UsagePresetStore.showVerdictHeader()
    }

    var menuBarIconReflectsLayout: Bool {
        _ = placementBindingsEpoch
        return UsagePresetStore.menuBarIconReflectsLayout()
    }

    var daemonWantedByUsage: Bool {
        _ = placementBindingsEpoch
        return UsagePresetStore.daemonWanted()
    }

    var managedSpaceCount: Int {
        status.managedSpaces.filter {
            let p = $0.policy.lowercased()
            return p != "unmanaged" && p != "off" && !p.isEmpty
        }.count
    }

    /// Active layout from **daemon managed Spaces only** — never from UI focus.
    var activeManaged: ManagedSpaceDTO? {
        status.managedSpaces.first { currentSpaceIDs.contains($0.spaceID) }
    }

    var activeKind: LayoutKind? {
        guard let layout = activeManaged?.layout else { return nil }
        return LayoutKind(rawValue: layout)
    }

    var activePolicy: String {
        activeManaged?.policy ?? "unmanaged"
    }

    var primarySpaceID: UInt64? { currentSpaceIDs.first }

    var deskTitle: String {
        spaceNames.displayTitle(spaceID: primarySpaceID, fallbackIndex: spaceLabelIndex)
    }

    var deskChrome: DeskChromeState {
        if !status.running { return .daemonStopped }
        if status.spaceCapability == "unsupported" { return .unavailable }
        if let kind = activeKind {
            return .managed(kind, policy: activePolicy)
        }
        return .unmanaged
    }

    var resolvedMainEdge: LayoutEdge {
        mainSidePreference.resolvedEdge(aspectWidthOverHeight: workAreaAspect)
    }

    var advisorContext: AdvisorContext {
        AdvisorContext(
            windowCount: previewWindowCount,
            workArea: workArea,
            minimumSizes: minimumSizes,
            activeKind: activeKind,
            config: LayoutConfig(gap: gap, padding: .zero, mainRatio: ratio),
            preferredMainEdge: resolvedMainEdge,
            mainOwnerName: mainWindowStatus.window?.ownerName
        )
    }

    var suggestedIntents: [LayoutIntentSuggestion] {
        LayoutAdvisor.suggestedIntents(context: advisorContext)
    }

    var suggestedKinds: [LayoutKind] {
        suggestedIntents.map(\.kind)
    }

    func intentLabel(for kind: LayoutKind) -> String {
        menuLayoutLabel(for: kind)
    }

    /// Shared label for menu, selector suggestions, and catalog tiles.
    func menuLayoutLabel(for kind: LayoutKind) -> String {
        let intent = suggestedIntents.first(where: { $0.kind == kind })?.intent
            ?? LayoutIntent.from(kind: kind, config: advisorContext.config)
        return MenuLayoutLabeling.label(
            intent: intent,
            mainOwnerName: mainWindowStatus.window?.ownerName,
            fallbackRatio: ratio
        )
    }

    func setMainSidePreference(_ preference: MainSidePreference) {
        MainSidePreference.set(preference)
        mainSidePreference = preference
        lastMessage = L10n.t(.mainSidePreference) + " · " + preference.displayName()
    }

    /// Owner name captured for Place window (before the menu stole focus).
    var placementTargetOwnerName: String? {
        guard let id = placementTargetWindowID else { return nil }
        if let match = eligibleWindows.first(where: { $0.id == id }) {
            return match.ownerName
        }
        return WindowDiscovery.discover().windows.first(where: { $0.id == id })?.ownerName
    }

    /// Single-pass menu snapshot: desk + current window + paving + placement.
    func menuPresentation() -> MenuPresentation {
        let status = mainWindowStatus
        let deskState: MenuPresentation.DeskState = {
            switch deskChrome {
            case .managed(let kind, _): return .managed(kind: kind)
            case .unmanaged: return .untiled
            case .daemonStopped: return .daemonStopped
            case .unavailable: return .unavailable
            }
        }()
        let suggestionKinds = Array(suggestedKinds.prefix(4))
        var labels: [LayoutKind: String] = [:]
        for kind in suggestionKinds {
            labels[kind] = Self.capitalizedSentence(menuLayoutLabel(for: kind))
        }
        if let active = activeKind {
            labels[active] = pavingCurrentMenuLabel(for: active)
        }
        return MenuPresentation.build(
            deskTitle: deskTitle,
            deskState: deskState,
            windowCount: previewWindowCount,
            currentWindow: status.window,
            currentSource: status.resolved.source,
            candidates: status.candidates,
            activeKind: activeKind,
            pavingSuggestions: suggestionKinds,
            pavingLabels: labels,
            workArea: workArea,
            deskManaged: isPlacementDeskManaged,
            showPlacement: placeMenuStyle != .hidden,
            language: AppLanguageStore.resolved()
        )
    }

    /// Keep placement target identical to the resolved current window (menu / wheel / selector).
    func syncPlacementTargetToCurrentWindow() {
        let status = mainWindowStatus
        if let window = status.window {
            placementTargetWindowID = window.id
            placementTargetPID = window.pid
            placementTargetAvailable = true
            return
        }
        capturePlacementTarget()
    }

    private func pavingCurrentMenuLabel(for kind: LayoutKind) -> String {
        let base = shortPavingKindLabel(kind)
        guard let owner = mainWindowStatus.window?.ownerName, !owner.isEmpty else {
            return Self.capitalizedSentence(base)
        }
        let suffix = L10n.t(.menuPavingMainSuffix, owner)
        return Self.capitalizedSentence("\(base) · \(suffix)")
    }

    private static func capitalizedSentence(_ value: String) -> String {
        guard let first = value.first else { return value }
        return first.uppercased() + value.dropFirst()
    }

    private func shortPavingKindLabel(_ kind: LayoutKind) -> String {
        switch kind {
        case .bsp: return "BSP"
        case .grid, .quarters: return L10n.t(.layoutQuarters)
        case .quartersRight: return L10n.t(.layoutQuartersRight)
        case .halfLeft: return L10n.t(.layoutHalfLeft)
        case .halfRight: return L10n.t(.layoutHalfRight)
        case .twoThirdsLeft: return L10n.t(.layoutTwoThirdsLeft)
        case .twoThirdsRight: return L10n.t(.layoutTwoThirdsRight)
        case .columns: return L10n.t(.layoutColumns)
        case .rows: return L10n.t(.layoutRows)
        case .monocle: return L10n.t(.layoutMonocle)
        case .stack: return L10n.t(.layoutStack)
        default:
            return intentLabel(for: kind)
        }
    }

    var focusedIntent: LayoutIntent? {
        guard let focusedKind else { return nil }
        return LayoutIntent.from(kind: focusedKind, config: advisorContext.config)
    }

    /// Cycle main/center proportion (Rectangle-style). Updates focus to the matching alias.
    func cycleFocusedRatio() {
        guard let focusedKind else { return }
        var intent = LayoutIntent.from(kind: focusedKind, config: advisorContext.config)
        guard intent.structure == .main || intent.structure == .center else {
            lastMessage = L10n.t(.ratioCycleMainCenterOnly)
            return
        }
        intent = LayoutIntent.cycleRatio(intent)
        if let nextRatio = intent.ratio {
            // Keep slider in sync when the alias still uses config.mainRatio.
            ratio = nextRatio
            UserDefaults.standard.set(nextRatio, forKey: Self.ratioKey)
            cachedThumbnails.removeAll()
        }
        let alias = intent.resolveAlias(config: advisorContext.config)
        self.focusedKind = alias
        lastMessage = intent.displayLabel
        lastError = ""
    }

    func applyIntent(_ intent: LayoutIntent) {
        let kind = intent.resolveAlias(config: advisorContext.config)
        if let r = intent.ratio, intent.structure == .main || intent.structure == .center {
            ratio = r
            UserDefaults.standard.set(r, forKey: Self.ratioKey)
            cachedThumbnails.removeAll()
        }
        if let app = intent.mainApp {
            mainApp = app
        }
        focusedKind = kind
        Task { _ = await applyAsync(kind) }
    }

    /// Keyboard / wheel: principal pane on this edge (uses current ratio slider).
    /// ⌥←→ from the preferred side flips to the opposite edge for this focus.
    func focusMain(edge: LayoutEdge) {
        let intent = LayoutIntent.forArrow(edge, ratio: ratio)
        focusedKind = intent.resolveAlias(config: advisorContext.config)
        lastMessage = MenuLayoutLabeling.label(
            intent: intent,
            mainOwnerName: mainWindowStatus.window?.ownerName,
            fallbackRatio: ratio
        )
    }

    /// ⌥←→: flip relative to the current focused main edge, else flip the preference.
    func flipFocusedMainEdge() {
        let current = focusedIntent?.edge ?? resolvedMainEdge
        focusMain(edge: MainSideCatalog.flipped(current))
    }

    func presentDiscoveryIfNeeded() {
        if UsagePresetStore.needsOnboarding() {
            showUsageOnboarding = true
            UsageOnboardingController.shared.show(model: self)
            return
        }
        guard !UserDefaults.standard.bool(forKey: Self.discoveryKey) else { return }
        UserDefaults.standard.set(true, forKey: Self.discoveryKey)
        showDiscoverySheet = true
        lastMessage = L10n.t(.discoveryToast)
    }

    /// Apply a choosable usage preset. Returns false if managed Spaces need confirmation first.
    @discardableResult
    func requestUsagePreset(_ preset: UsagePreset, confirmDisableManaged: Bool = false) -> Bool {
        guard UsagePreset.choosable.contains(preset) else { return true }
        if !preset.snapshot.daemonWanted {
            let count = managedSpaceCount
            if count > 0, !confirmDisableManaged {
                pendingUsagePreset = preset
                usageConfirmManagedCount = count
                return false
            }
            if count > 0 {
                off(all: true)
            }
        }
        pendingUsagePreset = nil
        usageConfirmManagedCount = 0
        if !UsagePresetStore.onboardingCompleted() {
            UsagePresetStore.completeOnboarding(with: preset)
        } else {
            UsagePresetStore.apply(preset)
        }
        showUsageOnboarding = false
        reloadUsagePresentation()
        syncRuntimeToUsage()
        lastMessage = usagePresetMessage(preset)
        return true
    }

    func confirmPendingUsagePreset() {
        guard let pending = pendingUsagePreset else { return }
        _ = requestUsagePreset(pending, confirmDisableManaged: true)
    }

    func cancelPendingUsagePreset() {
        pendingUsagePreset = nil
        usageConfirmManagedCount = 0
    }

    func reloadUsagePresentation() {
        showPlacementInMenu = PlacementBindingStore.showInMenu()
        placementBindingsEpoch &+= 1
        syncChordContextFromSettings()
        _ = HotkeyMonitor.shared.start()
        refreshCarbonBindingStatuses()
        refreshHotkeyStatusChip()
        updateMenuBarIcon()
    }

    func syncRuntimeToUsage() {
        if daemonWantedByUsage {
            ensureDaemon()
        } else {
            stopDaemon()
        }
        // Keep the event tap when a wheel or edge-snap needs it.
        let needTap =
            WheelHoldSettings.isEnabled()
            || PlacementWheelHoldSettings.isEnabled()
            || EdgeSnapSettings.isEnabled()
            || EdgeSnapSettings.isCornerDwellEnabled()
        if needTap, !inputInterceptionSuspended, masterEnabled {
            if !ModifierHoldMonitor.shared.isEnabled {
                LayoutWheelController.shared.startMonitor()
            }
        } else {
            LayoutWheelController.shared.endWithoutApply()
            PlacementWheelController.shared.endWithoutApply()
        }
        syncChordContextFromSettings()
        refreshHotkeyStatusChip()
        refresh(force: true)
    }

    var rectangleShortcutConflict: Bool {
        competingWindowManagers.contains {
            $0.localizedCaseInsensitiveContains("Rectangle")
        }
    }

    var edgeSnapEnabled: Bool {
        _ = placementBindingsEpoch
        return EdgeSnapSettings.isEnabled()
    }

    var cornerDwellEnabled: Bool {
        _ = placementBindingsEpoch
        return EdgeSnapSettings.isCornerDwellEnabled()
    }

    func setEdgeSnapEnabled(_ enabled: Bool) {
        EdgeSnapSettings.setEnabled(enabled)
        placementBindingsEpoch &+= 1
        if enabled, !inputInterceptionSuspended, masterEnabled {
            if !ModifierHoldMonitor.shared.isEnabled {
                LayoutWheelController.shared.startMonitor()
            }
        }
        lastMessage = enabled
            ? L10n.t(.edgeSnapToggle)
            : "\(L10n.t(.edgeSnapToggle)) · off"
    }

    func setCornerDwellEnabled(_ enabled: Bool) {
        EdgeSnapSettings.setCornerDwellEnabled(enabled)
        placementBindingsEpoch &+= 1
        if enabled, !inputInterceptionSuspended, masterEnabled {
            if !ModifierHoldMonitor.shared.isEnabled {
                LayoutWheelController.shared.startMonitor()
            }
        }
        lastMessage = enabled
            ? L10n.t(.cornerDwellToggle)
            : "\(L10n.t(.cornerDwellToggle)) · off"
    }

    var wheelHoldEnabled: Bool {
        _ = placementBindingsEpoch
        return WheelHoldSettings.isEnabled()
    }

    var wheelAimWithMouseEnabled: Bool {
        _ = placementBindingsEpoch
        return WheelPointerSettings.aimWithMouseEnabled()
    }

    var wheelExpertFlickEnabled: Bool {
        _ = placementBindingsEpoch
        return WheelPointerSettings.expertFlickEnabled()
    }

    var placementWheelHoldEnabled: Bool {
        _ = placementBindingsEpoch
        return PlacementWheelHoldSettings.isEnabled()
    }

    func setWheelHoldEnabled(_ enabled: Bool) {
        WheelHoldSettings.setEnabled(enabled)
        placementBindingsEpoch &+= 1
        if enabled, !inputInterceptionSuspended {
            if !ModifierHoldMonitor.shared.isEnabled {
                LayoutWheelController.shared.startMonitor()
            }
        } else {
            LayoutWheelController.shared.endWithoutApply()
        }
        syncChordContextFromSettings()
        refreshHotkeyStatusChip()
        lastMessage = enabled
            ? L10n.t(.wheelHoldToggle)
            : "\(L10n.t(.wheelHoldToggle)) · off"
    }

    func setPlacementWheelHoldEnabled(_ enabled: Bool) {
        PlacementWheelHoldSettings.setEnabled(enabled)
        placementBindingsEpoch &+= 1
        if enabled, !inputInterceptionSuspended {
            if !ModifierHoldMonitor.shared.isEnabled {
                LayoutWheelController.shared.startMonitor()
            }
        } else {
            PlacementWheelController.shared.endWithoutApply()
        }
        syncChordContextFromSettings()
        refreshHotkeyStatusChip()
        lastMessage = enabled
            ? L10n.t(.placementWheelHoldToggle)
            : "\(L10n.t(.placementWheelHoldToggle)) · off"
    }

    func setWheelAimWithMouseEnabled(_ enabled: Bool) {
        WheelPointerSettings.setAimWithMouseEnabled(enabled)
        placementBindingsEpoch &+= 1
        lastMessage = enabled
            ? L10n.t(.wheelAimWithMouseToggle)
            : "\(L10n.t(.wheelAimWithMouseToggle)) · off"
    }

    func setWheelExpertFlickEnabled(_ enabled: Bool) {
        WheelPointerSettings.setExpertFlickEnabled(enabled)
        placementBindingsEpoch &+= 1
        lastMessage = enabled
            ? L10n.t(.wheelExpertFlickToggle)
            : "\(L10n.t(.wheelExpertFlickToggle)) · off"
    }

    var wheelSideDistinctionEnabled: Bool {
        _ = placementBindingsEpoch
        return WheelSideDistinctionSettings.isEnabled()
    }

    func setWheelSideDistinctionEnabled(_ enabled: Bool) {
        WheelSideDistinctionSettings.setEnabled(enabled)
        placementBindingsEpoch &+= 1
        syncChordContextFromSettings()
        lastMessage = enabled
            ? L10n.t(.wheelSideDistinctionToggle)
            : "\(L10n.t(.wheelSideDistinctionToggle)) · off"
    }

    /// Push live Settings into the tap-thread ChordFSM context (ADR 028).
    func syncChordContextFromSettings() {
        ModifierHoldMonitor.shared.reloadContextFromSettings(
            accessibilityTrusted: accessibilityTrusted
        )
    }

    func refreshHotkeyStatusChip() {
        refreshSecureInput()
        guard masterEnabled else {
            hotkeyStatus = L10n.t(.menuDisabledShort)
            return
        }
        guard !inputInterceptionSuspended else {
            hotkeyStatus = L10n.t(.hotkeyStatusSuspended)
            return
        }
        guard ModifierHoldMonitor.shared.isEnabled else {
            hotkeyStatus = "⌃⌥T"
            return
        }
        let tiling = WheelHoldSettings.isEnabled()
        let placement = PlacementWheelHoldSettings.isEnabled()
        var base: String
        switch (tiling, placement) {
        case (true, true):
            base = L10n.t(.hotkeyChipBoth)
        case (true, false):
            base = L10n.t(.hotkeyChipHold)
        case (false, true):
            base = L10n.t(.hotkeyChipPlace)
        case (false, false):
            base = "⌃⌥T"
        }
        if secureInputActive {
            base += L10n.t(.secureInputSuffix)
        }
        if !carbonBindingFailures.isEmpty {
            base += L10n.t(.hotkeyConflictSuffix, carbonBindingFailures.count)
        }
        hotkeyStatus = base
    }

    func refreshSecureInput() {
        secureInputActive = SecureInputProbe.isEnabled()
    }

    func refreshCarbonBindingStatuses() {
        carbonBindingFailures = CarbonHotKeyCenter.shared.failedBindings().map {
            (id: $0.0, status: $0.1)
        }
    }

    private func usagePresetMessage(_ preset: UsagePreset) -> String {
        switch preset {
        case .placement: return L10n.t(.usageAppliedPlacement)
        case .paving: return L10n.t(.usageAppliedPaving)
        case .both: return L10n.t(.usageAppliedBoth)
        case .custom: return L10n.t(.usageAppliedCustom)
        }
    }

    func dismissDiscovery() {
        showDiscoverySheet = false
    }

    func reloadDeskRecipes() {
        deskRecipes = DeskRecipeStore.loadOrEmpty()
    }

    var composerAppCatalog: [RunningAppIdentity] {
        RunningAppCatalog.identities(from: eligibleWindows)
    }

    func openWorkspaceComposer(recipeID: UUID? = nil) {
        composerEditingRecipeID = recipeID
        showWorkspaceComposer = true
    }

    func increaseTextScale() {
        panelTextScale = PanelTextSize.increased(from: panelTextScale)
        UserDefaults.standard.set(panelTextScale, forKey: PanelTextSize.defaultsKey)
        lastMessage = L10n.t(.textScaleToast, panelTextScale)
    }

    func decreaseTextScale() {
        panelTextScale = PanelTextSize.decreased(from: panelTextScale)
        UserDefaults.standard.set(panelTextScale, forKey: PanelTextSize.defaultsKey)
        lastMessage = L10n.t(.textScaleToast, panelTextScale)
    }

    func setPanelTextScale(_ value: Double) {
        panelTextScale = PanelTextSize.clamped(value)
        UserDefaults.standard.set(panelTextScale, forKey: PanelTextSize.defaultsKey)
        lastMessage = L10n.t(.textScaleToast, panelTextScale)
    }

    /// Snap Assist–lite: fill each cell among open windows, then apply + optional save.
    func startDeskFill(kind: LayoutKind? = nil) {
        refreshSync(force: true)
        let resolved = kind ?? focusedKind ?? activeKind ?? .columns
        let candidates = RunningAppCatalog.candidates(from: eligibleWindows)
        guard !candidates.isEmpty else {
            lastError = L10n.t(.noWindowToPlace)
            return
        }
        let cells = max(2, min(candidates.count, 6))
        deskFill = DeskFillSession(kind: resolved, cellCount: cells, pool: candidates)
        showDeskFill = true
        lastMessage = L10n.t(.fillCellsMessage, cells, resolved.displayName)
        lastError = ""
        refreshPointerChips()
    }

    func dismissDeskFill() {
        showDeskFill = false
        deskFill = nil
        PointerChipOverlayController.shared.hide()
    }

    func refreshPointerChips() {
        guard let fill = deskFill, showDeskFill else {
            PointerChipOverlayController.shared.hide()
            return
        }
        PointerChipOverlayController.shared.show(
            candidates: fill.remaining,
            around: NSEvent.mouseLocation
        )
    }

    func applyDeskFill(saveAs name: String?) async {
        guard var fill = deskFill else { return }
        // Allow partial fill: only assigned cells move.
        let framesList = DeskRecipeAssigner.cellFrames(
            kind: fill.kind,
            cellCount: fill.cellCount,
            workArea: workArea,
            config: LayoutConfig(gap: gap, padding: .zero, mainRatio: ratio)
        )
        var frames: [UInt32: LayoutRect] = [:]
        for (index, frame) in framesList.enumerated() {
            if let id = fill.assignment(for: index) {
                frames[id] = frame
            }
        }
        guard !frames.isEmpty else {
            lastError = L10n.t(.assignAtLeastOneWindow)
            return
        }
        do {
            try await operations.begin(label: "fill \(fill.kind.rawValue)")
            await publishOperationState()
            await operations.mark(.applying)
            await publishOperationState()
            let report = try ApplyService.applyExplicitFrames(
                kind: fill.kind,
                frames: frames,
                config: LayoutConfig(gap: gap, padding: .zero, mainRatio: ratio)
            )
            if report.rolledBack {
                await operations.finishFailed(detail: report.detail ?? "rolled back")
                lastError = UserFacingCopy.applyFailure(report.detail ?? L10n.t(.fillFailed))
            } else {
                await operations.finishSucceeded()
                focusedKind = fill.kind
                lastMessage = L10n.t(.deskFilled, frames.count)
                lastError = ""
                presentUndoToast()
                if let name, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    let slots: [DeskRecipeSlot] = (0..<fill.cellCount).compactMap { index in
                        guard let id = fill.assignment(for: index),
                              let cand = fill.pool.first(where: { $0.windowID == id })
                        else { return nil }
                        return DeskRecipeSlot(
                            cellIndex: index,
                            ownerName: cand.ownerName,
                            bundleID: cand.bundleID,
                            zone: index == 0 ? "main" : "cell-\(index)"
                        )
                    }
                    let recipe = DeskRecipe(
                        name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                        layout: fill.kind.rawValue,
                        mainApp: mainApp,
                        gap: gap,
                        ratio: ratio,
                        spaceID: primarySpaceID,
                        slots: slots
                    )
                    saveComposerRecipe(recipe)
                }
                dismissDeskFill()
                refresh(force: true)
                return
            }
            await publishOperationState()
        } catch {
            await operations.finishFailed(detail: "\(error)")
            await publishOperationState()
            lastError = "\(error)"
        }
        _ = fill
    }

    func presentUndoToast() {
        undoToastTask?.cancel()
        undoToastVisible = canUndo
        undoToastTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            undoToastVisible = false
        }
    }

    /// Snapshot the current Space into a named, recallable desk recipe.
    func saveDeskRecipe(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            lastError = L10n.t(.recipeNameRequired)
            return
        }
        let layout = activeKind?.rawValue
            ?? focusedKind?.rawValue
            ?? preferredLayoutName
            ?? "main-left"
        let catalog = composerAppCatalog
        let slots: [DeskRecipeSlot] = eligibleOwnerNames.enumerated().map { index, owner in
            DeskRecipeSlot(
                cellIndex: index,
                ownerName: owner,
                bundleID: catalog.first(where: { $0.name == owner })?.bundleID,
                zone: index == 0 ? "main" : "cell-\(index)"
            )
        }
        let recipe = DeskRecipe(
            name: trimmed,
            layout: layout,
            mainApp: mainApp,
            mainBundleID: catalog.first(where: { $0.name == mainApp })?.bundleID,
            gap: gap,
            ratio: ratio,
            spaceID: primarySpaceID,
            slots: slots
        )
        saveComposerRecipe(recipe)
    }

    func saveComposerRecipe(_ recipe: DeskRecipe) {
        var copy = recipe
        copy.name = copy.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !copy.name.isEmpty else {
            lastError = L10n.t(.recipeNameRequired)
            return
        }
        copy.slots = copy.normalizedSlots()
        deskRecipes.upsert(copy)
        do {
            try deskRecipes.save()
            lastMessage = L10n.t(.deskSavedNamed, copy.name)
            lastError = ""
        } catch {
            lastError = L10n.t(.deskSaveFailed, "\(error)")
            lastMessage = lastError
        }
    }

    func duplicateDeskRecipe(_ recipe: DeskRecipe, as newName: String) {
        if deskRecipes.duplicate(id: recipe.id, newName: newName) != nil {
            try? deskRecipes.save()
            lastMessage = L10n.t(.deskDuplicatedNamed, newName)
        }
    }

    func recallDeskRecipe(_ recipe: DeskRecipe) {
        if let g = recipe.gap { setGap(g) }
        if let r = recipe.ratio { setRatio(r) }
        setMainApp(recipe.mainApp)
        Task { await recallDeskRecipeAsync(recipe) }
    }

    func recallDeskRecipeAsync(_ recipe: DeskRecipe) async {
        lastError = ""
        let candidates = RunningAppCatalog.candidates(from: eligibleWindows)
        let assignment = DeskRecipeAssigner.assign(
            recipe: recipe,
            windows: candidates,
            workArea: workArea,
            config: recipe.layoutConfig
        )
        let framePairs: [(UInt32, LayoutRect)] = assignment.assignments.compactMap { cell in
            guard let id = cell.windowID else { return nil }
            return (id, cell.frame)
        }
        let frames = Dictionary(uniqueKeysWithValues: framePairs)

        if frames.isEmpty {
            // Fall back to layout-only apply when nothing matched.
            applyIntent(recipe.intent)
            lastMessage = L10n.t(.deskRecalledLayoutOnly, recipe.name)
            return
        }

        do {
            try await operations.begin(label: "desk \(recipe.name)")
            await publishOperationState()
            let kind = assignment.kind
            let config = recipe.layoutConfig
            await operations.mark(.applying)
            await publishOperationState()
            let report = try ApplyService.applyExplicitFrames(
                kind: kind,
                frames: frames,
                config: config
            )
            if report.rolledBack {
                await operations.finishFailed(detail: report.detail ?? "rolled back")
                lastError = UserFacingCopy.applyFailure(report.detail ?? L10n.t(.deskApplyFailed))
                lastMessage = lastError
            } else {
                await operations.finishSucceeded()
                var note = L10n.t(.deskRecalledNamed, recipe.name)
                if !assignment.missingApps.isEmpty {
                    note += " · missing \(assignment.missingApps.joined(separator: ", "))"
                }
                if !assignment.overflow.isEmpty {
                    note += " · \(assignment.overflow.count) overflow left untiled"
                }
                lastMessage = note
                // Keep daemon policy aligned when the layout supports dynamic tiling.
                if LayoutRegistry.descriptor(for: kind).supportedPolicies.contains(.dynamic) {
                    apply(kind)
                } else {
                    refresh(force: true)
                }
            }
            await publishOperationState()
        } catch {
            lastError = UserFacingCopy.applyFailure(L10n.t(.deskApplyFailedDetail, "\(error)"))
            lastMessage = lastError
            await operations.finishFailed(detail: "\(error)")
            await publishOperationState()
        }
    }

    func deleteDeskRecipe(_ recipe: DeskRecipe) {
        deskRecipes.remove(id: recipe.id)
        try? deskRecipes.save()
        lastMessage = L10n.t(.deskDeletedNamed, recipe.name)
    }

    var workAreaAspect: Double {
        guard workArea.height > 0 else { return 16.0 / 10.0 }
        return max(0.5, workArea.width / workArea.height)
    }

    var thumbnails: [LayoutThumbnail] {
        LayoutKind.allCases.map { displayThumbnail(for: $0) }
    }

    /// Stable visual order matching the selector grid (preferred main edge first).
    var focusOrder: [LayoutKind] {
        SelectorLayoutMetrics.gridCells(preferredEdge: resolvedMainEdge).map(\.kind)
    }

    var orderedKinds: [LayoutKind] { focusOrder }
    var daemonRunning: Bool { status.running }

    var spaceSummary: String {
        let winLabel = UserFacingCopy.windowCount(previewWindowCount)
        if let managed = activeManaged {
            return L10n.t(
                .spaceSummaryLine,
                deskTitle,
                managed.layout,
                UserFacingCopy.daemonPolicy(managed.policy),
                winLabel
            )
        }
        return L10n.t(.spaceSummaryOffLine, deskTitle, L10n.t(.policyStop), winLabel)
    }

    var managedSummary: String { spaceSummary }

    func displayThumbnail(for kind: LayoutKind) -> LayoutThumbnail {
        if let cached = cachedThumbnails[kind] {
            return cached
        }
        // Quarts is a true 2×2 — always sketch four cells so a 3-window desk does not look like ½+pile.
        let count: Int = {
            switch kind {
            case .quarters, .quartersRight:
                return max(4, previewWindowCount)
            default:
                return previewWindowCount
            }
        }()
        let thumb = LayoutThumbnail.makeForDisplay(
            kind: kind,
            windowCount: count,
            aspectWidthOverHeight: workAreaAspect,
            mainRatio: ratio
        )
        cachedThumbnails[kind] = thumb
        return thumb
    }

    func selectorState(for kind: LayoutKind) -> LayoutSelectorState {
        LayoutAdvisor.selectorState(kind: kind, context: advisorContext)
    }

    func setGap(_ value: Double) {
        gap = value
        UserDefaults.standard.set(value, forKey: Self.gapKey)
        cachedThumbnails.removeAll()
        persistCurrentSpaceConfig(preferredLayout: nil)
    }

    func setRatio(_ value: Double) {
        ratio = value
        UserDefaults.standard.set(value, forKey: Self.ratioKey)
        cachedThumbnails.removeAll()
        persistCurrentSpaceConfig(preferredLayout: nil)
    }

    func setGreenButtonMaximizeEnabled(_ enabled: Bool) {
        greenButtonMaximizeEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: Self.greenButtonKey)
        GreenButtonInterceptor.shared.setEnabled(enabled)
        if enabled {
            if GreenButtonInterceptor.shared.isEnabled {
                lastMessage = L10n.t(.greenButtonMaximizeOn)
                lastError = ""
            } else {
                lastError = GreenButtonInterceptor.shared.lastError
                    ?? L10n.t(.greenButtonMaximizeStartFailed)
                lastMessage = lastError
            }
        } else {
            lastMessage = L10n.t(.greenButtonMaximizeOff)
            lastError = ""
        }
    }

    func setLanguagePreference(_ preference: AppLanguagePreference) {
        languagePreference = preference
        AppLanguageStore.save(preference)
        // Keep disposition in the set offered for the new language when possible.
        let offered = KeyboardDisposition.offered(for: resolvedLanguage)
        if !offered.contains(keyboardDisposition) {
            setKeyboardDisposition(.auto)
        }
    }

    func setKeyboardDisposition(_ disposition: KeyboardDisposition) {
        keyboardDisposition = disposition
        KeyboardDispositionStore.save(disposition)
    }

    var resolvedLanguage: TileKitLanguage {
        AppLanguageStore.resolved(preference: languagePreference)
    }

    var resolvedKeyboardChrome: WheelKeyChrome {
        WheelKeyboardLayout.currentChrome(
            disposition: keyboardDisposition,
            language: resolvedLanguage
        )
    }

    func setWheelThemePreset(_ preset: WheelThemePreset) {
        wheelThemeSettings.preset = preset
        WheelThemeStore.save(wheelThemeSettings)
        AppChromeStore.apply(preset: preset)
    }

    var resolvedChrome: AppChromePalette {
        AppChromeResolver.resolve(preset: wheelThemeSettings.preset)
    }

    func setWheelBackplateOpacity(_ value: Double) {
        wheelThemeSettings.backplateOpacity = WheelThemeSettings.clampBackplate(value)
        WheelThemeStore.save(wheelThemeSettings)
    }

    func setWheelPreviewOpacity(_ value: Double) {
        wheelThemeSettings.previewOpacity = WheelThemeSettings.clampPreview(value)
        WheelThemeStore.save(wheelThemeSettings)
    }

    var resolvedWheelTheme: WheelTheme {
        WheelThemeStore.resolved(settings: wheelThemeSettings)
    }

    /// True when at least one positioning snap is enabled (monitor consume path).
    var anyPositioningEnabled: Bool {
        _ = placementBindingsEpoch
        return PlacementBindingStore.anyPositioningEnabled()
    }

    func isPlacementEnabled(_ action: PlacementAction) -> Bool {
        _ = placementBindingsEpoch
        return PlacementBindingStore.isEnabled(action)
    }

    func menuShortcutLabel(for action: PlacementAction) -> String? {
        _ = placementBindingsEpoch
        return PlacementBindingStore.menuShortcutLabel(for: action)
    }

    /// Reference submenu: always show the catalog chord (dim when disarmed).
    func referenceShortcutLabel(for action: PlacementAction) -> String? {
        _ = placementBindingsEpoch
        return PlacementBindingStore.referenceShortcutLabel(for: action)
    }

    func referenceShortcutArmed(for action: PlacementAction) -> Bool {
        _ = placementBindingsEpoch
        return PlacementBindingStore.referenceShortcutArmed(for: action)
    }

    func setPlacementEnabled(_ action: PlacementAction, _ enabled: Bool) {
        PlacementBindingStore.setEnabled(action, enabled)
        placementBindingsEpoch &+= 1
        syncChordContextFromSettings()
        // Same transaction as UserDefaults: re-batch Carbon + BindingRegistry.
        _ = HotkeyMonitor.shared.start()
        refreshCarbonBindingStatuses()
        let label = PlacementApplyService.displayLabel(for: action)
        lastMessage = enabled
            ? L10n.t(.placementShortcutOn, label)
            : L10n.t(.placementShortcutOff, label)
    }

    func setShowPlacementInMenu(_ enabled: Bool) {
        PlacementBindingStore.setShowInMenu(enabled)
        // Diverging from a preset template → presentation stays, derive becomes Custom.
        if !enabled {
            UserDefaults.standard.set(PlaceMenuStyle.hidden.rawValue, forKey: UsagePresetStore.placeMenuStyleKey)
        } else if UsagePresetStore.placeMenuStyle() == .hidden {
            UserDefaults.standard.set(PlaceMenuStyle.submenu.rawValue, forKey: UsagePresetStore.placeMenuStyleKey)
        }
        showPlacementInMenu = enabled
        placementBindingsEpoch &+= 1
        lastMessage = enabled
            ? L10n.t(.placementShowInMenu)
            : "\(L10n.t(.placementShowInMenu)) · off"
    }

    func setPlacementShortcutEnabled(_ action: PlacementAction, _ enabled: Bool) {
        setPlacementEnabled(action, enabled)
    }

    func copyPlacementCLI(_ action: PlacementAction) {
        guard let command = action.tilectlOnceCommand else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(command, forType: .string)
        lastMessage = "\(L10n.t(.placementCopiedCLI)) · \(command)"
    }

    /// Capture the frontmost eligible window **before** TileKit steals focus.
    func capturePlacementTarget() {
        let selfPID = ProcessInfo.processInfo.processIdentifier
        let preferred = rememberedFrontmostPID
            ?? NSWorkspace.shared.frontmostApplication.flatMap { app -> Int32? in
                app.processIdentifier == selfPID ? nil : app.processIdentifier
            }
        let windows = WindowDiscovery.discover().windows.filter {
            $0.eligibility == .eligible && ($0.onCurrentSpace == true || $0.onCurrentSpace == nil)
        }
        if let target = RectangleSnapService.pickTarget(
            from: windows,
            preferredPID: preferred,
            excludingPID: selfPID
        ) {
            placementTargetWindowID = target.id
            placementTargetPID = target.pid
            placementTargetAvailable = true
        } else {
            placementTargetWindowID = nil
            placementTargetPID = nil
            placementTargetAvailable = false
        }
    }

    func applyPlacementOnce(_ action: PlacementAction) {
        if action.snapAction != nil {
            let target = PlacementCompassTarget(
                slot: Self.wheelSlot(for: action),
                sizeIndex: action.snapAction == .center ? 1 : 0
            )
            applyPlacementCompass(target)
            return
        }
        guard !isBusy else {
            lastMessage = L10n.t(.operationInProgress)
            return
        }
        guard accessibilityTrusted || AccessibilityTrust.report(prompt: false).trusted else {
            checkAccessibility(prompt: true)
            return
        }
        do {
            let report = try PlacementApplyService.apply(
                action,
                config: LayoutConfig(gap: gap, padding: .zero, mainRatio: ratio),
                windowID: placementTargetWindowID,
                preferredPID: placementTargetPID,
                spaceManaged: isPlacementDeskManaged
            )
            lastMessage = PlacementApplyService.displayLabel(for: action)
            lastError = report.success ? "" : (report.detail ?? L10n.t(.failureShort))
            if report.success {
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }
            refreshSync(force: true)
        } catch {
            lastError = UserFacingCopy.applyFailure("\(error)")
            lastMessage = lastError
        }
    }

    /// Shared apply path for menu snaps + placement wheel (never call from inside CGEventTap).
    func applyPlacementCompass(_ target: PlacementCompassTarget) {
        guard !isBusy else {
            lastMessage = L10n.t(.operationInProgress)
            return
        }
        guard accessibilityTrusted || AccessibilityTrust.report(prompt: false).trusted else {
            checkAccessibility(prompt: true)
            return
        }
        do {
            let managed = isPlacementDeskManaged
            let report = try PlacementApplyService.applyCompass(
                target,
                windowID: placementTargetWindowID,
                preferredPID: placementTargetPID,
                gap: gap,
                spaceManaged: managed
            )
            var message = target.shortLabel
            if report.mode == .managedMain, report.success {
                message += " · " + L10n.t(.placementPromotedHint)
            } else if report.mode == .unavailable {
                message = L10n.t(.placementCornerUnavailable)
            }
            lastMessage = message
            lastError = report.success ? "" : (report.detail ?? L10n.t(.failureShort))
            if report.success {
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }
            refreshSync(force: true)
        } catch {
            lastError = UserFacingCopy.applyFailure("\(error)")
            lastMessage = lastError
        }
    }

    var isPlacementDeskManaged: Bool {
        if let space = activeManaged {
            let p = space.policy.lowercased()
            return p != "unmanaged" && p != "off" && !p.isEmpty
        }
        return false
    }

    private static func wheelSlot(for action: PlacementAction) -> PlacementWheelSlot {
        switch action {
        case .leftHalf, .firstThird: return .left
        case .rightHalf, .lastThird: return .right
        case .topHalf: return .top
        case .bottomHalf: return .bottom
        case .maximize, .center, .centerThird: return .center
        case .topLeft: return .topLeft
        case .topRight: return .topRight
        case .bottomLeft: return .bottomLeft
        case .bottomRight: return .bottomRight
        case .tileColumns, .tileRows, .tileAll: return .center
        }
    }

    func migratePlacementBindingsIfNeeded() {
        PlacementBindingStore.migrateLegacyIfNeeded()
        showPlacementInMenu = PlacementBindingStore.showInMenu()
        placementBindingsEpoch &+= 1
    }

    func refreshCompetingWindowManagers() {
        competingWindowManagers = WindowManagerProbe.detect()
            .filter(\.running)
            .map(\.name)
            .sorted()
    }

    /// Restore any orphan peek snapshot left by a crash (pre-0.15.2 real moves).
    func restoreOrphanPeekSnapshotIfNeeded() {
        guard let store = PeekSnapshotStore.loadIfPresent() else { return }
        let snap = store.asSnapshot()
        _ = PeekApply.restore(snapshot: snap)
        PeekSnapshotStore.clear()
        lastMessage = L10n.t(.peekInterruptedRestored, snap.count)
    }

    /// Probe AX trust. Pass `prompt: true` once at launch to trigger the system dialog.
    func checkAccessibility(prompt: Bool = false) {
        let wasTrusted = accessibilityTrusted
        let report = AccessibilityTrust.report(prompt: prompt)
        // Prefer live process trust; fall back to daemon-reported trust after refresh.
        let daemonTrusted = status.accessibilityTrusted
        accessibilityTrusted = report.trusted || daemonTrusted
        ModifierHoldMonitor.shared.setAccessibilityTrusted(accessibilityTrusted)
        if accessibilityTrusted {
            if lastError.localizedCaseInsensitiveContains("accessibility") {
                lastError = ""
            }
            stopAccessibilityPolling()
            if !wasTrusted {
                lastMessage = L10n.t(.accessibilityGrantedMsg)
                LayoutWheelController.shared.startMonitor()
                if greenButtonMaximizeEnabled {
                    setGreenButtonMaximizeEnabled(true)
                }
            }
        } else {
            lastError = UserFacingCopy.applyFailure(L10n.t(.accessibilityNotActiveBuild))
            startAccessibilityPolling()
        }
    }

    func openAccessibilitySettings() {
        _ = AccessibilityTrust.openSystemSettings()
        startAccessibilityPolling()
    }

    /// Quit & relaunch so TCC picks up a freshly enabled Accessibility row.
    func relaunchForAccessibility() {
        let url = Bundle.main.bundleURL
        let config = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.openApplication(at: url, configuration: config) { _, _ in }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            self.stopDaemon()
            NSApp.terminate(nil)
        }
    }

    private func startAccessibilityPolling() {
        guard accessibilityPollTask == nil else { return }
        accessibilityPollTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1.5))
                guard let self else { return }
                self.checkAccessibility(prompt: false)
                if self.accessibilityTrusted { break }
            }
            self?.accessibilityPollTask = nil
        }
    }

    private func stopAccessibilityPolling() {
        accessibilityPollTask?.cancel()
        accessibilityPollTask = nil
    }

    func startSpaceMonitoring() {
        startFrontmostTracking()
        guard spaceObserver == nil else { return }
        spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshAfterSpaceChange()
            }
        }
    }

    /// Space switch: CG and SkyLight often disagree for ~50–200 ms. Refresh now,
    /// then again after short delays so the window count converges.
    private func refreshAfterSpaceChange() {
        spaceRefreshTask?.cancel()
        spaceRefreshTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.refreshAsync(force: true)
            for delayNs in [80_000_000, 200_000_000] as [UInt64] {
                try? await Task.sleep(nanoseconds: delayNs)
                if Task.isCancelled { return }
                await self.refreshAsync(force: true)
            }
        }
    }

    func stopSpaceMonitoring() {
        spaceRefreshTask?.cancel()
        spaceRefreshTask = nil
        if let spaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(spaceObserver)
            self.spaceObserver = nil
        }
        if let frontmostObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(frontmostObserver)
            self.frontmostObserver = nil
        }
        stopAccessibilityPolling()
    }

    /// Keep the last non-TileKit frontmost app so menu placement still hits the right window
    /// after the MenuBarExtra panel steals focus.
    private func startFrontmostTracking() {
        guard frontmostObserver == nil else { return }
        if let front = NSWorkspace.shared.frontmostApplication {
            rememberFrontmostForMain(front)
        }
        frontmostObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
                return
            }
            Task { @MainActor in
                self?.rememberFrontmostForMain(app)
            }
        }
    }

    /// Fire-and-forget refresh (space observer / post-apply). Heavy work runs off MainActor.
    func refresh(force: Bool = false) {
        Task { await refreshAsync(force: force) }
    }

    /// Menu header: rediscover windows on this desk; if tiled, reapply so new apps join the pave.
    func rescanDesk() {
        guard !isBusy else { return }
        if case let .managed(kind, _) = deskChrome {
            lastMessage = L10n.t(.menuRescanDesk)
            apply(kind)
            return
        }
        refresh(force: true)
        lastMessage = L10n.t(.menuRescanDesk)
    }

    /// Synchronous path for panel open — needs data before seeding focus.
    func refreshSync(force: Bool = false) {
        let now = Date()
        if !force, now.timeIntervalSince(lastRefreshAt) < refreshInterval {
            return
        }
        guard !refreshInFlight else { return }
        refreshInFlight = true
        defer { refreshInFlight = false }
        lastRefreshAt = now

        let displays = DisplayDiscovery.discover()
        let work = PreviewService.workAreaCG(from: displays)
        let spacesReport = SpaceDiscovery.discover()
        let windowsReport = WindowDiscovery.discover(spaces: spacesReport)
        let daemonStatus = ServiceController.status()
        applyRefreshSnapshot(
            status: daemonStatus,
            spacesReport: spacesReport,
            windowsReport: windowsReport,
            workAreaValue: work
        )
    }

    func refreshAsync(force: Bool = false) async {
        let now = Date()
        if !force, now.timeIntervalSince(lastRefreshAt) < refreshInterval {
            return
        }
        guard !refreshInFlight else { return }
        refreshInFlight = true
        defer { refreshInFlight = false }
        lastRefreshAt = now

        // NSScreen enumeration stays on MainActor; discovery + IPC leave it.
        let displays = DisplayDiscovery.discover()
        let work = PreviewService.workAreaCG(from: displays)

        let snapshot = await Task.detached(priority: .userInitiated) { () -> (
            DaemonStatusReport,
            SpacesReport,
            WindowsReport
        ) in
            let spacesReport = SpaceDiscovery.discover()
            let windowsReport = WindowDiscovery.discover(spaces: spacesReport)
            let daemonStatus = ServiceController.status()
            return (daemonStatus, spacesReport, windowsReport)
        }.value

        applyRefreshSnapshot(
            status: snapshot.0,
            spacesReport: snapshot.1,
            windowsReport: snapshot.2,
            workAreaValue: work
        )
    }

    private func applyRefreshSnapshot(
        status daemonStatus: DaemonStatusReport,
        spacesReport: SpacesReport,
        windowsReport: WindowsReport,
        workAreaValue: LayoutRect
    ) {
        status = daemonStatus
        spaceNames = SpaceIdentityStore.loadOrEmpty()
        spaceConfigs = SpaceConfigStore.loadOrEmpty()
        workArea = workAreaValue
        currentSpaceIDs = windowsReport.currentSpaceIDs
        if let sid = primarySpaceID,
           let space = spacesReport.spaces.first(where: { $0.id == sid })
        {
            spaceLabelIndex = space.missionControlIndex
        } else {
            spaceLabelIndex = nil
        }

        let eligible = WindowSelection.eligibleOnVisibleDesk(from: windowsReport.windows)
        eligibleWindows = eligible
        previewWindowCount = eligible.count
        minimumSizes = eligible.map { _ in LayoutSize(width: 280, height: 200) }
        eligibleOwnerNames = Array(
            Set(eligible.map(\.ownerName).filter { !$0.isEmpty })
        ).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }

        if let managed = activeManaged, managed.windowCount > 0 {
            previewWindowCount = managed.windowCount
            if minimumSizes.count != managed.windowCount {
                minimumSizes = Array(
                    repeating: LayoutSize(width: 280, height: 200),
                    count: managed.windowCount
                )
            }
        }

        applyLoadedSpaceConfigIfNeeded()
        refreshUndoAvailability()
        cachedThumbnails.removeAll()
        updateMenuBarIcon()
        ModifierHoldMonitor.shared.setDeskManaged(isPlacementDeskManaged)
    }

    private func applyLoadedSpaceConfigIfNeeded() {
        guard let sid = primarySpaceID else { return }
        guard loadedConfigSpaceID != sid else { return }
        loadedConfigSpaceID = sid
        guard let cfg = spaceConfigs.config(for: sid) else {
            mainApp = nil
            return
        }
        if let g = cfg.gap {
            gap = g
            UserDefaults.standard.set(g, forKey: Self.gapKey)
        }
        if let r = cfg.ratio {
            ratio = r
            UserDefaults.standard.set(r, forKey: Self.ratioKey)
        }
        mainApp = cfg.mainApp
        cachedThumbnails.removeAll()
    }

    private func persistCurrentSpaceConfig(preferredLayout: String?) {
        guard let sid = primarySpaceID else { return }
        spaceConfigs.update(
            spaceID: sid,
            gap: gap,
            ratio: ratio,
            preferredLayout: preferredLayout,
            mainApp: mainApp,
            clearMainApp: mainApp == nil
        )
        try? spaceConfigs.save()
    }

    func setMainApp(_ name: String?) {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines)
        mainApp = (trimmed?.isEmpty == false) ? trimmed : nil
        persistCurrentSpaceConfig(preferredLayout: activeKind?.rawValue ?? preferredLayoutName)
        lastMessage = mainApp.map { L10n.t(.mainWindowNamed, $0) } ?? L10n.t(.mainWindowFrontmost)
        lastError = ""
    }

    /// Light owner list + preferred main for the paving wheel.
    /// Prefer explicit `mainApp`, else the frontmost eligible owner at chord begin
    /// (never alphabetical[0], which silently promoted Ghostty over Grok).
    /// Safe on MainActor: the chord tap runs on its own CFRunLoop thread.
    func wheelMainBootstrap() -> (mains: [String], preferred: String?) {
        let selfPID = ProcessInfo.processInfo.processIdentifier
        let windows = WindowDiscovery.discover().windows.filter {
            $0.eligibility == .eligible && ($0.onCurrentSpace == true || $0.onCurrentSpace == nil)
        }
        let owners = Array(
            Set(windows.map(\.ownerName).filter { !$0.isEmpty })
        ).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
        eligibleOwnerNames = owners

        let frontPID = rememberedFrontmostPID
            ?? NSWorkspace.shared.frontmostApplication.flatMap { app -> Int32? in
                app.processIdentifier == selfPID ? nil : app.processIdentifier
            }
        let frontOwner = frontPID.flatMap { pid in
            windows.first(where: { $0.pid == pid })?.ownerName
        }

        if let mainApp,
           let matched = LayoutWheelSession.indexOfPreferred(mainApp, in: owners).map({ owners[$0] })
        {
            return (owners, matched)
        }
        if let mainApp, !mainApp.isEmpty {
            // Keep the configured name even if the window list is empty/stale —
            // ApplyService still resolves by owner string.
            var mains = owners
            if LayoutWheelSession.indexOfPreferred(mainApp, in: mains) == nil {
                mains.insert(mainApp, at: 0)
            }
            eligibleOwnerNames = mains
            return (mains, mainApp)
        }
        return (owners, frontOwner)
    }

    /// ⌥↑/⌥↓ in the selector — cycle which app gets the large / central pane.
    /// `nil` = frontmost (tool default).
    func cycleMainApp(forward: Bool = true) {
        let next = MainAppCycling.next(
            current: mainApp,
            among: eligibleOwnerNames,
            forward: forward
        )
        setMainApp(next)
        if focusedIntent?.usesPrimaryPane == true {
            lastMessage = next.map { L10n.t(.mainAppReturnToApply, $0) }
                ?? L10n.t(.mainAppFrontmostReturn)
        }
    }

    var focusedUsesPrimaryPane: Bool {
        focusedIntent?.usesPrimaryPane == true
    }

    private var preferredLayoutName: String? {
        primarySpaceID.flatMap { spaceConfigs.config(for: $0)?.preferredLayout }
    }

    var mainAppLabel: String {
        if let mainApp, !mainApp.isEmpty {
            return "\(L10n.t(.mainMenuLabel)) : \(mainApp)"
        }
        return "\(L10n.t(.mainMenuLabel)) : \(L10n.t(.frontmostShort))"
    }

    /// Live pin / app / followed line for the Current card — uses remembered PID, not TileKit focus.
    var mainWindowDetailLine: String {
        MainWindowService.menuLine(
            MainWindowService.resolve(
                spaceID: primarySpaceID,
                frontmostPID: usableRememberedFrontmostPID
            )
        )
    }

    var mainWindowStatus: MainWindowStatus {
        let managed: Bool = {
            if case .managed = deskChrome { return true }
            return false
        }()
        return MainWindowService.status(
            spaceID: primarySpaceID,
            frontmostPID: usableRememberedFrontmostPID,
            isManaged: managed,
            windows: eligibleWindows.isEmpty ? nil : eligibleWindows
        )
    }

    /// ⌃⌥M — pin frontmost as main and place (daemon `windowOp`).
    @MainActor
    func pinFrontmostAsMain() {
        let report = WindowOpsService.perform(.main(pinOnly: false), apply: true)
        if report.ok {
            lastMessage = L10n.t(.principalBanner, report.message)
            lastError = ""
            if let sid = primarySpaceID {
                let resolved = MainWindowService.resolve(
                    spaceID: sid,
                    frontmostPID: usableRememberedFrontmostPID
                )
                if let app = resolved.window?.ownerName {
                    mainApp = app
                }
            }
            refresh()
        } else {
            lastError = report.message
            lastMessage = ""
        }
    }

    /// Menu « Changer » — pin a specific eligible window (by CGWindowID).
    @MainActor
    func pinWindowAsMain(id: UInt32) {
        let target = WindowTarget(id: id)
        let report = WindowOpsService.perform(.main(pinOnly: true), apply: true, target: target)
        if report.ok {
            lastMessage = L10n.t(.principalBanner, report.message)
            lastError = ""
            if let window = eligibleWindows.first(where: { $0.id == id }) {
                mainApp = window.ownerName
                placementTargetWindowID = window.id
                placementTargetPID = window.pid
                placementTargetAvailable = true
            } else if let name = MainWindowService.resolve(
                spaceID: primarySpaceID,
                frontmostPID: usableRememberedFrontmostPID
            ).window?.ownerName {
                mainApp = name
                placementTargetWindowID = id
                placementTargetAvailable = true
            }
            refresh(force: true)
            return
        }

        // Unmanaged Space / daemon refused — persist pin + app locally for the next apply.
        guard let sid = primarySpaceID,
              let window = (eligibleWindows.first(where: { $0.id == id })
                ?? WindowDiscovery.discover().windows.first(where: { $0.id == id }))
        else {
            lastError = report.message
            lastMessage = ""
            return
        }
        let pin = MainWindowPin.from(
            window: window,
            bundleId: ProcessBundleID.bundleID(for: window.pid)
        )
        spaceConfigs.update(spaceID: sid, mainApp: window.ownerName, mainPin: pin)
        try? spaceConfigs.save()
        mainApp = window.ownerName
        placementTargetWindowID = window.id
        placementTargetPID = window.pid
        placementTargetAvailable = true
        lastMessage = L10n.t(.principalPinnedNamed, window.ownerName)
        lastError = ""
        refresh(force: true)
    }

    /// Menu « Désépingler » / clear preferred main for the current Space.
    @MainActor
    func clearMainPreference() {
        mainApp = nil
        if let sid = primarySpaceID {
            spaceConfigs.update(spaceID: sid, clearMainApp: true, clearMainPin: true)
            try? spaceConfigs.save()
        }
        let report = WindowOpsService.perform(.mainClear, apply: true)
        if report.ok || report.message.contains("not managed") || report.message.contains("daemon not running") {
            lastMessage = L10n.t(.principalFrontmost)
            lastError = ""
        } else {
            lastError = report.message
        }
        refresh(force: true)
    }

    /// Remember the last non-TileKit frontmost app. Activating TileKit (menu / selector)
    /// must **not** clear the memory — that is exactly when we need it for main resolution.
    func rememberFrontmostForMain(_ app: NSRunningApplication?) {
        guard let app else { return }
        if FrontmostPIDCapture.isTileKitBundleID(app.bundleIdentifier)
            || app.bundleIdentifier == Bundle.main.bundleIdentifier
        {
            return
        }
        rememberedFrontmostPID = app.processIdentifier
        ModifierHoldMonitor.shared.setFrontmost(
            windowID: placementTargetWindowID,
            pid: app.processIdentifier
        )
    }

    func clearRememberedFrontmost() {
        rememberedFrontmostPID = nil
    }

    /// Frontmost PID for main resolution while the menu / selector owns focus.
    var usableRememberedFrontmostPID: Int32? {
        FrontmostPIDCapture.forReconcile(
            session: rememberedFrontmostPID,
            live: FrontmostPIDCapture.usable()
        )
    }

    func prepareSelectorPresentation() {
        checkAccessibility(prompt: false)
        refreshSync(force: true)
        syncPlacementTargetToCurrentWindow()
        // Always re-seed keyboard focus on open — never reuse a stale selection.
        if let preferred = primarySpaceID.flatMap({ spaceConfigs.config(for: $0)?.preferredLayout }),
           let kind = LayoutKind(rawValue: preferred),
           selectorState(for: kind) != .incompatible
        {
            focusedKind = kind
        } else {
            focusedKind = suggestedKinds.first ?? activeKind ?? .bsp
        }
    }

    private func refreshUndoAvailability() {
        let history = SpaceUndoHistory.loadOrEmpty()
        if let sid = primarySpaceID, let tx = history.latest(for: sid) {
            canUndo = true
            undoLabel = tx.displayName
        } else {
            canUndo = false
            undoLabel = L10n.t(.menuUndo)
        }
    }

    private func publishOperationState() async {
        operationState = await operations.state
        isBusy = operationState.isBusy
    }

    func renameCurrentSpace(_ name: String) {
        guard let sid = primarySpaceID else { return }
        spaceNames.setName(name, for: sid)
        try? spaceNames.save()
        refresh(force: true)
    }

    /// Attention items that deserve a tray badge (AX / daemon / Carbon / suspend / secure).
    var menuBarAttentionCount: Int {
        var count = 0
        if !accessibilityTrusted { count += 1 }
        if !daemonRunning, daemonWantedByUsage { count += 1 }
        count += carbonBindingFailures.count
        if secureInputActive { count += 1 }
        if inputInterceptionSuspended { count += 1 }
        return count
    }

    func reloadMenuBarIcon() {
        updateMenuBarIcon()
    }

    func setMasterEnabled(_ enabled: Bool) {
        InputInterceptionController.shared.setMasterEnabled(enabled)
    }

    func toggleIgnoredFrontmostApp() {
        let owner = currentWindowOwnerNameForIgnore()
        guard let owner else { return }
        setCurrentWindowIgnored(!IgnoredAppsStore.isIgnored(owner))
    }

    /// Ignore / un-ignore the current window's app. Ignoring a pinned main clears the pin first.
    func setCurrentWindowIgnored(_ ignored: Bool) {
        guard let owner = currentWindowOwnerNameForIgnore() else { return }
        if ignored {
            let status = mainWindowStatus
            let isPinnedMain = status.window?.ownerName == owner
                && (status.resolved.source == .pin || mainApp == owner)
            if isPinnedMain {
                // One gesture: leave the pin so the daemon cannot re-promote an ignored app.
                clearMainPreference()
            }
            IgnoredAppsStore.setIgnored(owner, ignored: true)
            lastMessage = L10n.t(.menuIgnoredAppOn, owner)
        } else {
            IgnoredAppsStore.setIgnored(owner, ignored: false)
            lastMessage = L10n.t(.menuIgnoredAppOff, owner)
        }
        ignoredAppsEpoch += 1
        refresh(force: true)
    }

    private func currentWindowOwnerNameForIgnore() -> String? {
        if let name = placementTargetOwnerName, !name.isEmpty { return name }
        if let name = menuPresentation().currentWindow?.ownerName, !name.isEmpty { return name }
        return nil
    }

    func isFrontmostAppIgnored() -> Bool {
        let owner: String? = {
            if let name = placementTargetOwnerName, !name.isEmpty { return name }
            return menuPresentation().currentWindow?.ownerName
        }()
        guard let owner else { return false }
        return IgnoredAppsStore.isIgnored(owner)
    }

    var ignoredAppNames: [String] {
        _ = ignoredAppsEpoch
        return IgnoredAppsStore.ignoredOwnerNames().sorted()
    }

    func unignoreApp(_ ownerName: String) {
        IgnoredAppsStore.setIgnored(ownerName, ignored: false)
        ignoredAppsEpoch += 1
        lastMessage = L10n.t(.menuIgnoredAppOff, ownerName)
        refresh(force: true)
    }

    func clearIgnoredApps() {
        for name in IgnoredAppsStore.ignoredOwnerNames() {
            IgnoredAppsStore.setIgnored(name, ignored: false)
        }
        ignoredAppsEpoch += 1
        refresh(force: true)
    }

    func setMenuBarIconVisible(_ visible: Bool) {
        MenuBarVisibilitySettings.setVisible(visible)
        menuBarIconVisible = visible
        if !visible {
            lastMessage = L10n.t(.menuBarHiddenHint)
        }
    }

    private func updateMenuBarIcon() {
        let state: MenuBarGlyphState
        if !masterEnabled {
            state = .paused
        } else if !menuBarIconReflectsLayout {
            state = .unmanaged
        } else {
            switch deskChrome {
            case .daemonStopped: state = .daemonStopped
            case .unavailable: state = .unavailable
            case .unmanaged: state = .unmanaged
            case .managed(let kind, _): state = .layout(kind)
            }
        }
        menuBarIcon = MenuBarGlyphRenderer.image(
            state: state,
            windowCount: previewWindowCount,
            attentionCount: menuBarAttentionCount
        )
    }

    private func snapshotCurrentFrames() -> (spaceIDs: [UInt64], frames: [UInt32: LayoutRect])? {
        let report = WindowDiscovery.discover()
        let eligible = report.windows.filter {
            $0.eligibility == .eligible && ($0.onCurrentSpace == true || $0.onCurrentSpace == nil)
        }
        guard !eligible.isEmpty, !currentSpaceIDs.isEmpty else { return nil }
        let frames = Dictionary(uniqueKeysWithValues: eligible.map {
            (
                $0.id,
                LayoutRect(x: $0.frame.x, y: $0.frame.y, width: $0.frame.width, height: $0.frame.height)
            )
        })
        return (currentSpaceIDs, frames)
    }

    private func commitUndoTransaction(
        appliedLayout: String?,
        spaceIDs: [UInt64],
        frames: [UInt32: LayoutRect],
        previousLayout: String?,
        previousPolicy: String
    ) {
        var history = SpaceUndoHistory.loadOrEmpty()
        try? history.append(
            UndoTransaction.make(
                spaceIDs: spaceIDs,
                previousFrames: frames,
                appliedLayout: appliedLayout,
                previousPolicy: previousPolicy,
                previousLayout: previousLayout,
                appliedGap: gap,
                appliedRatio: ratio
            )
        )
        refreshUndoAvailability()
    }

    func undoLastLayout() {
        Task { _ = await undoLastLayoutAsync() }
    }

    @discardableResult
    func undoLastLayoutAsync() async -> Bool {
        lastError = ""
        let spaceID = primarySpaceID
        do {
            try await operations.begin(label: "undo")
            await publishOperationState()
            if ServiceController.status().running {
                _ = try? await AsyncIPC.request(.off, timeoutSeconds: 5)
            }
            await operations.mark(.applying)
            await publishOperationState()
            let report = try ApplyService.undo(spaceID: spaceID, transactionID: nil)
            await operations.finishSucceeded()
            await publishOperationState()
            lastMessage = L10n.t(.undoRestoredCount, report.applied.filter(\.success).count)
            lastError = ""
            await refreshAsync(force: true)
            return true
        } catch let error as OperationCoordinatorError where error == .alreadyInFlight {
            lastError = L10n.t(.operationBusyMsg)
            lastMessage = lastError
            await publishOperationState()
            return false
        } catch {
            await operations.finishFailed(detail: String(describing: error))
            await publishOperationState()
            lastError = UserFacingCopy.applyFailure(L10n.t(.undoFailedDetail, "\(error)"))
            lastMessage = lastError
            await refreshAsync(force: true)
            return false
        }
    }

    func moveFocus(dx: Int, dy: Int) {
        let cells = SelectorLayoutMetrics.gridCells(preferredEdge: resolvedMainEdge)
        guard !cells.isEmpty else { return }
        let current = focusedKind ?? cells[0].kind
        guard let cell = cells.first(where: { $0.kind == current }) else {
            focusedKind = cells[0].kind
            return
        }
        let targetRow = cell.row + dy
        let targetCol = cell.column + dx
        // Prefer exact (row, col); else nearest cell on the target row; else clamp vertically.
        if let exact = cells.first(where: { $0.row == targetRow && $0.column == targetCol }) {
            focusedKind = exact.kind
            return
        }
        let onRow = cells.filter { $0.row == targetRow }
        if let nearest = onRow.min(by: { abs($0.column - targetCol) < abs($1.column - targetCol) }) {
            focusedKind = nearest.kind
            return
        }
        let rows = Set(cells.map(\.row))
        guard let clampedRow = rows.min(by: { abs($0 - targetRow) < abs($1 - targetRow) }) else { return }
        let fallback = cells.filter { $0.row == clampedRow }
        if let nearest = fallback.min(by: { abs($0.column - targetCol) < abs($1.column - targetCol) }) {
            focusedKind = nearest.kind
        }
    }

    func focusNext(step: Int) {
        let kinds = focusOrder
        guard let current = focusedKind, let index = kinds.firstIndex(of: current) else {
            focusedKind = kinds.first
            return
        }
        focusedKind = kinds[(index + step + kinds.count) % kinds.count]
    }

    func applyFocused() {
        guard let focusedKind else { return }
        Task { _ = await applyAsync(focusedKind) }
    }

    func ensureDaemon() {
        Task { _ = await startDaemonIfNeededAsync() }
    }

    @discardableResult
    private func startDaemonIfNeededAsync() async -> Bool {
        if ServiceController.status().running {
            lastMessage = L10n.t(.daemonAlreadyRunningMsg)
            return true
        }
        do {
            let daemonURL = ServiceController.resolveDaemonURL()
            let pid = try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Int32, Error>) in
                DispatchQueue.global(qos: .userInitiated).async {
                    do {
                        cont.resume(returning: try ServiceController.start(daemonURL: daemonURL))
                    } catch {
                        cont.resume(throwing: error)
                    }
                }
            }
            lastMessage = L10n.t(.daemonStartedPid, pid)
            refresh(force: true)
            return true
        } catch ServiceControllerError.alreadyRunning(let pid) {
            lastMessage = L10n.t(.daemonAlreadyRunningPid, pid)
            return true
        } catch {
            lastError = L10n.t(.daemonStartFailed, "\(error)")
            lastMessage = lastError
            return false
        }
    }

    func stopDaemon() {
        Task {
            lastError = ""
            do {
                try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
                    DispatchQueue.global(qos: .userInitiated).async {
                        do {
                            try ServiceController.stop()
                            cont.resume()
                        } catch {
                            cont.resume(throwing: error)
                        }
                    }
                }
                lastMessage = L10n.t(.daemonStoppedMsg)
            } catch ServiceControllerError.notRunning {
                lastMessage = L10n.t(.daemonWasNotRunning)
            } catch {
                lastError = L10n.t(.daemonStopFailed, "\(error)")
                lastMessage = lastError
            }
            refresh(force: true)
        }
    }

    /// Fire-and-forget apply for menu actions that ignore the Bool result.
    func apply(_ kind: LayoutKind) {
        Task { _ = await applyAsync(kind) }
    }

    @discardableResult
    func applyAsync(_ kind: LayoutKind) async -> Bool {
        lastError = ""
        let evaluation = LayoutAdvisor.evaluate(kind: kind, context: advisorContext)
        if !evaluation.isCompatible, LayoutRegistry.descriptor(for: kind).mutatesWindows {
            lastError = UserFacingCopy.applyFailure(L10n.t(.incompatibleDetail, evaluation.reasons.joined(separator: "; ")))
            lastMessage = lastError
            return false
        }

        let descriptor = LayoutRegistry.descriptor(for: kind)
        let gapValue = gap
        let ratioValue = ratio
        let previousLayout = activeKind?.rawValue
        let previousPolicy = activePolicy
        let preSnapshot = snapshotCurrentFrames()
        let request: DaemonRequest
        if kind == .unmanaged || !descriptor.supportedPolicies.contains(.dynamic) {
            request = .off
        } else {
            request = .applyDynamic(
                kind: kind.rawValue,
                gap: descriptor.parameters.contains(.gap) ? gapValue : nil,
                ratio: descriptor.parameters.contains(.ratio) ? ratioValue : nil,
                mainApp: mainApp,
                frontmostPID: rememberedFrontmostPID
            )
        }

        do {
            try await operations.begin(label: "apply \(kind.rawValue)")
            await publishOperationState()
            if !ServiceController.status().running {
                let started = await startDaemonIfNeededAsync()
                guard started else {
                    await operations.finishFailed(detail: "daemon not running")
                    await publishOperationState()
                    lastError = UserFacingCopy.applyFailure(L10n.t(.applyCannotDaemon))
                    lastMessage = lastError
                    return false
                }
            }
            await operations.mark(.applying)
            await publishOperationState()
            let response = try await operations.awaitTimed {
                try await AsyncIPC.request(request, timeoutSeconds: 5)
            }
            await operations.mark(.verifying)
            await publishOperationState()
            if response.ok {
                await operations.finishSucceeded()
                await publishOperationState()
                if let preSnapshot {
                    commitUndoTransaction(
                        appliedLayout: kind.rawValue,
                        spaceIDs: preSnapshot.spaceIDs,
                        frames: preSnapshot.frames,
                        previousLayout: previousLayout,
                        previousPolicy: previousPolicy
                    )
                }
                persistCurrentSpaceConfig(preferredLayout: kind.rawValue)
                lastMessage = response.message
                lastError = ""
                focusedKind = kind
                await refreshAsync(force: true)
                presentUndoToast()
                return true
            }
            await operations.finishFailed(detail: response.message)
            await publishOperationState()
            lastError = UserFacingCopy.applyFailure(L10n.t(.applyFailedDetail, response.message))
            lastMessage = lastError
            refresh(force: true)
            return false
        } catch let error as OperationCoordinatorError where error == .alreadyInFlight {
            lastError = L10n.t(.operationBusyMsg)
            lastMessage = lastError
            await publishOperationState()
            return false
        } catch let error as OperationCoordinatorError where error == .timedOut {
            await operations.finishFailed(detail: "timed out")
            await publishOperationState()
            lastError = UserFacingCopy.applyFailure(L10n.t(.applyTimedOut))
            lastMessage = lastError
            refresh(force: true)
            return false
        } catch {
            await operations.finishFailed(detail: String(describing: error))
            await publishOperationState()
            lastError = UserFacingCopy.applyFailure(L10n.t(.applyFailedDetail, "\(error)"))
            lastMessage = lastError
            refresh(force: true)
            return false
        }
    }

    func off(all: Bool) {
        Task {
            lastError = ""
            do {
                try await operations.begin(label: all ? "off-all" : "off")
                await publishOperationState()
                await operations.mark(.applying)
                await publishOperationState()
                let response = try await operations.awaitTimed {
                    try await AsyncIPC.request(all ? .offAll : .off, timeoutSeconds: 5)
                }
                if response.ok {
                    await operations.finishSucceeded()
                    lastMessage = response.message
                } else {
                    await operations.finishFailed(detail: response.message)
                    lastError = UserFacingCopy.applyFailure(L10n.t(.offFailedDetail, response.message))
                    lastMessage = lastError
                }
                await publishOperationState()
            } catch let error as OperationCoordinatorError where error == .alreadyInFlight {
                lastError = L10n.t(.operationBusyMsg)
                lastMessage = lastError
            } catch {
                await operations.finishFailed(detail: String(describing: error))
                await publishOperationState()
                lastError = UserFacingCopy.applyFailure(L10n.t(.offFailedDetail, "\(error)"))
                lastMessage = lastError
            }
            refresh(force: true)
        }
    }

    func copyCommand(for kind: LayoutKind) {
        var command = LayoutRegistry.cliCommand(
            kind: kind,
            policy: kind == .unmanaged ? .unmanaged : .dynamic,
            gap: gap,
            ratio: ratio
        )
        if let mainApp, !mainApp.isEmpty {
            command += " --main \(shellQuote(mainApp))"
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(command, forType: .string)
        lastMessage = L10n.t(.copiedCommandMsg, command)
    }

    private func shellQuote(_ value: String) -> String {
        if value.contains(" ") || value.contains("'") {
            let escaped = value.replacingOccurrences(of: "'", with: "'\\''")
            return "'\(escaped)'"
        }
        return value
    }
}
