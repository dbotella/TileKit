import AppKit
import SwiftUI
import TileKit

@main
struct TileKitAppMain: App {
    @State private var model = AppSession.model
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra(isInserted: Binding(
            get: { model.menuBarIconVisible },
            set: { model.setMenuBarIconVisible($0) }
        )) {
            MenuBarRoot(model: model)
        } label: {
            Label {
                Text("TileKit")
            } icon: {
                Image(nsImage: model.menuBarIcon)
            }
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsRoot(model: model)
        }
    }
}

@MainActor
enum AppSession {
    static let model = AppModel()
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        SelectorPanelController.shared.attach(model: AppSession.model)
        LayoutWheelController.shared.attach(model: AppSession.model)
        PlacementWheelController.shared.attach(model: AppSession.model)
        EdgeSnapController.shared.attach(model: AppSession.model)
        AppSession.model.startSpaceMonitoring()
        // Core capability: probe AX at launch (may show the system prompt once).
        AppSession.model.checkAccessibility(prompt: true)
        AppSession.model.migratePlacementBindingsIfNeeded()
        _ = UsagePresetStore.needsOnboarding()
        AppSession.model.reloadUsagePresentation()
        CarbonHotKeyCenter.shared.onPanel = {
            // Cancel any in-flight wheel so ⌃⌥T never also applies a layout on release.
            ModifierHoldMonitor.shared.notePanelChord()
            Task { @MainActor in
                LayoutWheelController.shared.endWithoutApply()
                PlacementWheelController.shared.endWithoutApply()
                SelectorPanelController.shared.toggle()
            }
        }
        CarbonHotKeyCenter.shared.onSnap = { action, sizeIndex in
            Task { @MainActor in
                LayoutWheelController.shared.applyCarbonSnap(action, sizeIndex: sizeIndex)
            }
        }
        switch HotkeyMonitor.shared.start() {
        case .registered:
            AppSession.model.hotkeyStatus = "⌃⌥T"
            AppSession.model.refreshCarbonBindingStatuses()
        case .failed(let status):
            AppSession.model.hotkeyStatus = L10n.t(.hotkeyUnavailableStatus, "\(status)")
            AppSession.model.lastMessage = L10n.t(.hotkeyRegistrationFailed, "\(status)")
            AppSession.model.refreshCarbonBindingStatuses()
        }
        InputInterceptionController.shared.attach(model: AppSession.model)
        // Event tap always on (snaps + optional wheels). Arming gated by hold settings + master enable.
        if !AppSession.model.inputInterceptionSuspended, AppSession.model.masterEnabled {
            LayoutWheelController.shared.startMonitor()
            AppSession.model.refreshHotkeyStatusChip()
        } else if !AppSession.model.masterEnabled {
            HotkeyMonitor.shared.stop()
            AppSession.model.refreshHotkeyStatusChip()
        } else {
            AppSession.model.hotkeyStatus = L10n.t(.hotkeyStatusSuspended)
        }
        AppSession.model.setGreenButtonMaximizeEnabled(AppSession.model.greenButtonMaximizeEnabled)
        AppSession.model.restoreOrphanPeekSnapshotIfNeeded()
        AppSession.model.refreshCompetingWindowManagers()
        AppSession.model.refresh(force: true)
        AppSession.model.presentDiscoveryIfNeeded()
        if !AppSession.model.showUsageOnboarding, AppSession.model.daemonWantedByUsage {
            AppSession.model.ensureDaemon()
        }
        if CommandLine.arguments.contains("--show-selector") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                SelectorPanelController.shared.show()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        AppSession.model.stopSpaceMonitoring()
        HotkeyMonitor.shared.stop()
        LayoutWheelController.shared.stopMonitor()
        GreenButtonInterceptor.shared.stop()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // Recovery when the menu-bar icon was hidden (LockIME / Loop pattern).
        if !AppSession.model.menuBarIconVisible {
            AppSession.model.setMenuBarIconVisible(true)
        }
        return true
    }
}

struct MenuBarRoot: View {
    @Bindable var model: AppModel
    @Environment(\.openSettings) private var openSettings
    @State private var confirmStopPaving = false

    /// Text multiplier (⌘+ / ⌘−). Fonts and width scale; no `scaleEffect` (blurry, clipped).
    private var s: Double { model.panelTextScale }
    private let baseWidth: CGFloat = 360
    private let visibleDeskLimit = 4

    private var presentation: MenuPresentation {
        model.menuPresentation()
    }

    private var hasDeskRecipes: Bool {
        !model.deskRecipes.recipes.isEmpty
    }

    var body: some View {
        let menu = presentation
        return Group {
            if !model.accessibilityTrusted {
                unauthorizedMenu
            } else {
                normalMenu(menu)
            }
        }
        .padding(14)
        .frame(width: baseWidth * CGFloat(s))
        .disabled(model.isBusy)
        .focusable(false)
        .onAppear {
            SelectorPanelController.shared.attach(model: model)
            model.prepareSelectorPresentation()
            model.syncPlacementTargetToCurrentWindow()
            model.reloadDeskRecipes()
            model.refreshSecureInput()
            model.refreshCarbonBindingStatuses()
            model.refreshHotkeyStatusChip()
            model.reloadMenuBarIcon()
        }
        .id(model.ignoredAppsEpoch)
        .sheet(isPresented: $model.showDiscoverySheet) {
            ShortcutsSheet(model: model)
        }
        .sheet(isPresented: $model.showWorkspaceComposer) {
            WorkspaceComposerView(
                model: model,
                recipe: model.composerEditingRecipeID.flatMap { id in
                    model.deskRecipes.recipes.first(where: { $0.id == id })
                }
            )
        }
        .tileKitChrome(model.resolvedChrome)
        .id(model.languagePreference)
        .id(model.placementBindingsEpoch)
        .sheet(isPresented: $model.showDeskFill) {
            DeskFillView(model: model)
        }
        .alert(
            L10n.t(.usageConfirmTitle),
            isPresented: Binding(
                get: { model.usageConfirmManagedCount > 0 && !model.showUsageOnboarding },
                set: { if !$0 { model.cancelPendingUsagePreset() } }
            )
        ) {
            Button(L10n.t(.usageConfirmDisable), role: .destructive) {
                model.confirmPendingUsagePreset()
            }
            Button(L10n.t(.usageCancel), role: .cancel) {
                model.cancelPendingUsagePreset()
            }
        } message: {
            Text(L10n.t(.usageConfirmDetail, model.usageConfirmManagedCount))
        }
        .overlay(alignment: .bottom) {
            if model.undoToastVisible, model.canUndo {
                TileKitUndoToast(label: model.undoLabel) {
                    model.undoLastLayout()
                    model.undoToastVisible = false
                }
                .padding(.bottom, 10)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onKeyPress(keys: [.init("="), .init("+")]) { press in
            guard press.modifiers.contains(.command) else { return .ignored }
            model.increaseTextScale()
            return .handled
        }
        .onKeyPress(keys: [.init("-")]) { press in
            guard press.modifiers.contains(.command) else { return .ignored }
            model.decreaseTextScale()
            return .handled
        }
        .onKeyPress(keys: [.init("1"), .init("2"), .init("3")]) { press in
            let rows = presentation.paving.suggestions
            guard model.accessibilityTrusted,
                  model.showChangeSuggestions,
                  let ch = press.characters.first,
                  let rank = Int(String(ch)),
                  rows.indices.contains(rank - 1)
            else { return .ignored }
            applySuggestion(rows[rank - 1].kind)
            return .handled
        }
    }

    /// Rectangle-style unauthorized surface: authorize first, then Settings / Quit.
    private var unauthorizedMenu: some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
            TileKitErrorBanner(message: L10n.t(.menuBannerAccessibility)) {
                HStack(spacing: TileKitTheme.spaceS) {
                    Button(L10n.t(.menuAuthorizeOnly)) { model.openAccessibilitySettings() }
                    Button(L10n.t(.menuActionRelaunch)) { model.relaunchForAccessibility() }
                }
                .controlSize(.small)
            }
            Rectangle()
                .fill(TileKitTheme.border)
                .frame(height: 1)
            Button {
                NSApp.activate()
                openSettings()
            } label: {
                footerRow(title: L10n.t(.menuSettings), shortcut: "⌘,")
            }
            .buttonStyle(.plain)
            .keyboardShortcut(",", modifiers: .command)
            Button {
                model.stopDaemon()
                NSApp.terminate(nil)
            } label: {
                footerRow(title: L10n.t(.menuQuit), shortcut: "⌘Q")
            }
            .buttonStyle(.plain)
            .keyboardShortcut("q", modifiers: .command)
        }
    }

    private func normalMenu(_ menu: MenuPresentation) -> some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
            if showsAbnormalBanner {
                abnormalBanner
            }
            if model.showVerdictHeader {
                deskContextHeader(menu)
                currentWindowRow(menu)
            }
            if model.isBusy {
                HStack(spacing: TileKitTheme.spaceS) {
                    ProgressView().controlSize(.small)
                    Text(L10n.t(.menuBusy))
                        .font(TileKitTheme.captionFont(s))
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }
            if model.masterEnabled {
                if model.showChangeSuggestions {
                    pavingSection(menu)
                }
                if menu.placement.available || model.placeMenuStyle != .hidden {
                    placementSection(menu)
                }
                if model.showDesksSection, hasDeskRecipes {
                    desksSection
                }
            }
            Rectangle()
                .fill(TileKitTheme.border)
                .frame(height: 1)
            footerLinks
        }
    }

    // MARK: - Abnormal states only (normal state shows nothing)

    private var showsAbnormalBanner: Bool {
        (!model.daemonRunning && model.daemonWantedByUsage)
            || model.deskChrome == .unavailable
            || !model.lastError.isEmpty
            || model.inputInterceptionSuspended
            || model.secureInputActive
            || !model.carbonBindingFailures.isEmpty
    }

    @ViewBuilder
    private var abnormalBanner: some View {
        if !model.daemonRunning, model.daemonWantedByUsage {
            TileKitErrorBanner(message: L10n.t(.menuBannerDaemonStopped)) {
                Button(L10n.t(.menuActionStart)) { model.ensureDaemon() }
                    .controlSize(.small)
            }
        } else if model.inputInterceptionSuspended {
            TileKitErrorBanner(message: L10n.t(.menuBannerSuspended)) {
                Button(L10n.t(.menuActionResume)) { InputInterceptionController.shared.setSuspended(false) }
                    .controlSize(.small)
            }
        } else if model.secureInputActive {
            TileKitErrorBanner(
                message: L10n.t(.secureInputActiveBanner)
            ) { EmptyView() }
        } else if !model.carbonBindingFailures.isEmpty {
            // Provisional: only shows when RegisterEventHotKey fails (e.g. -9878).
            // Scenario B may show both apps succeed and both receive — needs prefs detect.
            TileKitErrorBanner(
                message: L10n.t(.bannerCarbonConflict, model.carbonBindingFailures.count)
            ) { EmptyView() }
        } else if case .unavailable = model.deskChrome {
            TileKitErrorBanner(message: UserFacingCopy.unavailableSpaces())
        } else if !model.lastError.isEmpty {
            TileKitErrorBanner(message: model.lastError)
        }
    }

    // MARK: - Desk + current window

    private func deskContextHeader(_ menu: MenuPresentation) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(nsImage: model.menuBarIcon)
                .renderingMode(.template)
                .foregroundStyle(TileKitTheme.accent)
                .padding(.top, 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: TileKitTheme.spaceS) {
                    Text(menu.desk.headline.capitalizedSentence)
                        .font(TileKitTheme.sectionFont(s))
                        .foregroundStyle(TileKitTheme.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 4)
                    headerActions(canPause: menu.desk.canPause)
                }
                // Untiled already puts the window count in the headline.
                if menu.desk.isManaged {
                    Text(menu.desk.windowCountLabel)
                        .font(TileKitTheme.captionFont(s))
                        .foregroundStyle(TileKitTheme.textSecondary)
                        .lineLimit(1)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(menu.desk.headline)
    }

    private func currentWindowRow(_ menu: MenuPresentation) -> some View {
        let current = menu.currentWindow
        let badgeKey: L10nKey = {
            switch current?.source {
            case .pin: return .mainSourcePinned
            case .app: return .mainSourceApp
            case .frontmost: return .mainSourceFollowed
            case .zorder, .none: return .mainSourceGuessed
            }
        }()
        let badge = L10n.t(badgeKey)
        let isGuessed = current?.source == .zorder || current == nil
        let badgeForeground = isGuessed ? TileKitTheme.warn : TileKitTheme.textSecondary
        let badgeBackground = isGuessed
            ? TileKitTheme.warn.opacity(0.16)
            : TileKitTheme.accent.opacity(0.12)
        let name = current?.displayName ?? "—"

        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "macwindow")
                .font(.system(size: 11 * s, weight: .semibold))
                .foregroundStyle(TileKitTheme.textSecondary)
                .frame(width: 14 * s)
                .accessibilityHidden(true)
            Text(name)
                .font(TileKitTheme.bodyFont(s).weight(.medium))
                .foregroundStyle(TileKitTheme.textPrimary)
                .lineLimit(1)
                .truncationMode(.middle)
            Text(badge)
                .font(TileKitTheme.captionFont(s).weight(.semibold))
                .foregroundStyle(badgeForeground)
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .background(badgeBackground, in: Capsule())
                .accessibilityLabel(badge)
            Spacer(minLength: 6)
            Menu {
                ForEach(menu.candidates, id: \.id) { candidate in
                    let selected = candidate.id == current?.id
                    Button {
                        model.pinWindowAsMain(id: candidate.id)
                    } label: {
                        HStack {
                            Text(candidateMenuLabel(candidate))
                            if selected {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
                if let owner = current?.ownerName, !owner.isEmpty {
                    Divider()
                    let ignored = IgnoredAppsStore.isIgnored(owner)
                    Button {
                        model.setCurrentWindowIgnored(!ignored)
                    } label: {
                        HStack {
                            Text(L10n.t(.menuNeverTileNamed, owner))
                            if ignored {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
                if current?.source == .pin || model.mainApp != nil {
                    Divider()
                    Button(L10n.t(.mainUnpin), role: .destructive) {
                        model.clearMainPreference()
                    }
                }
            } label: {
                trailingChevronRow(L10n.t(.mainChange), indented: false)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .buttonStyle(.plain)
            .disabled(menu.candidates.isEmpty)
            .help(L10n.t(.mainPinHint))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(name), \(badge)")
    }

    private func headerActions(canPause: Bool) -> some View {
        _ = canPause // Space pause lives under TILING → Arrêter le pavage; header controls master enable.
        let masterOn = model.masterEnabled
        return HStack(spacing: 2) {
            headerIconButton(
                symbol: "arrow.uturn.backward",
                help: model.canUndo ? L10n.t(.menuUndoHelp, model.undoLabel) : L10n.t(.menuUndoNothing),
                accessibility: L10n.t(.menuUndo),
                enabled: model.canUndo && !model.isBusy
            ) {
                model.undoLastLayout()
            }
            headerIconButton(
                symbol: "arrow.clockwise",
                help: L10n.t(.menuRescanDeskHelp),
                accessibility: L10n.t(.menuRescanDesk),
                enabled: !model.isBusy
            ) {
                model.rescanDesk()
            }
            headerIconButton(
                symbol: masterOn ? "pause.circle" : "play.circle",
                help: masterOn ? L10n.t(.menuMasterPauseHelp) : L10n.t(.menuMasterResumeHelp),
                accessibility: masterOn ? L10n.t(.menuPause) : L10n.t(.menuEnableTileKit),
                enabled: !model.isBusy
            ) {
                model.setMasterEnabled(!masterOn)
            }
        }
    }

    private func headerIconButton(
        symbol: String,
        help: String,
        accessibility: String,
        enabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13 * s))
                .foregroundStyle(TileKitTheme.textPrimary)
                .frame(width: 24 * s, height: 24 * s)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(!enabled)
        .help(help)
        .accessibilityLabel(accessibility)
    }

    private func candidateMenuLabel(_ window: WindowInfo) -> String {
        if let title = MainWindowService.truncatedTitle(window.title, limit: 36) {
            return "\(window.ownerName) — \(title)"
        }
        return window.ownerName
    }

    // MARK: - Paving

    private func sectionLabel(_ key: L10nKey) -> some View {
        Text(L10n.t(key).uppercased())
            .font(TileKitTheme.captionFont(s).weight(.bold))
            .foregroundStyle(TileKitTheme.textSecondary)
            .accessibilityAddTraits(.isHeader)
    }

    private func sectionLabelText(_ text: String) -> some View {
        Text(text.uppercased())
            .font(TileKitTheme.captionFont(s).weight(.bold))
            .foregroundStyle(TileKitTheme.textSecondary)
            .accessibilityAddTraits(.isHeader)
    }

    private func pavingSection(_ menu: MenuPresentation) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionLabel(.menuPavingSection)

            if model.previewWindowCount == 0 {
                Text(L10n.t(.menuNoWindows))
                    .font(TileKitTheme.bodyFont(s))
                    .foregroundStyle(TileKitTheme.textSecondary)
            } else {
                if let current = menu.paving.current {
                    pavingCurrentRow(current)
                } else if let untiled = menu.paving.untiledLabel {
                    Text(untiled)
                        .font(TileKitTheme.bodyFont(s))
                        .foregroundStyle(TileKitTheme.textSecondary)
                }

                if menu.paving.suggestions.isEmpty, menu.paving.current == nil {
                    Text(L10n.t(.menuNoOtherLayout))
                        .font(TileKitTheme.bodyFont(s))
                        .foregroundStyle(TileKitTheme.textSecondary)
                } else {
                    ForEach(menu.paving.suggestions, id: \.kind) { row in
                        pavingSuggestionRow(row)
                    }
                }
            }

            otherLayoutsMenu(menu)

            if menu.paving.showStop {
                if confirmStopPaving {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L10n.t(.menuStopPavingConfirm))
                            .font(TileKitTheme.captionFont(s))
                            .foregroundStyle(TileKitTheme.textSecondary)
                        HStack(spacing: TileKitTheme.spaceS) {
                            Button(L10n.t(.menuStopPavingConfirmAction), role: .destructive) {
                                model.off(all: false)
                                confirmStopPaving = false
                            }
                            .controlSize(.small)
                            Button(L10n.t(.menuStopPavingCancel)) {
                                confirmStopPaving = false
                            }
                            .controlSize(.small)
                        }
                    }
                    .padding(.vertical, 2)
                } else {
                    Button {
                        confirmStopPaving = true
                    } label: {
                        footerRow(title: L10n.t(.menuStopPaving), shortcut: "⌃⌥O")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.t(.menuStopPaving))
                }
            }
        }
    }

    private func pavingCurrentRow(_ row: MenuPresentation.PavingRow) -> some View {
        let glyph = LayoutMenuIcon.image(
            for: row.kind,
            windowCount: max(1, model.previewWindowCount),
            mainRatio: model.ratio
        )
        return HStack(spacing: 10) {
            Image(systemName: "checkmark")
                .font(.caption.weight(.semibold))
                .foregroundStyle(TileKitTheme.ok)
                .frame(width: 22 * s)
                .accessibilityHidden(true)
            Image(nsImage: glyph)
                .renderingMode(.template)
                .foregroundStyle(TileKitTheme.textPrimary)
                .frame(width: 22 * s, height: 14 * s)
                .accessibilityHidden(true)
            Text(row.label)
                .font(TileKitTheme.bodyFont(s).weight(.medium))
                .foregroundStyle(TileKitTheme.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 3)
        .accessibilityLabel(row.label)
        .accessibilityAddTraits(.isSelected)
    }

    private func pavingSuggestionRow(_ row: MenuPresentation.PavingRow) -> some View {
        let glyph = LayoutMenuIcon.image(
            for: row.kind,
            windowCount: max(1, model.previewWindowCount),
            mainRatio: model.ratio
        )
        let rank = row.rank ?? 0
        return Button {
            applySuggestion(row.kind)
        } label: {
            HStack(spacing: 10) {
                Image(nsImage: glyph)
                    .renderingMode(.template)
                    .foregroundStyle(TileKitTheme.textPrimary)
                    .frame(width: 22 * s, height: 14 * s)
                    .accessibilityHidden(true)
                Text(row.label)
                    .font(TileKitTheme.bodyFont(s).weight(.medium))
                    .foregroundStyle(TileKitTheme.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if rank > 0 {
                    Text("\(rank)")
                        .font(TileKitTheme.monoFont(s))
                        .foregroundStyle(TileKitTheme.textSecondary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(rank > 0 ? L10n.t(.menuKeyHelp, rank) : row.label)
        .accessibilityLabel(rank > 0 ? "\(row.label), \(L10n.t(.menuKeyHelp, rank))" : row.label)
    }

    // MARK: - Placement

    private func placementSection(_ menu: MenuPresentation) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionLabelText(menu.placement.sectionTitle)
            Text(L10n.t(.menuPlacementCycleHint))
                .font(TileKitTheme.captionFont(s))
                .foregroundStyle(TileKitTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(L10n.t(.menuPlacementCycleHint))

            if !menu.placement.available {
                Text(L10n.t(.menuNoActiveWindow))
                    .font(TileKitTheme.bodyFont(s))
                    .foregroundStyle(TileKitTheme.textSecondary)
            } else {
                placementCurrentRow(menu.placement)

                ForEach(menu.placement.suggestions, id: \.action) { row in
                    placementSuggestionRow(row)
                }

                allPlacementsMenu(enabled: model.placementTargetAvailable)
            }
        }
    }

    private func placementCurrentRow(_ placement: MenuPresentation.Placement) -> some View {
        HStack(spacing: 10) {
            if let action = placement.currentAction {
                Image(nsImage: PlacementMenuIcon.image(for: action))
                    .renderingMode(.template)
                    .foregroundStyle(TileKitTheme.textSecondary)
                    .frame(width: 18 * s, height: 12 * s)
                    .accessibilityHidden(true)
            } else {
                Color.clear.frame(width: 18 * s, height: 12 * s)
            }
            Text(placement.currentLabel)
                .font(TileKitTheme.bodyFont(s))
                .foregroundStyle(TileKitTheme.textSecondary)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 3)
        .accessibilityLabel(placement.currentLabel)
        .accessibilityAddTraits(.isSelected)
        .help(L10n.t(.menuPlacementCycleHint))
    }

    private func placementSuggestionRow(_ row: MenuPresentation.PlacementRow) -> some View {
        let shortcut = model.referenceShortcutLabel(for: row.action)
        let armed = model.referenceShortcutArmed(for: row.action)
        return Button {
            model.applyPlacementOnce(row.action)
        } label: {
            HStack(spacing: 10) {
                Image(nsImage: PlacementMenuIcon.image(for: row.action))
                    .renderingMode(.template)
                    .foregroundStyle(TileKitTheme.textPrimary)
                    .frame(width: 18 * s, height: 12 * s)
                    .accessibilityHidden(true)
                Text(row.label)
                    .font(TileKitTheme.bodyFont(s).weight(.medium))
                    .foregroundStyle(TileKitTheme.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if let shortcut {
                    Text(shortcut)
                        .font(TileKitTheme.monoFont(s))
                        .foregroundStyle(armed ? TileKitTheme.textSecondary : TileKitTheme.textSecondary.opacity(0.45))
                }
            }
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!model.placementTargetAvailable)
        .help(row.action.isHalfCycle ? L10n.t(.menuPlacementCycleHint) : (shortcut.map { "\(row.label) · \($0)" } ?? row.label))
        .accessibilityLabel(shortcut.map { "\(row.label), \($0)" } ?? row.label)
    }

    private func otherLayoutsMenu(_ menu: MenuPresentation) -> some View {
        let windowCount = model.previewWindowCount
        let activeKind: LayoutKind? = {
            if case .managed(let kind, _) = model.deskChrome { return kind }
            return nil
        }()
        let owner = menu.currentWindow?.ownerName
        let sections = LayoutReferenceMenuModel.sections(preferredEdge: model.resolvedMainEdge)
        return Menu {
            ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
                Section(L10n.t(section.titleKey)) {
                    ForEach(section.kinds, id: \.self) { kind in
                        layoutReferenceButton(
                            kind: kind,
                            owner: owner,
                            windowCount: windowCount,
                            isCurrent: activeKind == kind
                        )
                    }
                }
                if index < sections.count - 1 {
                    Divider()
                }
            }
            if !model.deskRecipes.recipes.isEmpty {
                Divider()
                Section(L10n.t(.menuRefDesks)) {
                    ForEach(model.deskRecipes.recipes.prefix(6)) { recipe in
                        Button(recipe.name) {
                            model.recallDeskRecipe(recipe)
                        }
                    }
                }
            }
            Divider()
            Button {
                SelectorPanelController.shared.show()
            } label: {
                referenceFooterLabel(L10n.t(.menuSeeAllLayouts), shortcut: "⌃⌥T", armed: true)
            }
            .keyboardShortcut("t", modifiers: [.control, .option])
        } label: {
            trailingChevronRow(L10n.t(.menuOtherLayoutsSubmenu), indented: false)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel(L10n.t(.menuOtherLayoutsSubmenu))
    }

    private func layoutReferenceButton(
        kind: LayoutKind,
        owner: String?,
        windowCount: Int,
        isCurrent: Bool
    ) -> some View {
        _ = owner // labels already resolve the current main via AppModel.menuLayoutLabel
        let enabled = LayoutReferenceMenuModel.isEnabled(kind, windowCount: windowCount)
        let label = model.menuLayoutLabel(for: kind).capitalizedSentence
        let reason = LayoutReferenceMenuModel.disableReason(kind, windowCount: windowCount)
        let glyph = LayoutMenuIcon.image(
            for: kind,
            windowCount: max(LayoutReferenceMenuModel.minimumWindowCount(for: kind), windowCount),
            mainRatio: model.ratio
        )
        return Button {
            applySuggestion(kind)
        } label: {
            Label {
                HStack {
                    if isCurrent {
                        Image(systemName: "checkmark")
                    }
                    Text(label)
                    Spacer(minLength: 12)
                }
            } icon: {
                Image(nsImage: glyph)
            }
        }
        .disabled(!enabled)
        .help(reason ?? label)
    }

    private func allPlacementsMenu(enabled: Bool) -> some View {
        let current = model.menuPresentation().placement.currentAction
        let sections = PlacementMenuModel.referenceSections
        return Menu {
            ForEach(Array(sections.enumerated()), id: \.offset) { index, group in
                ForEach(group.actions) { action in
                    placementReferenceButton(action, isCurrent: current == action)
                }
                if index < sections.count - 1 {
                    Divider()
                }
            }
            Divider()
            Button {
                model.showDiscoverySheet = true
            } label: {
                referenceFooterLabel(L10n.t(.menuSeeAllPlacements), shortcut: "⌃⌥⇧", armed: true)
            }
        } label: {
            trailingChevronRow(L10n.t(.menuAllPlacements), indented: false)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .disabled(!enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel(L10n.t(.menuAllPlacements))
    }

    private func placementReferenceButton(_ action: PlacementAction, isCurrent: Bool) -> some View {
        let label = PlacementApplyService.displayLabel(for: action)
        let shortcut = model.referenceShortcutLabel(for: action)
        let armed = model.referenceShortcutArmed(for: action)
        return Button {
            model.applyPlacementOnce(action)
        } label: {
            Label {
                HStack {
                    if isCurrent {
                        Image(systemName: "checkmark")
                    }
                    Text(label)
                    if let shortcut {
                        Spacer(minLength: 12)
                        Text(shortcut)
                            .font(.body.monospaced())
                            .foregroundStyle(armed ? .secondary : .tertiary)
                    }
                }
            } icon: {
                Image(nsImage: PlacementMenuIcon.image(for: action))
            }
        }
        .disabled(!model.placementTargetAvailable)
        .help(action.isHalfCycle ? L10n.t(.menuPlacementCycleHint) : label)
        .modifier(PlacementKeyEquivalentModifier(action: action))
    }

    private func referenceFooterLabel(_ title: String, shortcut: String, armed: Bool) -> some View {
        HStack {
            Text(title)
            Spacer(minLength: 12)
            Text(shortcut)
                .font(.body.monospaced())
                .foregroundStyle(armed ? .secondary : .tertiary)
        }
    }

    /// Submenu affordance: title leading, chevron trailing only (no system › on the left).
    private func trailingChevronRow(_ title: String, indented: Bool) -> some View {
        HStack(spacing: 8) {
            if indented {
                Color.clear.frame(width: 92 * s)
            }
            Text(title)
                .font(TileKitTheme.bodyFont(s).weight(.medium))
                .foregroundStyle(TileKitTheme.textPrimary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.forward")
                .font(.caption.weight(.semibold))
                .foregroundStyle(TileKitTheme.textSecondary)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityLabel(title)
    }

    // MARK: - Desks

    private var desksSection: some View {
        let recipes = model.deskRecipes.recipes
        return VStack(alignment: .leading, spacing: 6) {
            sectionLabel(.menuDesks)

            ForEach(recipes.prefix(visibleDeskLimit)) { recipe in
                Button {
                    model.recallDeskRecipe(recipe)
                } label: {
                    Text(recipe.name)
                        .font(TileKitTheme.bodyFont(s))
                        .foregroundStyle(TileKitTheme.textPrimary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            if recipes.count > visibleDeskLimit {
                Button {
                    model.openWorkspaceComposer()
                } label: {
                    Text(L10n.t(.menuAllDesks))
                        .font(TileKitTheme.bodyFont(s))
                        .foregroundStyle(TileKitTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// `upsert` matches by name: never overwrite an existing recipe silently.
    private func uniqueDeskName(base: String) -> String {
        let existing = Set(model.deskRecipes.recipes.map { $0.name.lowercased() })
        let trimmed = base.trimmingCharacters(in: .whitespacesAndNewlines)
        let root = trimmed.isEmpty ? L10n.t(.menuDesks) : trimmed
        if !existing.contains(root.lowercased()) { return root }
        var index = 2
        while existing.contains("\(root) (\(index))".lowercased()) { index += 1 }
        return "\(root) (\(index))"
    }

    // MARK: - Footer

    private var footerLinks: some View {
        VStack(alignment: .leading, spacing: 6) {
            Menu {
                Button(L10n.t(.menuCompose)) { model.openWorkspaceComposer() }
                Button(L10n.t(.menuFill)) { model.startDeskFill() }
                Divider()
                Button(L10n.t(.menuSaveCurrent)) {
                    model.saveDeskRecipe(name: uniqueDeskName(base: model.deskTitle))
                }
            } label: {
                trailingChevronRow(L10n.t(.menuNewDesk), indented: false)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                NSApp.activate()
                openSettings()
            } label: {
                footerRow(title: L10n.t(.menuSettings), shortcut: "⌘,")
            }
            .buttonStyle(.plain)
            .keyboardShortcut(",", modifiers: .command)

            Button {
                model.stopDaemon()
                NSApp.terminate(nil)
            } label: {
                footerRow(title: L10n.t(.menuQuit), shortcut: "⌘Q")
            }
            .buttonStyle(.plain)
            .keyboardShortcut("q", modifiers: .command)
        }
    }

    private func footerRow(title: String, shortcut: String) -> some View {
        HStack {
            Text(title)
                .font(TileKitTheme.bodyFont(s))
                .foregroundStyle(TileKitTheme.textPrimary)
            Spacer()
            Text(shortcut)
                .font(TileKitTheme.monoFont(s))
                .foregroundStyle(TileKitTheme.textSecondary)
        }
        .contentShape(Rectangle())
    }

    private func applySuggestion(_ kind: LayoutKind) {
        guard !model.isBusy else { return }
        model.focusedKind = kind
        Task { _ = await model.applyAsync(kind) }
    }
}

private extension String {
    /// Capitalize first letter only (French intention labels stay lowercase in the catalog).
    var capitalizedSentence: String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }
}

/// Maps Rectangle-style placement chords onto SwiftUI `Menu` key equivalents
/// so they fire while the submenu has focus (Carbon is muted in menu mode).
private struct PlacementKeyEquivalentModifier: ViewModifier {
    let action: PlacementAction

    func body(content: Content) -> some View {
        switch action {
        case .leftHalf:
            content.keyboardShortcut(.leftArrow, modifiers: [.control, .option])
        case .rightHalf:
            content.keyboardShortcut(.rightArrow, modifiers: [.control, .option])
        case .topHalf:
            content.keyboardShortcut(.upArrow, modifiers: [.control, .option])
        case .bottomHalf:
            content.keyboardShortcut(.downArrow, modifiers: [.control, .option])
        case .maximize:
            content.keyboardShortcut("z", modifiers: [.control, .option])
        case .center:
            content.keyboardShortcut("c", modifiers: [.control, .option])
        case .topLeft:
            content.keyboardShortcut("u", modifiers: [.control, .option])
        case .topRight:
            content.keyboardShortcut("i", modifiers: [.control, .option])
        case .bottomLeft:
            content.keyboardShortcut("j", modifiers: [.control, .option])
        case .bottomRight:
            content.keyboardShortcut("k", modifiers: [.control, .option])
        case .firstThird:
            content.keyboardShortcut("e", modifiers: [.control, .option])
        case .centerThird:
            content.keyboardShortcut("f", modifiers: [.control, .option])
        case .lastThird:
            content.keyboardShortcut("g", modifiers: [.control, .option])
        case .tileColumns, .tileRows, .tileAll:
            content
        }
    }
}
