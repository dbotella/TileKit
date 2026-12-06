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
        AppSession.model.startSpaceMonitoring()
        // Core capability: probe AX at launch (may show the system prompt once).
        AppSession.model.checkAccessibility(prompt: true)
        // Keep the tiling service up with the menu-bar app.
        AppSession.model.ensureDaemon()
        HotkeyMonitor.shared.setHandler {
            // Cancel any in-flight wheel so ⌃⌥T never also applies a layout on release.
            ModifierHoldMonitor.shared.notePanelChord()
            Task { @MainActor in
                LayoutWheelController.shared.endWithoutApply()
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
        if !AppSession.model.inputInterceptionSuspended {
            LayoutWheelController.shared.startMonitor()
            if ModifierHoldMonitor.shared.isEnabled {
                AppSession.model.hotkeyStatus = "⌃⌥ hold · ⌃⌥T"
            }
        } else {
            AppSession.model.hotkeyStatus = "suspendu"
        }
        AppSession.model.setGreenButtonMaximizeEnabled(AppSession.model.greenButtonMaximizeEnabled)
        AppSession.model.restoreOrphanPeekSnapshotIfNeeded()
        AppSession.model.refreshCompetingWindowManagers()
        AppSession.model.refresh(force: true)
        AppSession.model.presentDiscoveryIfNeeded()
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
            verdictHeader
            if model.isBusy {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("En cours…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            changeSection
            desksSection
            Divider()
            footerLinks
        }
        .padding(14)
        .frame(width: 360)
        .disabled(model.isBusy)
        .focusable(false)
        .onAppear {
            SelectorPanelController.shared.attach(model: model)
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
        .sheet(isPresented: $model.showDeskFill) {
            DeskFillView(model: model)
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
        .scaleEffect(model.panelTextScale, anchor: .top)
        .animation(.easeOut(duration: 0.12), value: model.panelTextScale)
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
            guard let ch = press.characters.first,
                  let rank = Int(String(ch)),
                  changeSuggestions.indices.contains(rank - 1)
            else { return .ignored }
            applySuggestion(changeSuggestions[rank - 1])
            return .handled
        }
    }

    private var showsAbnormalBanner: Bool {
        !model.accessibilityTrusted
            || !model.daemonRunning
            || model.deskChrome == .unavailable
            || !model.lastError.isEmpty
            || model.inputInterceptionSuspended
    }

    @ViewBuilder
    private var abnormalBanner: some View {
        if !model.accessibilityTrusted {
            TileKitErrorBanner(message: "Accessibilité requise pour déplacer les fenêtres.") {
                HStack(spacing: 8) {
                    Button("Ouvrir Réglages") { model.openAccessibilitySettings() }
                    Button("Quitter & relancer") { model.relaunchForAccessibility() }
                }
                .controlSize(.small)
            }
        } else if !model.daemonRunning {
            TileKitErrorBanner(message: "Le daemon TileKit est arrêté.") {
                Button("Démarrer") { model.ensureDaemon() }
                    .controlSize(.small)
            }
        } else if model.inputInterceptionSuspended {
            TileKitErrorBanner(message: "Interception clavier suspendue.") {
                Button("Reprendre") { InputInterceptionController.shared.setSuspended(false) }
                    .controlSize(.small)
            }
        } else if case .unavailable = model.deskChrome {
            TileKitErrorBanner(message: UserFacingCopy.unavailableSpaces())
        } else if !model.lastError.isEmpty {
            TileKitErrorBanner(message: model.lastError)
        }
    }

    private var verdictHeader: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(nsImage: model.menuBarIcon)
                .renderingMode(.template)
                .foregroundStyle(TileKitTheme.accent)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(verdictTitle)
                        .font(.body.weight(.semibold))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    if case .managed(_, let policy) = model.deskChrome {
                        let label = UserFacingCopy.daemonPolicy(policy)
                        Text(label)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(TileKitTheme.ok)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(TileKitTheme.ok.opacity(0.14), in: Capsule())
                            .accessibilityLabel("Politique \(label)")
                    }
                }
                Text(verdictSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            VStack(spacing: 2) {
                Button {
                    model.undoLastLayout()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .buttonStyle(.borderless)
                .disabled(!model.canUndo || model.isBusy)
                .help(model.canUndo ? "Annuler · \(model.undoLabel)" : "Rien à annuler")
                .accessibilityLabel("Annuler")

                Button {
                    model.off(all: false)
                } label: {
                    Image(systemName: "pause.circle")
                }
                .buttonStyle(.borderless)
                .disabled(model.isBusy || model.deskChrome == .unmanaged || model.deskChrome == .daemonStopped)
                .help("Désactiver le pavage sur ce Space")
                .accessibilityLabel("Désactiver le pavage")
            }
        }
    }

    private var verdictTitle: String {
        switch model.deskChrome {
        case .managed(let kind, _):
            return "\(model.deskTitle) · \(model.intentLabel(for: kind))"
        case .unmanaged:
            return "\(model.deskTitle) · Non géré"
        case .daemonStopped:
            return "\(model.deskTitle) · Daemon arrêté"
        case .unavailable:
            return "\(model.deskTitle) · Spaces indisponibles"
        }
    }

    private var verdictSubtitle: String {
        var parts = [UserFacingCopy.windowCount(model.previewWindowCount)]
        if case .managed = model.deskChrome {
            parts.append(model.mainWindowDetailLine)
        }
        return parts.joined(separator: " · ")
    }

    private var changeSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("CHANGER")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)

            if model.previewWindowCount == 0 {
                Text("Aucune fenêtre à tuiler sur ce Space.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else if changeSuggestions.isEmpty {
                Text("Aucune autre disposition utile pour ce bureau.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(changeSuggestions.enumerated()), id: \.element) { index, kind in
                    changeRow(kind: kind, rank: index + 1)
                }
            }
        }
    }

    private func changeRow(kind: LayoutKind, rank: Int) -> some View {
        let thumb = model.displayThumbnail(for: kind)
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
                .frame(width: 56, height: 36)
                Text(model.intentLabel(for: kind).capitalizedSentence)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text("\(rank)")
                    .font(TileKitTheme.monoFont())
                    .foregroundStyle(.secondary)
                    .frame(width: 18, alignment: .trailing)
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Touche \(rank)")
        .accessibilityLabel("\(model.intentLabel(for: kind)), raccourci \(rank)")
    }

    private var desksSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("BUREAUX")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)

            ForEach(model.deskRecipes.recipes.prefix(4)) { recipe in
                Button {
                    model.recallDeskRecipe(recipe)
                } label: {
                    Text(recipe.name)
                        .font(.callout)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            Menu {
                Button("Composer…") { model.openWorkspaceComposer() }
                Button("Remplir…") { model.startDeskFill() }
                Button("Enregistrer le Space courant") {
                    model.saveDeskRecipe(name: model.deskTitle)
                }
            } label: {
                Text("Nouveau bureau…")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(TileKitTheme.accent)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var footerLinks: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                SelectorPanelController.shared.show()
            } label: {
                footerRow(title: "Toutes les dispositions", shortcut: "⌃⌥T")
            }
            .buttonStyle(.plain)

            Button {
                NSApp.activate()
                openSettings()
            } label: {
                footerRow(title: "Réglages…", shortcut: "⌘,")
            }
            .buttonStyle(.plain)
            .keyboardShortcut(",", modifiers: .command)

            Button {
                model.stopDaemon()
                NSApp.terminate(nil)
            } label: {
                footerRow(title: "Quitter TileKit", shortcut: "⌘Q")
            }
            .buttonStyle(.plain)
            .keyboardShortcut("q", modifiers: .command)
        }
    }

    private func footerRow(title: String, shortcut: String) -> some View {
        HStack {
            Text(title)
                .font(.callout)
            Spacer()
            Text(shortcut)
                .font(TileKitTheme.monoFont())
                .foregroundStyle(.secondary)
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


