import AppKit
import SwiftUI
import TileKit

@main
struct TileKitAppMain: App {
    @State private var model = AppSession.model
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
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
            AppSession.model.hotkeyStatus = "hotkey unavailable (\(status))"
            AppSession.model.lastMessage = "Control-Option-T registration failed (status \(status))"
            AppSession.model.refreshCarbonBindingStatuses()
        }
        InputInterceptionController.shared.attach(model: AppSession.model)
        // Event tap always on (snaps + optional wheels). Arming gated by hold settings.
        if !AppSession.model.inputInterceptionSuspended {
            LayoutWheelController.shared.startMonitor()
            AppSession.model.refreshHotkeyStatusChip()
        } else {
            AppSession.model.hotkeyStatus = "suspendu"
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
}

struct MenuBarRoot: View {
    @Bindable var model: AppModel
    @Environment(\.openSettings) private var openSettings

    /// Text multiplier (⌘+ / ⌘−). Fonts and width scale; no `scaleEffect` (blurry, clipped).
    private var s: Double { model.panelTextScale }
    private let baseWidth: CGFloat = 360
    private let visibleDeskLimit = 4

    /// Up to 3 suggestions; when managed, keep the active layout so it can show a checkmark.
    private var paveSuggestions: [LayoutKind] {
        var kinds = Array(model.suggestedKinds.prefix(3))
        if case .managed(let active, _) = model.deskChrome {
            if let idx = kinds.firstIndex(of: active) {
                if idx != 0 {
                    kinds.remove(at: idx)
                    kinds.insert(active, at: 0)
                }
            } else {
                kinds.insert(active, at: 0)
                kinds = Array(kinds.prefix(3))
            }
        }
        return kinds
    }

    private var hasDeskRecipes: Bool {
        !model.deskRecipes.recipes.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
            if showsAbnormalBanner {
                abnormalBanner
            }
            if model.showVerdictHeader {
                verdictHeader
                mainWindowSection
            }
            if model.isBusy {
                HStack(spacing: TileKitTheme.spaceS) {
                    ProgressView().controlSize(.small)
                    Text(L10n.t(.menuBusy))
                        .font(TileKitTheme.captionFont(s))
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }
            if model.showChangeSuggestions {
                paveSection
            }
            if model.placeMenuStyle != .hidden {
                placeWindowMenu
            }
            if model.showDesksSection, hasDeskRecipes {
                desksSection
            }
            Rectangle()
                .fill(TileKitTheme.border)
                .frame(height: 1)
            footerLinks
        }
        .padding(14)
        .frame(width: baseWidth * CGFloat(s))
        .disabled(model.isBusy)
        .focusable(false)
        .onAppear {
            SelectorPanelController.shared.attach(model: model)
            model.capturePlacementTarget()
            model.prepareSelectorPresentation()
            model.reloadDeskRecipes()
            model.refreshSecureInput()
            model.refreshCarbonBindingStatuses()
            model.refreshHotkeyStatusChip()
        }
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
            guard model.showChangeSuggestions,
                  let ch = press.characters.first,
                  let rank = Int(String(ch)),
                  paveSuggestions.indices.contains(rank - 1)
            else { return .ignored }
            applySuggestion(paveSuggestions[rank - 1])
            return .handled
        }
    }

    // MARK: - Abnormal states only (normal state shows nothing)

    private var showsAbnormalBanner: Bool {
        !model.accessibilityTrusted
            || (!model.daemonRunning && model.daemonWantedByUsage)
            || model.deskChrome == .unavailable
            || !model.lastError.isEmpty
            || model.inputInterceptionSuspended
            || model.secureInputActive
            || !model.carbonBindingFailures.isEmpty
    }

    @ViewBuilder
    private var abnormalBanner: some View {
        if !model.accessibilityTrusted {
            TileKitErrorBanner(message: L10n.t(.menuBannerAccessibility)) {
                HStack(spacing: TileKitTheme.spaceS) {
                    Button(L10n.t(.menuActionOpenSettings)) { model.openAccessibilitySettings() }
                    Button(L10n.t(.menuActionRelaunch)) { model.relaunchForAccessibility() }
                }
                .controlSize(.small)
            }
        } else if !model.daemonRunning, model.daemonWantedByUsage {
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
                message: "Saisie sécurisée active — maintiens indisponibles (snaps Carbon OK)"
            ) { EmptyView() }
        } else if !model.carbonBindingFailures.isEmpty {
            // Provisional: only shows when RegisterEventHotKey fails (e.g. -9878).
            // Scenario B may show both apps succeed and both receive — needs prefs detect.
            TileKitErrorBanner(
                message: "\(model.carbonBindingFailures.count) raccourci(s) Carbon en conflit (souvent Rectangle)"
            ) { EmptyView() }
        } else if case .unavailable = model.deskChrome {
            TileKitErrorBanner(message: UserFacingCopy.unavailableSpaces())
        } else if !model.lastError.isEmpty {
            TileKitErrorBanner(message: model.lastError)
        }
    }

    // MARK: - Verdict

    private var verdictHeader: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(nsImage: model.menuBarIcon)
                .renderingMode(.template)
                .foregroundStyle(TileKitTheme.accent)
                .padding(.top, 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: TileKitTheme.spaceS) {
                    Text(verdictTitle)
                        .font(TileKitTheme.sectionFont(s))
                        .foregroundStyle(TileKitTheme.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 4)
                    headerActions
                }
                Text(verdictSubtitle)
                    .font(TileKitTheme.captionFont(s))
                    .foregroundStyle(TileKitTheme.textSecondary)
                    .lineLimit(1)
            }
        }
    }

    /// Undo / disable: icon buttons with a real 24 pt hit area, side by side.
    private var headerActions: some View {
        HStack(spacing: 2) {
            headerIconButton(
                symbol: "arrow.uturn.backward",
                help: model.canUndo ? L10n.t(.menuUndoHelp, model.undoLabel) : L10n.t(.menuUndoNothing),
                accessibility: L10n.t(.menuUndo),
                enabled: model.canUndo && !model.isBusy
            ) {
                model.undoLastLayout()
            }
            headerIconButton(
                symbol: "pause.circle",
                help: L10n.t(.menuPauseHelp),
                accessibility: L10n.t(.menuPause),
                enabled: !model.isBusy && isManaged
            ) {
                model.off(all: false)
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

    private var isManaged: Bool {
        if case .managed = model.deskChrome { return true }
        return false
    }

    private var verdictTitle: String {
        switch model.deskChrome {
        case .managed(let kind, _):
            return "\(model.deskTitle) · \(model.intentLabel(for: kind).capitalizedSentence)"
        case .unmanaged:
            return "\(model.deskTitle) · \(L10n.t(.menuUnmanaged))"
        case .daemonStopped:
            return "\(model.deskTitle) · \(L10n.t(.daemonStopped))"
        case .unavailable:
            return "\(model.deskTitle) · \(L10n.t(.spacesUnavailable))"
        }
    }

    private var verdictSubtitle: String {
        UserFacingCopy.windowCount(model.previewWindowCount)
    }

    // MARK: - Main window (diagnostic + pin)

    private var mainWindowSection: some View {
        let status = model.mainWindowStatus
        let labelKey: L10nKey = status.isManaged ? .mainMenuLabel : .mainWouldBeLabel
        let window = status.window
        let titleBit = MainWindowService.truncatedTitle(window?.title).map { " — « \($0) »" } ?? ""
        let name = window.map { "\($0.ownerName)\(titleBit)" } ?? "—"
        let badge = L10n.t(status.sourceBadgeKey)
        let badgeForeground = status.isGuessed ? TileKitTheme.warn : TileKitTheme.textSecondary
        let badgeBackground = status.isGuessed
            ? TileKitTheme.warn.opacity(0.16)
            : TileKitTheme.accent.opacity(0.12)

        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(L10n.t(labelKey))
                    .font(TileKitTheme.captionFont(s).weight(.semibold))
                    .foregroundStyle(TileKitTheme.textSecondary)
                    .frame(width: 92 * s, alignment: .leading)
                Text(name)
                    .font(TileKitTheme.bodyFont(s))
                    .foregroundStyle(TileKitTheme.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 6)
                Text(badge)
                    .font(TileKitTheme.captionFont(s).weight(.semibold))
                    .foregroundStyle(badgeForeground)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(badgeBackground, in: Capsule())
                    .accessibilityLabel(badge)
            }

            Menu {
                ForEach(status.candidates, id: \.id) { candidate in
                    let selected = candidate.id == window?.id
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
                if status.resolved.source == .pin || model.mainApp != nil {
                    Divider()
                    Button(L10n.t(.mainUnpin), role: .destructive) {
                        model.clearMainPreference()
                    }
                }
            } label: {
                trailingChevronRow(L10n.t(.mainChange), indented: true)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize(horizontal: false, vertical: true)
            .disabled(status.candidates.isEmpty)
            .help(L10n.t(.mainPinHint))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(L10n.t(labelKey)) \(name), \(badge)")
    }

    private func candidateMenuLabel(_ window: WindowInfo) -> String {
        if let title = MainWindowService.truncatedTitle(window.title, limit: 36) {
            return "\(window.ownerName) — \(title)"
        }
        return window.ownerName
    }

    // MARK: - Pave / change layout

    private func sectionLabel(_ key: L10nKey) -> some View {
        Text(L10n.t(key).uppercased())
            .font(TileKitTheme.captionFont(s).weight(.bold))
            .foregroundStyle(TileKitTheme.textSecondary)
            .accessibilityAddTraits(.isHeader)
    }

    private var paveSection: some View {
        let sectionKey: L10nKey = isManaged ? .menuChangeLayout : .menuPaveDesk
        let activeKind: LayoutKind? = {
            if case .managed(let kind, _) = model.deskChrome { return kind }
            return nil
        }()
        return VStack(alignment: .leading, spacing: 6) {
            sectionLabel(sectionKey)

            if model.previewWindowCount == 0 {
                Text(L10n.t(.menuNoWindows))
                    .font(TileKitTheme.bodyFont(s))
                    .foregroundStyle(TileKitTheme.textSecondary)
            } else if paveSuggestions.isEmpty {
                Text(L10n.t(.menuNoOtherLayout))
                    .font(TileKitTheme.bodyFont(s))
                    .foregroundStyle(TileKitTheme.textSecondary)
            } else {
                ForEach(Array(paveSuggestions.enumerated()), id: \.element) { index, kind in
                    paveRow(
                        kind: kind,
                        rank: index + 1,
                        isCurrent: activeKind == kind
                    )
                }
            }

            Button {
                SelectorPanelController.shared.show()
            } label: {
                footerRow(title: L10n.t(.menuOtherLayouts), shortcut: "⌃⌥T")
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.t(.menuOtherLayouts))

            if isManaged {
                Button {
                    model.off(all: false)
                } label: {
                    footerRow(title: L10n.t(.menuStopPaving), shortcut: "⌃⌥O")
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.t(.menuStopPaving))
            }
        }
    }

    private func paveRow(kind: LayoutKind, rank: Int, isCurrent: Bool) -> some View {
        let label = model.menuLayoutLabel(for: kind).capitalizedSentence
        let glyph = LayoutMenuIcon.image(
            for: kind,
            windowCount: max(1, model.previewWindowCount),
            mainRatio: model.ratio
        )
        return Button {
            applySuggestion(kind)
        } label: {
            HStack(spacing: 10) {
                Image(nsImage: glyph)
                    .renderingMode(.template)
                    .foregroundStyle(TileKitTheme.textPrimary)
                    .frame(width: 22 * s, height: 14 * s)
                    .accessibilityHidden(true)
                Text(label)
                    .font(TileKitTheme.bodyFont(s).weight(.medium))
                    .foregroundStyle(TileKitTheme.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if isCurrent {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(TileKitTheme.ok)
                        .accessibilityLabel(L10n.t(.menuChangeLayout))
                }
                Text("\(rank)")
                    .font(TileKitTheme.monoFont(s))
                    .foregroundStyle(TileKitTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(L10n.t(.menuKeyHelp, rank))
        .accessibilityLabel("\(label), \(L10n.t(.menuKeyHelp, rank))")
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }

    // MARK: - Place window (Rectangle-style)

    private var placeWindowMenu: some View {
        let groups = PlacementMenuModel.placeWindowGroups
        let targetName = model.placementTargetOwnerName
        let title = targetName.map { L10n.t(.menuPlaceNamed, $0) } ?? L10n.t(.menuNoActiveWindow)
        return Menu {
            ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
                if group.kind == .thirds {
                    Menu(L10n.t(.menuThirds)) {
                        ForEach(group.actions) { action in
                            placementMenuButton(action)
                        }
                    }
                } else {
                    ForEach(group.actions) { action in
                        placementMenuButton(action)
                    }
                }
                if index < groups.count - 1 {
                    Divider()
                }
            }
        } label: {
            trailingChevronRow(title, indented: false)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .disabled(!model.placementTargetAvailable || targetName == nil)
        .fixedSize(horizontal: false, vertical: true)
        .help(targetName == nil ? L10n.t(.menuNoActiveWindow) : title)
        .accessibilityLabel(title)
    }

    private func placementMenuButton(_ action: PlacementAction) -> some View {
        let label = PlacementApplyService.displayLabel(for: action)
        let shortcut = model.menuShortcutLabel(for: action)
        return Button {
            model.applyPlacementOnce(action)
        } label: {
            Label {
                HStack {
                    Text(label)
                    if let shortcut {
                        Spacer(minLength: 12)
                        Text(shortcut)
                            .font(.body.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
            } icon: {
                Image(nsImage: PlacementMenuIcon.image(for: action))
            }
        }
        .disabled(!model.placementTargetAvailable)
        .help(action.tilectlOnceCommand ?? label)
    }

    private func trailingChevronRow(_ title: String, indented: Bool) -> some View {
        HStack {
            if indented {
                Spacer().frame(width: 92 * s)
            }
            Text(title)
                .font(TileKitTheme.bodyFont(s).weight(.medium))
                .foregroundStyle(TileKitTheme.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 8)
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
            .fixedSize(horizontal: false, vertical: true)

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
