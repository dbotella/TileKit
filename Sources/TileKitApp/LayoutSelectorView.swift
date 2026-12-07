import SwiftUI
import TileKit

struct LayoutSelectorView: View {
    @Bindable var model: AppModel
    var onPick: ((LayoutKind) -> Void)? = nil
    var compact: Bool = false
    var onDismiss: (() -> Void)? = nil
    /// When false, the host already shows `SuggestedLayoutsList` (menu bar).
    var showSuggestedList: Bool = true
    var showChrome: Bool = true
    var showCurrentCard: Bool = false
    var excludeSuggestedFromCategories: Bool = false
    var compactSuggestedRow: Bool = false

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: 8),
        count: SelectorLayoutMetrics.gridColumnCount
    )

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 10 : 12) {
            if showChrome {
                header
                statusRow
            }
            if !model.lastError.isEmpty {
                errorBanner
            }
            if model.previewWindowCount == 0, model.accessibilityTrusted, model.lastError.isEmpty {
                TileKitEmptyState(
                    symbol: "rectangle.dashed",
                    title: L10n.t(.selectorNothingToTile),
                    detail: L10n.t(.selectorNothingToTileDetail)
                )
                .frame(maxHeight: 140)
            }
            if model.isBusy {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text(operationStatusText)
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }
            if showCurrentCard {
                CurrentLayoutCard(model: model, showActions: true)
            }
            if showSuggestedList {
                SuggestedLayoutsList(
                    model: model,
                    onPick: onPick,
                    showStatusLabels: false,
                    showKeyCaps: !compactSuggestedRow,
                    compactRow: compactSuggestedRow
                )
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(orderedCategories, id: \.self) { category in
                            categorySection(category)
                        }
                    }
                }
                .frame(minHeight: compact ? 180 : 240, maxHeight: .infinity)
                .onChange(of: model.focusedKind) { _, kind in
                    guard let kind else { return }
                    withAnimation(.easeInOut(duration: 0.12)) {
                        proxy.scrollTo(kind, anchor: .center)
                    }
                }
            }
            if !compact {
                controls
            }
            footer
        }
        .padding(compact ? 12 : 16)
        .frame(width: (compact ? 500 : SelectorLayoutMetrics.panelWidth) * CGFloat(model.panelTextScale))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: showChrome ? 14 : 0, style: .continuous)
                .fill(TileKitTheme.panelBackground)
        )
        .focusable()
        .onAppear {
            model.prepareSelectorPresentation()
        }
        .sheet(isPresented: $model.showDiscoverySheet) {
            ShortcutsSheet(model: model)
        }
        .sheet(isPresented: $model.showDeskFill) {
            DeskFillView(model: model)
        }
        .environment(\.tkTextScale, model.panelTextScale)
        .onChange(of: model.panelTextScale) { _, _ in
            SelectorPanelController.shared.relayoutIfVisible()
        }
        .tileKitChrome(model.resolvedChrome)
        .disabled(model.isBusy)
        // Esc outside `.disabled` so a busy apply never traps the panel.
        .onExitCommand {
            onDismiss?()
        }
        .onKeyPress(.escape) {
            onDismiss?()
            return .handled
        }
        .onKeyPress(.return) {
            applyFocused()
            return .handled
        }
        .onKeyPress(keys: [.leftArrow]) { press in
            if press.modifiers.contains(.option) {
                model.focusMain(edge: .left)
            } else {
                model.moveFocus(dx: -1, dy: 0)
            }
            return .handled
        }
        .onKeyPress(keys: [.rightArrow]) { press in
            if press.modifiers.contains(.option) {
                model.focusMain(edge: .right)
            } else {
                model.moveFocus(dx: 1, dy: 0)
            }
            return .handled
        }
        .onKeyPress(keys: [.upArrow]) { press in
            if press.modifiers.contains(.option) {
                // ⌥↑ = choose which app gets the large / central pane.
                model.cycleMainApp(forward: false)
            } else {
                model.moveFocus(dx: 0, dy: -1)
            }
            return .handled
        }
        .onKeyPress(keys: [.downArrow]) { press in
            if press.modifiers.contains(.option) {
                model.cycleMainApp(forward: true)
            } else {
                model.moveFocus(dx: 0, dy: 1)
            }
            return .handled
        }
        .onKeyPress(keys: [.init("h")]) { _ in
            model.moveFocus(dx: -1, dy: 0)
            return .handled
        }
        .onKeyPress(keys: [.init("l")]) { _ in
            model.moveFocus(dx: 1, dy: 0)
            return .handled
        }
        .onKeyPress(keys: [.init("j")]) { _ in
            model.focusNext(step: 1)
            return .handled
        }
        .onKeyPress(keys: [.init("k")]) { _ in
            model.focusNext(step: -1)
            return .handled
        }
        .onKeyPress(keys: [.init("1")]) { _ in
            applySuggestion(rank: 0)
            return .handled
        }
        .onKeyPress(keys: [.init("2")]) { _ in
            applySuggestion(rank: 1)
            return .handled
        }
        .onKeyPress(keys: [.init("3")]) { _ in
            applySuggestion(rank: 2)
            return .handled
        }
        .onKeyPress(keys: [.init("r")]) { _ in
            model.cycleFocusedRatio()
            return .handled
        }
        .onKeyPress(keys: [.init("?")]) { _ in
            model.showDiscoverySheet = true
            return .handled
        }
        .onKeyPress(keys: [.init("/")]) { press in
            if press.modifiers.contains(.command) {
                model.showDiscoverySheet = true
                return .handled
            }
            return .ignored
        }
    }

    private var orderedCategories: [LayoutCategory] {
        LayoutCategory.allCases.filter { category in
            layouts(in: category).isEmpty == false
        }
    }

    private func layouts(in category: LayoutCategory) -> [LayoutKind] {
        let all = SelectorLayoutMetrics.layouts(in: category)
        guard excludeSuggestedFromCategories else { return all }
        let suggested = Set(model.suggestedKinds.prefix(3))
        return all.filter { !suggested.contains($0) }
    }

    private var suggestionRanks: [LayoutKind: Int] {
        Dictionary(
            uniqueKeysWithValues: model.suggestedKinds.prefix(3).enumerated().map { ($0.element, $0.offset + 1) }
        )
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: model.previewWindowCount > 0 ? "rectangle.split.3x3.fill" : "rectangle.dashed")
                .foregroundStyle(model.previewWindowCount > 0 ? TileKitTheme.accent : .secondary)
                .tkFont(.body)
            VStack(alignment: .leading, spacing: 2) {
                Text(headline)
                    .tkFont(.body, weight: .semibold)
                Text(subhead)
                    .tkFont(.callout)
                    .foregroundStyle(TileKitTheme.textSecondary)
            }
            Spacer(minLength: 8)
            TileKitStatusPill(
                title: model.daemonRunning ? "Daemon" : L10n.t(.selectorDaemonStopped),
                kind: model.daemonRunning ? .ok : .warn,
                symbol: model.daemonRunning ? "bolt.horizontal.circle.fill" : "bolt.horizontal.circle"
            )
        }
    }

    private var statusRow: some View {
        Text(model.daemonRunning
             ? L10n.t(.selectorDaemonActive, UserFacingCopy.daemonPolicy(model.activePolicy))
             : L10n.t(.selectorDaemonStopped))
            .tkFont(.caption)
            .foregroundStyle(TileKitTheme.textSecondary)
    }

    private var operationStatusText: String {
        switch model.operationState.phase {
        case .connecting: return L10n.t(.selectorConnecting)
        case .applying: return L10n.t(.selectorApplying)
        case .verifying: return L10n.t(.selectorVerifying)
        default: return L10n.t(.selectorBusy)
        }
    }

    private var headline: String {
        let n = model.previewWindowCount
        if n == 0 { return L10n.t(.selectorNoWindows) }
        return n == 1 ? L10n.t(.selectorOneWindow) : L10n.t(.selectorManyWindows, n)
    }

    private var subhead: String {
        KeybindingCatalog.selectorHint(
            usesPrimaryPane: model.focusedUsesPrimaryPane,
            chrome: WheelKeyboardLayout.currentChrome()
        )
    }

    private var errorBanner: some View {
        TileKitErrorBanner(message: model.lastError) {
            if !model.accessibilityTrusted {
                HStack(spacing: 8) {
                    Button(L10n.t(.selectorOpenAccessibility)) {
                        model.openAccessibilitySettings()
                    }
                    Button(L10n.t(.selectorRecheck)) {
                        model.checkAccessibility(prompt: true)
                    }
                    Button(L10n.t(.selectorQuitRelaunch)) {
                        model.relaunchForAccessibility()
                    }
                    .keyboardShortcut("r", modifiers: [.command, .option])
                }
                .controlSize(.small)
            }
        }
    }

    private func categorySection(_ category: LayoutCategory) -> some View {
        let items = layouts(in: category)
        return VStack(alignment: .leading, spacing: 6) {
            Text(category.displayName)
                .tkFont(.caption, weight: .semibold)
                .foregroundStyle(TileKitTheme.textSecondary)
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(items, id: \.self) { kind in
                    layoutButton(kind)
                        .id(kind)
                }
            }
        }
    }

    private func layoutButton(_ kind: LayoutKind) -> some View {
        let state = model.selectorState(for: kind)
        let focused = model.focusedKind == kind
        let thumb = model.displayThumbnail(for: kind)
        let rank = suggestionRanks[kind]
        let intent = LayoutIntent.from(kind: kind, config: model.advisorContext.config)
        return Button {
            guard !model.isBusy else { return }
            model.focusedKind = kind
            // ⌥-click on a primary-pane layout: pick the main app, don’t apply yet.
            if NSEvent.modifierFlags.contains(.option), intent.usesPrimaryPane {
                model.cycleMainApp(forward: true)
                return
            }
            Task {
                let ok = await model.applyAsync(kind)
                if ok { onPick?(kind) }
            }
        } label: {
            VStack(spacing: 5) {
                ZStack(alignment: .topLeading) {
                    LayoutGlyphView(
                        thumbnail: thumb,
                        isSelected: state == .active,
                        isFocused: focused,
                        isIncompatible: state == .incompatible,
                        aspectWidthOverHeight: model.workAreaAspect
                    )
                    if let rank {
                        Text("\(rank)")
                            .tkFont(size: 9, weight: .bold, design: .rounded)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(TileKitTheme.suggest, in: Capsule())
                            .padding(4)
                            .accessibilityLabel("Suggestion \(rank)")
                    }
                }
                HStack(spacing: 3) {
                    if state == .active {
                        Image(systemName: "checkmark.circle.fill")
                            .tkFont(size: 10)
                            .foregroundStyle(TileKitTheme.accent)
                    }
                    Text(kind.displayName)
                        .tkFont(.caption)
                        .foregroundStyle(state == .incompatible ? .secondary : .primary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)
            .opacity(state == .incompatible ? 0.45 : 1)
        }
        .buttonStyle(.plain)
        .disabled(state == .incompatible && LayoutRegistry.descriptor(for: kind).mutatesWindows)
        .contextMenu {
            Button(L10n.t(.selectorCopyCommand)) { model.copyCommand(for: kind) }
        }
        .help(LayoutRegistry.descriptor(for: kind).summary)
        .accessibilityLabel("\(kind.displayName)")
    }

    private var controls: some View {
        HStack(spacing: 8) {
            Button(model.daemonRunning ? L10n.t(.selectorRefresh) : L10n.t(.selectorStartDaemon)) {
                if model.daemonRunning {
                    model.refresh(force: true)
                } else {
                    model.ensureDaemon()
                }
            }
            Menu {
                Button(L10n.t(.selectorFrontmostDefault)) {
                    model.setMainApp(nil)
                }
                if !model.eligibleOwnerNames.isEmpty {
                    Divider()
                    ForEach(model.eligibleOwnerNames, id: \.self) { name in
                        Button(name) {
                            model.setMainApp(name)
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: model.focusedUsesPrimaryPane
                          ? "rectangle.inset.filled" : "app.dashed")
                    Text(model.mainAppLabel)
                        .lineLimit(1)
                }
            }
            .help("App dans le grand panneau. Défaut = premier plan. ⌥↑↓ pour cycler.")
            .foregroundStyle(model.focusedUsesPrimaryPane ? TileKitTheme.accent : .primary)
            Spacer()
            Text(model.undoLabel)
                .tkFont(.caption)
                .foregroundStyle(TileKitTheme.textSecondary)
                .lineLimit(1)
        }
        .controlSize(.small)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(model.deskTitle)
                .tkFont(.caption)
                .foregroundStyle(TileKitTheme.textSecondary)
            if !model.lastMessage.isEmpty, model.lastError.isEmpty {
                Text(model.lastMessage)
                    .tkFont(.caption)
                    .foregroundStyle(TileKitTheme.textSecondary)
                    .lineLimit(2)
            }
            HStack(spacing: 8) {
                Text("\(model.hotkeyStatus) · Esc")
                    .tkFont(size: 11, weight: .semibold, design: .monospaced)
                    .foregroundStyle(TileKitTheme.textSecondary)
                Spacer(minLength: 0)
                Button(L10n.t(.selectorFill)) {
                    model.startDeskFill(kind: model.focusedKind)
                }
                .buttonStyle(.plain)
                .tkFont(.caption, weight: .semibold)
                Button(L10n.t(.selectorShortcutsHelp)) {
                    model.showDiscoverySheet = true
                }
                .buttonStyle(.plain)
                .tkFont(.caption, weight: .semibold)
                .foregroundStyle(TileKitTheme.accent)
                .help("Afficher toutes les touches (⌘/)")
            }
        }
    }

    private func applyFocused() {
        guard let focusedKind = model.focusedKind, !model.isBusy else { return }
        Task {
            let ok = await model.applyAsync(focusedKind)
            if ok { onPick?(focusedKind) }
        }
    }

    private func applySuggestion(rank: Int) {
        let suggestions = Array(model.suggestedKinds.prefix(3))
        guard suggestions.indices.contains(rank), !model.isBusy else { return }
        let kind = suggestions[rank]
        model.focusedKind = kind
        Task {
            let ok = await model.applyAsync(kind)
            if ok { onPick?(kind) }
        }
    }
}
