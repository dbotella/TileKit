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
        HotkeyMonitor.shared.setHandler {
            // Cancel any in-flight wheel so ⌃⌥T never also applies a layout on release.
            ModifierHoldMonitor.shared.notePanelChord()
            Task { @MainActor in
                LayoutWheelController.shared.endWithoutApply()
                PlacementWheelController.shared.endWithoutApply()
                SelectorPanelController.shared.toggle()
            }
        }
        switch HotkeyMonitor.shared.start() {
        case .registered:
            AppSession.model.hotkeyStatus = "⌃⌥T"
        case .failed(let status):
            AppSession.model.hotkeyStatus = "hotkey unavailable (\(status))"
            AppSession.model.lastMessage = "Control-Option-T registration failed (status \(status))"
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

    private var changeSuggestions: [LayoutKind] {
        Array(model.suggestedKinds.prefix(3)).filter { kind in
            if case .managed(let active, _) = model.deskChrome {
                return kind != active
            }
            return true
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
            if showsAbnormalBanner {
                abnormalBanner
            }
            if model.placeMenuStyle == .expandedTop {
                placementNativeMenus
            }
            if model.showVerdictHeader {
                verdictHeader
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
                changeSection
            }
            if model.placeMenuStyle != .expandedTop {
                placementNativeMenus
            }
            if model.showDesksSection {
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
                  changeSuggestions.indices.contains(rank - 1)
            else { return .ignored }
            applySuggestion(changeSuggestions[rank - 1])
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
                    if case .managed(_, let policy) = model.deskChrome {
                        let label = UserFacingCopy.daemonPolicy(policy)
                        Label(label, systemImage: "checkmark.circle.fill")
                            .labelStyle(.titleAndIcon)
                            .font(TileKitTheme.captionFont(s).weight(.semibold))
                            .foregroundStyle(TileKitTheme.ok)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(TileKitTheme.ok.opacity(0.14), in: Capsule())
                            .fixedSize()
                    }
                }
                HStack(alignment: .center, spacing: TileKitTheme.spaceS) {
                    Text(verdictSubtitle)
                        .font(TileKitTheme.captionFont(s))
                        .foregroundStyle(TileKitTheme.textSecondary)
                        .lineLimit(2)
                    Spacer(minLength: 4)
                    headerActions
                }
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
        var parts = [UserFacingCopy.windowCount(model.previewWindowCount)]
        if isManaged {
            parts.append(model.mainWindowDetailLine)
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - Change

    private func sectionLabel(_ key: L10nKey) -> some View {
        Text(L10n.t(key).uppercased())
            .font(TileKitTheme.captionFont(s).weight(.bold))
            .foregroundStyle(TileKitTheme.textSecondary)
            .accessibilityAddTraits(.isHeader)
    }

    private var changeSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionLabel(.menuChange)

            if model.previewWindowCount == 0 {
                Text(L10n.t(.menuNoWindows))
                    .font(TileKitTheme.bodyFont(s))
                    .foregroundStyle(TileKitTheme.textSecondary)
            } else if changeSuggestions.isEmpty {
                Text(L10n.t(.menuNoOtherLayout))
                    .font(TileKitTheme.bodyFont(s))
                    .foregroundStyle(TileKitTheme.textSecondary)
            } else {
                ForEach(Array(changeSuggestions.enumerated()), id: \.element) { index, kind in
                    changeRow(kind: kind, rank: index + 1)
                }
            }
        }
    }

    private func changeRow(kind: LayoutKind, rank: Int) -> some View {
        let thumb = model.displayThumbnail(for: kind)
        let label = model.intentLabel(for: kind).capitalizedSentence
        return Button {
            applySuggestion(kind)
        } label: {
            HStack(spacing: 10) {
                LayoutGlyphView(
                    thumbnail: thumb,
                    isSelected: false,
                    isFocused: false,
                    aspectWidthOverHeight: model.workAreaAspect
                )
                .frame(width: 56 * s, height: 36 * s)
                Text(label)
                    .font(TileKitTheme.bodyFont(s).weight(.medium))
                    .foregroundStyle(TileKitTheme.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                keyCap("\(rank)")
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(L10n.t(.menuKeyHelp, rank))
        .accessibilityLabel("\(label), \(L10n.t(.menuKeyHelp, rank))")
    }

    private func keyCap(_ text: String) -> some View {
        Text(text)
            .font(TileKitTheme.monoFont(s))
            .foregroundStyle(TileKitTheme.textSecondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(TileKitTheme.mutedFill, in: RoundedRectangle(cornerRadius: TileKitTheme.keyCapRadius))
            .accessibilityHidden(true)
    }

    // MARK: - Native placement menus (Rectangle-style)

    @ViewBuilder
    private var placementNativeMenus: some View {
        VStack(alignment: .leading, spacing: 6) {
            if model.showPlacementInMenu {
                placeWindowMenu
            }
            if model.showPaveMenu {
                paveWindowsMenu
            }
        }
    }

    private var placeWindowMenu: some View {
        let groups = PlacementMenuModel.placeWindowGroups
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
            menuDisclosureLabel(L10n.t(.menuPlaceWindow))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .disabled(!model.placementTargetAvailable)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var paveWindowsMenu: some View {
        Menu {
            ForEach(PlacementMenuModel.paveWindowActions) { action in
                placementMenuButton(action)
            }
        } label: {
            menuDisclosureLabel(L10n.t(.menuPaveWindows))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .disabled(!model.placementTargetAvailable)
        .fixedSize(horizontal: false, vertical: true)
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

    private func menuDisclosureLabel(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(TileKitTheme.bodyFont(s).weight(.medium))
                .foregroundStyle(TileKitTheme.textPrimary)
            Spacer(minLength: 8)
            Image(systemName: "chevron.forward")
                .font(.caption.weight(.semibold))
                .foregroundStyle(TileKitTheme.textSecondary)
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

            Menu {
                Button(L10n.t(.menuCompose)) { model.openWorkspaceComposer() }
                Button(L10n.t(.menuFill)) { model.startDeskFill() }
                Divider()
                Button(L10n.t(.menuSaveCurrent)) {
                    model.saveDeskRecipe(name: uniqueDeskName(base: model.deskTitle))
                }
            } label: {
                Text(L10n.t(.menuNewDesk))
                    .font(TileKitTheme.bodyFont(s).weight(.medium))
                    .foregroundStyle(TileKitTheme.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize(horizontal: false, vertical: true)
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
            Button {
                SelectorPanelController.shared.show()
            } label: {
                footerRow(title: L10n.t(.menuAllLayouts), shortcut: "⌃⌥T")
            }
            .buttonStyle(.plain)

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


