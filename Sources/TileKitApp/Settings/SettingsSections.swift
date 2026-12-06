import AppKit
import SwiftUI
import TileKit

// MARK: - General

struct GeneralSettingsView: View {
    @Bindable var model: AppModel
    @State private var nameDraft = ""
    @State private var nameSaved = false

    var body: some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceL) {
            TileKitSectionCard(title: "Bureau courant") {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
                    LabeledContent("Titre affiché") {
                        Text(model.deskTitle)
                    }
                    TextField("Nom logique", text: $nameDraft)
                        .textFieldStyle(.roundedBorder)
                    HStack {
                        Button(nameSaved ? "Enregistré" : "Enregistrer le nom") {
                            model.renameCurrentSpace(nameDraft)
                            nameSaved = true
                        }
                        .disabled(nameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && nameSaved)
                        Spacer()
                    }
                    Text("Les noms restent locaux à TileKit. Mission Control ne change jamais.")
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }

            TileKitSectionCard(title: "Ouverture de session") {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    Toggle(
                        "Lancer TileKit à l’ouverture de session",
                        isOn: Binding(
                            get: { model.launchAtLogin.isEnabled },
                            set: { model.launchAtLogin.setEnabled($0) }
                        )
                    )
                    Text("Désactivé par défaut. Utilise SMAppService — aucun LaunchAgent silencieux.")
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    if let err = model.launchAtLogin.lastError {
                        Text(err)
                            .font(.caption)
                            .foregroundStyle(TileKitTheme.danger)
                    }
                }
            }

            TileKitSectionCard(title: "Barre de menus") {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    Text("TileKit tourne en accessoire : l’icône de barre de menus est toujours visible.")
                        .font(.callout)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    Text(model.spaceSummary)
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }
        }
        .onAppear {
            nameDraft = model.primarySpaceID.flatMap { model.spaceNames.name(for: $0) } ?? ""
            nameSaved = false
            model.launchAtLogin.refresh()
        }
        .onChange(of: nameDraft) { _, _ in nameSaved = false }
    }
}

// MARK: - Appearance

struct AppearanceSettingsView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceL) {
            TileKitSectionCard(title: L10n.t(.languageSection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
                    Picker(L10n.t(.languageSection), selection: Binding(
                        get: { model.languagePreference },
                        set: { model.setLanguagePreference($0) }
                    )) {
                        ForEach(AppLanguagePreference.allCases) { preference in
                            Text(preference.displayName).tag(preference)
                        }
                    }
                    Text(L10n.t(.languageDetail))
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)

                    Text(L10n.t(.keyboardSection))
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(TileKitTheme.textPrimary)
                    Text(L10n.t(.keyboardDetail))
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)

                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 148), spacing: TileKitTheme.spaceS)],
                        spacing: TileKitTheme.spaceS
                    ) {
                        ForEach(KeyboardDisposition.offered(for: model.resolvedLanguage)) { disposition in
                            KeyboardDispositionOption(
                                disposition: disposition,
                                language: model.resolvedLanguage,
                                isSelected: model.keyboardDisposition == disposition
                            ) {
                                model.setKeyboardDisposition(disposition)
                            }
                        }
                    }

                    Text("\(L10n.t(.keyboardActiveLabels)) · \(model.resolvedKeyboardChrome.homeRow)")
                        .font(.caption2)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }

            TileKitSectionCard(title: L10n.t(.themeSection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
                    Picker("Préréglage", selection: Binding(
                        get: { model.wheelThemeSettings.preset },
                        set: { model.setWheelThemePreset($0) }
                    )) {
                        Section("Général") {
                            ForEach(WheelThemePreset.general) { preset in
                                Text(preset.displayName).tag(preset)
                            }
                        }
                        Section("Vision des couleurs") {
                            ForEach(WheelThemePreset.visionAccessible) { preset in
                                Text(preset.displayName).tag(preset)
                            }
                        }
                    }
                    Text(model.wheelThemeSettings.preset.detail)
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    Text(L10n.t(.themeAppliesEverywhere))
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    AppChromeSwatchPreview(chrome: model.resolvedChrome)
                }
            }

            TileKitSectionCard(title: "Taille du texte") {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
                    HStack {
                        Text(String(format: "×%.1f", model.panelTextScale))
                            .font(TileKitTheme.monoFont())
                            .frame(width: 48, alignment: .leading)
                        Slider(
                            value: Binding(
                                get: { model.panelTextScale },
                                set: { model.setPanelTextScale($0) }
                            ),
                            in: PanelTextSize.minimum...PanelTextSize.maximum,
                            step: PanelTextSize.step
                        )
                        Button {
                            model.decreaseTextScale()
                        } label: {
                            Image(systemName: "textformat.size.smaller")
                        }
                        .help("Réduire (⌘−)")
                        Button {
                            model.increaseTextScale()
                        } label: {
                            Image(systemName: "textformat.size.larger")
                        }
                        .help("Agrandir (⌘+)")
                    }
                    Text("S’applique au sélecteur et aux panneaux. Respecte aussi ⌘+ / ⌘−.")
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }

            TileKitSectionCard(title: "Accessibilité système") {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    Text("« Réduire la transparence » et « Augmenter le contraste » forcent un fond opaque / Contraste élevé sur la roue.")
                        .font(.callout)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    Text("Les animations respectent « Réduire les animations ».")
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }
        }
    }

}

/// Selectable disposition card with spatial key positions (↑ ← ↓ →).
struct KeyboardDispositionOption: View {
    var disposition: KeyboardDisposition
    var language: TileKitLanguage
    var isSelected: Bool
    var action: () -> Void

    private var chrome: WheelKeyChrome {
        disposition.previewChrome(language: language)
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Text(disposition.displayName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(TileKitTheme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                KeyboardDispositionPreview(chrome: chrome)
                Text(chrome.homeRow)
                    .font(TileKitTheme.monoFont(0.9))
                    .foregroundStyle(TileKitTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? TileKitTheme.accent.opacity(0.16) : TileKitTheme.mutedFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(isSelected ? TileKitTheme.accent : TileKitTheme.border, lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(disposition.displayName), \(chrome.homeRow)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Spatial preview of wheel keys (top / left / bottom / right).
struct KeyboardDispositionPreview: View {
    var chrome: WheelKeyChrome

    var body: some View {
        VStack(spacing: 4) {
            keyCap(chrome.up)
            HStack(spacing: 4) {
                keyCap(chrome.left)
                keyCap(chrome.down)
                keyCap(chrome.right)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    private func keyCap(_ label: String) -> some View {
        Text(label)
            .font(TileKitTheme.monoFont(1.0))
            .foregroundStyle(TileKitTheme.textPrimary)
            .frame(width: 28, height: 22)
            .background(TileKitTheme.cardFill, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(TileKitTheme.border, lineWidth: 1)
            )
    }
}

/// Compact swatches so Appearance shows chrome, not only the wheel.
struct AppChromeSwatchPreview: View {
    var chrome: AppChromePalette

    var body: some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(chrome.panelBackground)
                .overlay {
                    HStack(spacing: 10) {
                        swatch(chrome.accent, "Accent")
                        swatch(chrome.focus, "Focus")
                        swatch(chrome.ok, "OK")
                        swatch(chrome.warn, "Warn")
                        swatch(chrome.danger, "Danger")
                    }
                    .padding(12)
                }
                .frame(height: 72)
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(chrome.border, lineWidth: 1)
                )
            Text(chrome.usesSystemMaterials
                 ? "Matériaux système (Clair / Sombre / Auto)."
                 : "Palette opaque — Clair/Sombre forcé pour ce préréglage.")
                .font(.caption2)
                .foregroundStyle(TileKitTheme.textSecondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Aperçu du thème \(chrome.preset.displayName)")
    }

    private func swatch(_ color: Color, _ label: String) -> some View {
        VStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 22, height: 22)
                .overlay(Circle().strokeBorder(chrome.border, lineWidth: 1))
            Text(label)
                .font(.caption2)
                .foregroundStyle(chrome.textSecondary)
        }
    }
}

// MARK: - Wheel

struct WheelSettingsView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceL) {
            TileKitSectionCard(title: "Activation") {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    labeledFact("Accord", "Maintenir ⌃⌥ (~0,4 s)")
                    labeledFact("Flick expert", "⌃⌥ + \(WheelKeyboardLayout.currentChrome().homeRow)")
                    labeledFact("Coin d’écran", "Maintenir ~0,35 s → roue ancrée")
                    Text("Délais et zone morte ne sont pas encore réglables — valeurs figées volontairement.")
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                        .padding(.top, 4)
                }
            }

            TileKitSectionCard(title: "Opacités de la roue") {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
                    Text("Le préréglage de couleurs se règle dans Apparence (toute l’app). Ici : densités de fond et d’aperçu.")
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)

                    HStack {
                        Text("Fond \(Int(model.wheelThemeSettings.backplateOpacity * 100))%")
                            .frame(width: 100, alignment: .leading)
                        Slider(
                            value: Binding(
                                get: { model.wheelThemeSettings.backplateOpacity },
                                set: { model.setWheelBackplateOpacity($0) }
                            ),
                            in: 0.6...1.0,
                            step: 0.05
                        )
                    }
                    HStack {
                        Text("Aperçu \(Int(model.wheelThemeSettings.previewOpacity * 100))%")
                            .frame(width: 100, alignment: .leading)
                        Slider(
                            value: Binding(
                                get: { model.wheelThemeSettings.previewOpacity },
                                set: { model.setWheelPreviewOpacity($0) }
                            ),
                            in: 0.12...0.55,
                            step: 0.01
                        )
                    }

                    Text("Si « Réduire la transparence » ou « Augmenter le contraste » est actif, le fond devient opaque / Contraste élevé d’office.")
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)

                    WheelThemeMiniPreview(theme: model.resolvedWheelTheme)
                        .frame(height: 280)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func labeledFact(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .foregroundStyle(TileKitTheme.textSecondary)
                .font(TileKitTheme.monoFont())
        }
        .font(.callout)
    }
}

/// Live mini-wheel for Settings — same tokens as the real HUD.
struct WheelThemeMiniPreview: View {
    var theme: WheelTheme

    var body: some View {
        LayoutWheelHUDView(
            session: LayoutWheelSession(
                suggestions: [
                    LayoutIntent.main(edge: .left, ratio: 0.66),
                    LayoutIntent.equal(axis: .horizontal),
                ],
                ratio: 0.66,
                availableMains: ["Cursor", "Ghostty"]
            ),
            chrome: WheelKeyboardLayout.currentChrome(),
            theme: theme,
            compact: true
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Placement

struct PlacementSettingsView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceL) {
            TileKitSectionCard(title: "Bouton vert") {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    Toggle(
                        "Maximiser au lieu du plein écran",
                        isOn: Binding(
                            get: { model.greenButtonMaximizeEnabled },
                            set: { model.setGreenButtonMaximizeEnabled($0) }
                        )
                    )
                    Text("Remplace le plein écran par une maximisation dans la zone de travail visible. Option + clic conserve le zoom système. Nécessite Accessibilité.")
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }

            TileKitSectionCard(title: "Snaps une fenêtre") {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    Toggle(
                        "Raccourcis style Rectangle (⌃⌥←…)",
                        isOn: Binding(
                            get: { model.rectangleSnapsEnabled },
                            set: { model.setRectangleSnapsEnabled($0) }
                        )
                    )
                    Text("Désactivé par défaut. Quand c’est off, ⌃⌥← repasse à macOS. Quand c’est on : moitiés, Z plein écran, C centre, U/I/J/K quarts, E/F/G tiers — jamais ⏎ ni 1/2/3 (M = principale).")
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)

                    if model.competingWindowManagers.isEmpty {
                        TileKitStatusPill(title: "Aucun autre gestionnaire détecté", kind: .ok, symbol: "checkmark.circle")
                    } else {
                        TileKitStatusPill(
                            title: model.competingWindowManagers.joined(separator: ", "),
                            kind: .warn,
                            symbol: "exclamationmark.triangle"
                        )
                    }
                    Button("Rescanner") { model.refreshCompetingWindowManagers() }
                        .controlSize(.small)
                }
            }
        }
    }
}

// MARK: - Tiling

struct TilingSettingsView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceL) {
            TileKitSectionCard(title: "Défauts de disposition") {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
                    HStack {
                        Text("Écart \(Int(model.gap))")
                            .frame(width: 88, alignment: .leading)
                        Slider(
                            value: Binding(
                                get: { model.gap },
                                set: { model.setGap($0) }
                            ),
                            in: 0...32,
                            step: 1
                        )
                    }
                    HStack {
                        Text(String(format: "Ratio %.2f", model.ratio))
                            .frame(width: 88, alignment: .leading)
                        Slider(
                            value: Binding(
                                get: { model.ratio },
                                set: { model.setRatio($0) }
                            ),
                            in: 0.2...0.8,
                            step: 0.05
                        )
                    }
                    Text("Appliqués aux nouvelles dispositions et au daemon pour le Space courant.")
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }

            TileKitSectionCard(title: "État") {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    LabeledContent("Politique") {
                        Text(UserFacingCopy.daemonPolicy(model.activePolicy))
                    }
                    LabeledContent("Disposition") {
                        Text(model.activeKind?.rawValue ?? "—")
                    }
                    Text(model.spaceSummary)
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }
        }
    }
}

// MARK: - Desks

struct DesksSettingsView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceL) {
            TileKitSectionCard(title: "Recettes") {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
                    if model.deskRecipes.recipes.isEmpty {
                        Text("Aucune recette enregistrée.")
                            .foregroundStyle(TileKitTheme.textSecondary)
                    } else {
                        ForEach(model.deskRecipes.recipes) { recipe in
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(recipe.name)
                                        .font(.body.weight(.medium))
                                    Text("\(recipe.layout) · \(recipe.mainApp ?? "frontmost") · \(recipe.slots.count) cellules")
                                        .font(.caption)
                                        .foregroundStyle(TileKitTheme.textSecondary)
                                }
                                Spacer()
                                Button("Modifier") { model.openWorkspaceComposer(recipeID: recipe.id) }
                                Button("Rappeler") { model.recallDeskRecipe(recipe) }
                                Button("Supprimer", role: .destructive) { model.deleteDeskRecipe(recipe) }
                            }
                            if recipe.id != model.deskRecipes.recipes.last?.id {
                                Divider()
                            }
                        }
                    }

                    HStack {
                        Button("Composer un bureau…") { model.openWorkspaceComposer() }
                        Button("Enregistrer le Space courant") {
                            model.saveDeskRecipe(name: model.deskTitle)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Applications

struct ApplicationsSettingsView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceL) {
            TileKitSectionCard(title: "Fenêtre principale") {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    LabeledContent("Désignation actuelle") {
                        Text(model.mainAppLabel)
                    }
                    Text("Change l’app principale depuis la roue (Tab) ou la grille (⌥↑↓). Les règles flottantes / excluses arriveront plus tard.")
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }
        }
    }
}

// MARK: - Permissions

struct PermissionsSettingsView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceL) {
            TileKitSectionCard(title: "Accessibilité") {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
                    HStack {
                        Text("État")
                        Spacer()
                        if model.accessibilityTrusted {
                            TileKitStatusPill(title: "Accordée", kind: .ok, symbol: "checkmark.seal.fill")
                        } else {
                            TileKitStatusPill(title: "Requise", kind: .danger, symbol: "xmark.seal.fill")
                        }
                    }

                    Text("TileKit déplace les fenêtres via l’API Accessibilité. Sans cette autorisation, le tiling et les snaps restent inactifs.")
                        .font(.callout)
                        .foregroundStyle(TileKitTheme.textSecondary)

                    if !model.accessibilityTrusted {
                        TileKitCallout(
                            symbol: "exclamationmark.triangle",
                            title: "Action requise",
                            detail: "1) Ouvre Accessibilité et active TileKit (retire les doublons). 2) Quitte & relance — macOS n’applique souvent pas l’autorisation au processus déjà lancé.",
                            tint: TileKitTheme.warn
                        )
                        HStack {
                            Button("Ouvrir Accessibilité") { model.openAccessibilitySettings() }
                            Button("Revérifier") { model.checkAccessibility(prompt: true) }
                            Button("Quitter & relancer") { model.relaunchForAccessibility() }
                        }
                    } else {
                        Button("Revérifier") { model.checkAccessibility(prompt: false) }
                            .controlSize(.small)
                    }
                }
            }
        }
    }
}

// MARK: - Diagnostics

struct DiagnosticsSettingsView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceL) {
            TileKitSectionCard(title: "Daemon") {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
                    HStack {
                        Text("État")
                        Spacer()
                        TileKitStatusPill(
                            title: model.daemonRunning ? "En cours" : "Arrêté",
                            kind: model.daemonRunning ? .ok : .warn,
                            symbol: model.daemonRunning ? "bolt.horizontal.circle.fill" : "bolt.horizontal.circle"
                        )
                    }
                    HStack {
                        Button("Démarrer") { model.ensureDaemon() }
                        Button("Arrêter") { model.stopDaemon() }
                        Button("Actualiser") { model.refresh(force: true) }
                    }
                    Text("Version \(TileKitVersion.string)")
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }

            TileKitSectionCard(title: "Sécurité clavier") {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    Toggle(
                        "Suspendre toute interception (urgence)",
                        isOn: Binding(
                            get: { model.inputInterceptionSuspended },
                            set: { InputInterceptionController.shared.setSuspended($0) }
                        )
                    )
                    Text("Coupe le tap ⌃⌥, le hotkey ⌃⌥T et le bouton vert. Utile si un caractère semble bloqué.")
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    if !ModifierHoldMonitor.shared.isEnabled, let err = ModifierHoldMonitor.shared.lastError {
                        Text(err)
                            .font(.caption)
                            .foregroundStyle(TileKitTheme.danger)
                    }
                }
            }

            TileKitSectionCard(title: "Informations") {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    LabeledContent("Ligne d’état") {
                        Text(model.spaceSummary)
                            .lineLimit(2)
                    }
                    Button("Copier le diagnostic") {
                        let text = """
                        TileKit \(TileKitVersion.string)
                        Accessibility: \(model.accessibilityTrusted)
                        Daemon: \(model.daemonRunning)
                        Suspended: \(model.inputInterceptionSuspended)
                        Snaps: \(model.rectangleSnapsEnabled)
                        Gap: \(model.gap) Ratio: \(model.ratio)
                        Status: \(model.spaceSummary)
                        """
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(text, forType: .string)
                        model.lastMessage = "Diagnostic copié"
                    }
                }
            }
        }
    }
}

// MARK: - About

struct AboutSettingsView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceL) {
            HStack(spacing: TileKitTheme.spaceL) {
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(TileKitTheme.accent.gradient)
                        .frame(width: 72, height: 72)
                    Image(systemName: "rectangle.split.3x3")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text("TileKit")
                        .font(.title.weight(.semibold))
                    Text("Version \(TileKitVersion.string)")
                        .foregroundStyle(TileKitTheme.textSecondary)
                    Text("Gestionnaire de fenêtres natif pour macOS — tiling dynamique, roue et bureaux.")
                        .font(.callout)
                        .foregroundStyle(TileKitTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            TileKitSectionCard(title: "Licence") {
                VStack(alignment: .leading, spacing: 4) {
                    Text("MIT License")
                        .font(.body.weight(.medium))
                    Text("© 2026 Didier Botella")
                        .foregroundStyle(TileKitTheme.textSecondary)
                    Text("didierbotella@duck.com")
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                        .textSelection(.enabled)
                }
            }

            TileKitSectionCard(title: "Aide") {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    Button("Afficher les raccourcis…") { model.showDiscoverySheet = true }
                        .keyboardShortcut("/", modifiers: .command)
                    Text("Pas de télémétrie ni de compte.")
                        .font(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }
        }
    }
}
