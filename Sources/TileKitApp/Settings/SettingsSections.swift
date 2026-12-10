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
            TileKitSectionCard(title: L10n.t(.usageSection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
                    Text(L10n.t(.usageSectionDetail))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Picker(L10n.t(.usageSection), selection: Binding(
                        get: { model.derivedUsagePreset },
                        set: { newValue in
                            guard UsagePreset.choosable.contains(newValue) else { return }
                            _ = model.requestUsagePreset(newValue)
                        }
                    )) {
                        ForEach(UsagePreset.choosable) { preset in
                            Text(usageTitle(preset)).tag(preset)
                        }
                        if model.derivedUsagePreset == .custom {
                            Text(L10n.t(.usageCustom)).tag(UsagePreset.custom)
                        }
                    }
                    .pickerStyle(.segmented)

                    Text(usageDetail(model.derivedUsagePreset))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)

                    if model.rectangleShortcutConflict,
                       model.derivedUsagePreset == .placement
                        || model.derivedUsagePreset == .both
                        || model.derivedUsagePreset == .custom
                    {
                        TileKitCallout(
                            symbol: "exclamationmark.triangle",
                            title: L10n.t(.usageRectangleConflict),
                            detail: model.competingWindowManagers.joined(separator: ", "),
                            tint: TileKitTheme.warn
                        )
                    }
                }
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

            TileKitSectionCard(title: L10n.t(.currentDeskSection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
                    LabeledContent(L10n.t(.currentDeskDisplayedTitle)) {
                        Text(model.deskTitle)
                    }
                    TextField(L10n.t(.currentDeskLogicalName), text: $nameDraft)
                        .textFieldStyle(.roundedBorder)
                    HStack {
                        Button(nameSaved ? L10n.t(.currentDeskSaved) : L10n.t(.currentDeskSave)) {
                            model.renameCurrentSpace(nameDraft)
                            nameSaved = true
                        }
                        .disabled(nameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && nameSaved)
                        Spacer()
                    }
                    Text(L10n.t(.currentDeskNamesLocal))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }

            TileKitSectionCard(title: L10n.t(.launchAtLoginSection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    Toggle(
                        L10n.t(.launchAtLoginToggle),
                        isOn: Binding(
                            get: { model.launchAtLogin.isEnabled },
                            set: { model.launchAtLogin.setEnabled($0) }
                        )
                    )
                    Text(L10n.t(.launchAtLoginDetail))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    if let err = model.launchAtLogin.lastError {
                        Text(err)
                            .tkFont(.caption)
                            .foregroundStyle(TileKitTheme.danger)
                    }
                }
            }

            TileKitSectionCard(title: L10n.t(.menuBarSection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    Text(L10n.t(.menuBarAccessoryDetail))
                        .tkFont(.callout)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    Toggle(
                        L10n.t(.menuBarSectionShowIcon),
                        isOn: Binding(
                            get: { model.menuBarIconVisible },
                            set: { model.setMenuBarIconVisible($0) }
                        )
                    )
                    .tkFont(.body)
                    Text(L10n.t(.menuBarHiddenDetail))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    Toggle(
                        L10n.t(.menuEnableTileKit),
                        isOn: Binding(
                            get: { model.masterEnabled },
                            set: { model.setMasterEnabled($0) }
                        )
                    )
                    .tkFont(.body)
                    Text(L10n.t(.menuMasterPauseHelp))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    Text(model.spaceSummary)
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }

            TileKitSectionCard(title: L10n.t(.menuIgnoredAppsSection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    if model.ignoredAppNames.isEmpty {
                        Text(L10n.t(.menuIgnoredAppsEmpty))
                            .tkFont(.callout)
                            .foregroundStyle(TileKitTheme.textSecondary)
                    } else {
                        ForEach(model.ignoredAppNames, id: \.self) { name in
                            HStack {
                                Text(name)
                                    .tkFont(.body)
                                Spacer()
                                Button {
                                    model.unignoreApp(name)
                                } label: {
                                    Image(systemName: "minus.circle")
                                }
                                .buttonStyle(.borderless)
                                .help(L10n.t(.menuIgnoredAppOff, name))
                                .accessibilityLabel(L10n.t(.menuIgnoredAppOff, name))
                            }
                        }
                        Button(L10n.t(.menuIgnoredAppsClear), role: .destructive) {
                            model.clearIgnoredApps()
                        }
                        .controlSize(.small)
                    }
                }
            }
        }
        .onAppear {
            nameDraft = model.primarySpaceID.flatMap { model.spaceNames.name(for: $0) } ?? ""
            nameSaved = false
            model.launchAtLogin.refresh()
            model.refreshCompetingWindowManagers()
        }
        .onChange(of: nameDraft) { _, _ in nameSaved = false }
    }

    private func usageTitle(_ preset: UsagePreset) -> String {
        switch preset {
        case .placement: return L10n.t(.usagePlacement)
        case .paving: return L10n.t(.usagePaving)
        case .both: return L10n.t(.usageBoth)
        case .custom: return L10n.t(.usageCustom)
        }
    }

    private func usageDetail(_ preset: UsagePreset) -> String {
        switch preset {
        case .placement: return L10n.t(.usagePlacementDetail)
        case .paving: return L10n.t(.usagePavingDetail)
        case .both: return L10n.t(.usageBothDetail)
        case .custom: return L10n.t(.usageCustomDetail)
        }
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
                        ForEach(AppLanguagePreference.choosable) { preference in
                            Text(preference.displayName).tag(preference)
                        }
                    }
                    Text(L10n.t(.languageDetail))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)

                    Text(L10n.t(.keyboardSection))
                        .tkFont(.callout, weight: .semibold)
                        .foregroundStyle(TileKitTheme.textPrimary)
                    Text(L10n.t(.keyboardDetail))
                        .tkFont(.caption)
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
                        .tkFont(.caption2)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }

            TileKitSectionCard(title: L10n.t(.themeSection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
                    Picker(L10n.t(.themePresetPicker), selection: Binding(
                        get: { model.wheelThemeSettings.preset },
                        set: { model.setWheelThemePreset($0) }
                    )) {
                        Section(L10n.t(.themeGroupGeneral)) {
                            ForEach(WheelThemePreset.general) { preset in
                                Text(preset.displayName).tag(preset)
                            }
                        }
                        Section(L10n.t(.themeGroupVision)) {
                            ForEach(WheelThemePreset.visionAccessible) { preset in
                                Text(preset.displayName).tag(preset)
                            }
                        }
                    }
                    Text(model.wheelThemeSettings.preset.detail)
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    Text(L10n.t(.themeAppliesEverywhere))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    AppChromeSwatchPreview(chrome: model.resolvedChrome)
                }
            }

            TileKitSectionCard(title: L10n.t(.textSizeSection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
                    HStack {
                        Text(String(format: "×%.1f", model.panelTextScale))
                            .tkFont(size: 11, weight: .semibold, design: .monospaced)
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
                        .help(L10n.t(.textSizeReduceHelp))
                        Button {
                            model.increaseTextScale()
                        } label: {
                            Image(systemName: "textformat.size.larger")
                        }
                        .help(L10n.t(.textSizeIncreaseHelp))
                    }
                    Text(L10n.t(.textSizeApplies))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }

            TileKitSectionCard(title: L10n.t(.systemAccessibilitySection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    Text(L10n.t(.systemAccessibilityReduceTransparency))
                        .tkFont(.callout)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    Text(L10n.t(.systemAccessibilityReduceMotion))
                        .tkFont(.caption)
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
                    .tkFont(.caption, weight: .semibold)
                    .foregroundStyle(TileKitTheme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                KeyboardDispositionPreview(chrome: chrome)
                Text(chrome.homeRow)
                    .tkFont(size: 10, weight: .semibold, design: .monospaced)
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
            .tkFont(size: 11, weight: .semibold, design: .monospaced)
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
                        swatch(chrome.accent, L10n.t(.themeSwatchAccent))
                        swatch(chrome.focus, L10n.t(.themeSwatchFocus))
                        swatch(chrome.ok, "OK")
                        swatch(chrome.warn, L10n.t(.themeSwatchWarn))
                        swatch(chrome.danger, L10n.t(.themeSwatchDanger))
                    }
                    .padding(12)
                }
                .frame(height: 72)
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(chrome.border, lineWidth: 1)
                )
            Text(chrome.usesSystemMaterials
                 ? L10n.t(.themePreviewSystemMaterials)
                 : L10n.t(.themePreviewOpaquePalette))
                .tkFont(.caption2)
                .foregroundStyle(TileKitTheme.textSecondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L10n.t(.accessibilityThemePreview, chrome.preset.displayName))
    }

    private func swatch(_ color: Color, _ label: String) -> some View {
        VStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 22, height: 22)
                .overlay(Circle().strokeBorder(chrome.border, lineWidth: 1))
            Text(label)
                .tkFont(.caption2)
                .foregroundStyle(chrome.textSecondary)
        }
    }
}

// MARK: - Wheel

struct WheelSettingsView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceL) {
            TileKitSectionCard(title: L10n.t(.wheelActivationSection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    Toggle(
                        L10n.t(.edgeSnapToggle),
                        isOn: Binding(
                            get: { model.edgeSnapEnabled },
                            set: { model.setEdgeSnapEnabled($0) }
                        )
                    )
                    Text(L10n.t(.edgeSnapToggleDetail))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)

                    Toggle(
                        L10n.t(.cornerDwellToggle),
                        isOn: Binding(
                            get: { model.cornerDwellEnabled },
                            set: { model.setCornerDwellEnabled($0) }
                        )
                    )
                    Text(L10n.t(.cornerDwellToggleDetail))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)

                    Divider().padding(.vertical, 4)

                    Toggle(
                        L10n.t(.wheelHoldToggle),
                        isOn: Binding(
                            get: { model.wheelHoldEnabled },
                            set: { model.setWheelHoldEnabled($0) }
                        )
                    )
                    Text(L10n.t(.wheelHoldToggleDetail))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    labeledFact(L10n.t(.wheelFactTiling), L10n.t(.wheelFactTilingValue))
                    labeledFact(L10n.t(.wheelFactFlick), "⌃⌥ + \(WheelKeyboardLayout.currentChrome().homeRow)")
                    labeledFact(L10n.t(.wheelFactCorner), L10n.t(.wheelFactCornerValue))

                    Toggle(
                        L10n.t(.wheelAimWithMouseToggle),
                        isOn: Binding(
                            get: { model.wheelAimWithMouseEnabled },
                            set: { model.setWheelAimWithMouseEnabled($0) }
                        )
                    )
                    Text(L10n.t(.wheelAimWithMouseDetail))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    Toggle(
                        L10n.t(.wheelExpertFlickToggle),
                        isOn: Binding(
                            get: { model.wheelExpertFlickEnabled },
                            set: { model.setWheelExpertFlickEnabled($0) }
                        )
                    )
                    Text(L10n.t(.wheelExpertFlickDetail))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)

                    Divider().padding(.vertical, 4)

                    Toggle(
                        L10n.t(.placementWheelHoldToggle),
                        isOn: Binding(
                            get: { model.placementWheelHoldEnabled },
                            set: { model.setPlacementWheelHoldEnabled($0) }
                        )
                    )
                    Text(L10n.t(.placementWheelHoldToggleDetail))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    labeledFact(L10n.t(.wheelFactPlacement), L10n.t(.wheelFactPlacementValue))
                    labeledFact(L10n.t(.wheelFactCycle), L10n.t(.wheelFactCycleValue))

                    Divider().padding(.vertical, 4)

                    Toggle(
                        L10n.t(.wheelSideDistinctionToggle),
                        isOn: Binding(
                            get: { model.wheelSideDistinctionEnabled },
                            set: { model.setWheelSideDistinctionEnabled($0) }
                        )
                    )
                    Text(L10n.t(.wheelSideDistinctionDetail))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)

                    Text(L10n.t(.wheelDelaysFixed))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                        .padding(.top, 4)
                }
            }

            TileKitSectionCard(title: L10n.t(.wheelOpacitiesSection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
                    Text(L10n.t(.wheelOpacitiesOnly))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)

                    HStack {
                        Text(L10n.t(.wheelBackplateLabel, Int(model.wheelThemeSettings.backplateOpacity * 100)))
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
                        Text(L10n.t(.wheelPreviewLabel, Int(model.wheelThemeSettings.previewOpacity * 100)))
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

                    Text(L10n.t(.wheelReduceTransparencyNote))
                        .tkFont(.caption)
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
                .tkFont(size: 11, weight: .semibold, design: .monospaced)
        }
        .tkFont(.callout)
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

    private var chrome: WheelKeyChrome { WheelKeyboardLayout.currentChrome() }

    private var pavingEntries: [KeybindingEntry] {
        KeybindingCatalog.entries(chrome: chrome).filter { $0.category == .paving }
    }

    private var positioningEntries: [KeybindingEntry] {
        KeybindingCatalog.entries(chrome: chrome).filter {
            $0.category == .positioning && $0.placementAction != nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceL) {
            Text(L10n.t(.placementCompatSubtitle))
                .tkFont(.callout)
                .foregroundStyle(TileKitTheme.textSecondary)

            TileKitSectionCard(title: L10n.t(.placementShowInMenu)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    Toggle(
                        L10n.t(.placementShowInMenu),
                        isOn: Binding(
                            get: { model.showPlacementInMenu },
                            set: { model.setShowPlacementInMenu($0) }
                        )
                    )
                    Text(L10n.t(.placementShowInMenuDetail))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }

            TileKitCallout(
                symbol: "info.circle",
                title: L10n.t(.placementOptInTitle),
                detail: L10n.t(.placementOptInDetail),
                tint: TileKitTheme.accent
            )

            placementBlock(title: L10n.t(.kbCatPaving), entries: pavingEntries, showApply: true)
            placementBlock(title: L10n.t(.kbCatPositioning), entries: positioningEntries, showApply: false)

            TileKitSectionCard(title: L10n.t(.greenButtonSection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    Toggle(
                        L10n.t(.greenButtonMaximize),
                        isOn: Binding(
                            get: { model.greenButtonMaximizeEnabled },
                            set: { model.setGreenButtonMaximizeEnabled($0) }
                        )
                    )
                    Text(L10n.t(.greenButtonDetail))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }

            TileKitSectionCard(title: L10n.t(.otherManagersSection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    if model.competingWindowManagers.isEmpty {
                        TileKitStatusPill(title: L10n.t(.noOtherManagers), kind: .ok, symbol: "checkmark.circle")
                    } else {
                        TileKitStatusPill(
                            title: model.competingWindowManagers.joined(separator: ", "),
                            kind: .warn,
                            symbol: "exclamationmark.triangle"
                        )
                    }
                    Button(L10n.t(.rescanner)) { model.refreshCompetingWindowManagers() }
                        .controlSize(.small)
                }
            }
        }
    }

    private func placementBlock(title: String, entries: [KeybindingEntry], showApply: Bool) -> some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
            Text(title.uppercased())
                .tkFont(.caption, weight: .bold)
                .foregroundStyle(TileKitTheme.textSecondary)

            VStack(spacing: 0) {
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    placementRow(entry, showApply: showApply)
                    if index < entries.count - 1 {
                        Divider().opacity(0.35)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(TileKitTheme.cardFill)
            .clipShape(RoundedRectangle(cornerRadius: TileKitTheme.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: TileKitTheme.cardRadius, style: .continuous)
                    .stroke(TileKitTheme.border, lineWidth: 1)
            )
        }
    }

    @ViewBuilder
    private func placementRow(_ entry: KeybindingEntry, showApply: Bool) -> some View {
        if let action = entry.placementAction {
            HStack(alignment: .center, spacing: 12) {
                if action.defaultKeys.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(entry.action)
                            .tkFont(.callout)
                            .foregroundStyle(TileKitTheme.textPrimary)
                        keyTokens(entry)
                    }
                    Spacer(minLength: 8)
                } else {
                    Toggle(
                        isOn: Binding(
                            get: { model.isPlacementEnabled(action) },
                            set: { model.setPlacementEnabled(action, $0) }
                        )
                    ) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(entry.action)
                                .tkFont(.callout)
                                .foregroundStyle(TileKitTheme.textPrimary)
                            keyTokens(entry)
                        }
                    }
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .help(L10n.t(.placementToggleShortcutHelp))
                }

                if showApply, action.onceLayout != nil {
                    Button(L10n.t(.placementApplyOnce)) {
                        model.capturePlacementTarget()
                        model.applyPlacementOnce(action)
                    }
                    .controlSize(.small)
                    .disabled(model.isBusy)
                    .help(action.tilectlOnceCommand ?? L10n.t(.placementApplyOnce))

                    if action.tilectlOnceCommand != nil {
                        Button(L10n.t(.placementCopyCLI)) {
                            model.copyPlacementCLI(action)
                        }
                        .controlSize(.small)
                        .help(action.tilectlOnceCommand ?? "")
                    }
                }
            }
            .padding(.vertical, 8)
            .accessibilityElement(children: .combine)
        } else {
            // Dynamic tiling links (wheel / grid) — not toggles.
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(entry.action)
                        .tkFont(.callout)
                        .foregroundStyle(TileKitTheme.textPrimary)
                    Text(L10n.t(.kbCatPaving))
                        .tkFont(.caption2, weight: .semibold)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
                Spacer(minLength: 8)
                keyTokens(entry)
            }
            .padding(.vertical, 8)
        }
    }

    @ViewBuilder
    private func keyTokens(_ entry: KeybindingEntry) -> some View {
        if entry.isUnassigned {
            Text(L10n.t(.kbUnassigned))
                .tkFont(.caption2)
                .foregroundStyle(TileKitTheme.textSecondary)
        } else {
            HStack(spacing: 4) {
                ForEach(Array(entry.keys.enumerated()), id: \.offset) { _, token in
                    TileKitKeyCap(label: token)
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
            TileKitSectionCard(title: L10n.t(.layoutDefaultsTitle)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
                    HStack {
                        Text(L10n.t(.gapValue, Int(model.gap)))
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
                        Text(L10n.t(.ratioValue, model.ratio))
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
                    Text(L10n.t(.layoutDefaultsAppliedDetail))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }

            TileKitSectionCard(title: L10n.t(.statusLabel)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    LabeledContent(L10n.t(.policyLabel)) {
                        Text(UserFacingCopy.daemonPolicy(model.activePolicy))
                    }
                    LabeledContent(L10n.t(.layoutLabel)) {
                        Text(model.activeKind?.rawValue ?? "—")
                    }
                    Text(model.spaceSummary)
                        .tkFont(.caption)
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
            TileKitSectionCard(title: L10n.t(.recipesSection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
                    if model.deskRecipes.recipes.isEmpty {
                        Text(L10n.t(.noRecipes))
                            .foregroundStyle(TileKitTheme.textSecondary)
                    } else {
                        ForEach(model.deskRecipes.recipes) { recipe in
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(recipe.name)
                                        .tkFont(.body, weight: .medium)
                                    Text(
                                        L10n.t(
                                            .recipeSummary,
                                            recipe.layout,
                                            recipe.mainApp ?? L10n.t(.frontmostShort),
                                            recipe.slots.count
                                        )
                                    )
                                        .tkFont(.caption)
                                        .foregroundStyle(TileKitTheme.textSecondary)
                                }
                                Spacer()
                                Button(L10n.t(.recipeEdit)) { model.openWorkspaceComposer(recipeID: recipe.id) }
                                Button(L10n.t(.recipeRecall)) { model.recallDeskRecipe(recipe) }
                                Button(L10n.t(.recipeDelete), role: .destructive) { model.deleteDeskRecipe(recipe) }
                            }
                            if recipe.id != model.deskRecipes.recipes.last?.id {
                                Divider()
                            }
                        }
                    }

                    HStack {
                        Button(L10n.t(.composeDesk)) { model.openWorkspaceComposer() }
                        Button(L10n.t(.saveCurrentSpace)) {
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
            TileKitSectionCard(title: L10n.t(.mainWindowSection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    LabeledContent(L10n.t(.mainWindowCurrent)) {
                        Text(model.mainAppLabel)
                    }
                    Picker(
                        L10n.t(.mainSidePreference),
                        selection: Binding(
                            get: { model.mainSidePreference },
                            set: { model.setMainSidePreference($0) }
                        )
                    ) {
                        ForEach(MainSidePreference.allCases) { side in
                            Text(side.displayName()).tag(side)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text(L10n.t(.mainSidePreferenceDetail))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    Text(L10n.t(.mainWindowHint))
                        .tkFont(.caption)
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
            TileKitSectionCard(title: L10n.t(.accessibilitySection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
                    HStack {
                        Text(L10n.t(.statusLabel))
                        Spacer()
                        if model.accessibilityTrusted {
                            TileKitStatusPill(title: L10n.t(.statusGranted), kind: .ok, symbol: "checkmark.seal.fill")
                        } else {
                            TileKitStatusPill(title: L10n.t(.statusRequired), kind: .danger, symbol: "xmark.seal.fill")
                        }
                    }

                    Text(L10n.t(.accessibilityExplain))
                        .tkFont(.callout)
                        .foregroundStyle(TileKitTheme.textSecondary)

                    if !model.accessibilityTrusted {
                        TileKitCallout(
                            symbol: "exclamationmark.triangle",
                            title: L10n.t(.actionRequired),
                            detail: L10n.t(.actionRequiredDetail),
                            tint: TileKitTheme.warn
                        )
                        HStack {
                            Button(L10n.t(.openAccessibility)) { model.openAccessibilitySettings() }
                            Button(L10n.t(.recheck)) { model.checkAccessibility(prompt: true) }
                            Button(L10n.t(.quitRelaunch)) { model.relaunchForAccessibility() }
                        }
                    } else {
                        Button(L10n.t(.recheck)) { model.checkAccessibility(prompt: false) }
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
            TileKitSectionCard(title: L10n.t(.daemonSection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceM) {
                    HStack {
                        Text(L10n.t(.statusLabel))
                        Spacer()
                        TileKitStatusPill(
                            title: model.daemonRunning ? L10n.t(.daemonRunning) : L10n.t(.daemonStoppedShort),
                            kind: model.daemonRunning ? .ok : .warn,
                            symbol: model.daemonRunning ? "bolt.horizontal.circle.fill" : "bolt.horizontal.circle"
                        )
                    }
                    HStack {
                        Button(L10n.t(.start)) { model.ensureDaemon() }
                        Button(L10n.t(.stop)) { model.stopDaemon() }
                        Button(L10n.t(.refresh)) { model.refresh(force: true) }
                    }
                    Text(L10n.t(.versionFormat, TileKitVersion.string))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }

            TileKitSectionCard(title: L10n.t(.keyboardSecuritySection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    Toggle(
                        L10n.t(.suspendInterception),
                        isOn: Binding(
                            get: { model.inputInterceptionSuspended },
                            set: { InputInterceptionController.shared.setSuspended($0) }
                        )
                    )
                    Text(L10n.t(.suspendInterceptionDetail))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    if !ModifierHoldMonitor.shared.isEnabled, let err = ModifierHoldMonitor.shared.lastError {
                        Text(err)
                            .tkFont(.caption)
                            .foregroundStyle(TileKitTheme.danger)
                    }
                }
            }

            TileKitSectionCard(title: L10n.t(.infoSection)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    LabeledContent(L10n.t(.statusLine)) {
                        Text(model.spaceSummary)
                            .lineLimit(2)
                    }
                    Button(L10n.t(.copyDiagnostic)) {
                        let text = """
                        TileKit \(TileKitVersion.string)
                        Accessibility: \(model.accessibilityTrusted)
                        Daemon: \(model.daemonRunning)
                        Suspended: \(model.inputInterceptionSuspended)
                        Positioning: \(model.anyPositioningEnabled)
                        Gap: \(model.gap) Ratio: \(model.ratio)
                        Status: \(model.spaceSummary)
                        """
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(text, forType: .string)
                        model.lastMessage = L10n.t(.diagnosticCopied)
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
                        .tkFont(size: 30, weight: .semibold)
                        .foregroundStyle(.white)
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text("TileKit")
                        .tkFont(.title, weight: .semibold)
                    Text(L10n.t(.versionFormat, TileKitVersion.string))
                        .foregroundStyle(TileKitTheme.textSecondary)
                    Text(L10n.t(.aboutTagline))
                        .tkFont(.callout)
                        .foregroundStyle(TileKitTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            TileKitSectionCard(title: L10n.t(.aboutLicenses)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("MIT License")
                            .tkFont(.body, weight: .medium)
                        Text(L10n.t(.aboutCopyright))
                            .foregroundStyle(TileKitTheme.textSecondary)
                        Text("didierbotella@duck.com")
                            .tkFont(.caption)
                            .foregroundStyle(TileKitTheme.textSecondary)
                            .textSelection(.enabled)
                    }
                    Divider().opacity(0.35)
                    Text(L10n.t(.aboutLicenseRectangle))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L10n.t(.aboutLicenseYabai))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            TileKitSectionCard(title: L10n.t(.aboutHelp)) {
                VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                    Button(L10n.t(.showShortcuts)) { model.showDiscoverySheet = true }
                        .keyboardShortcut("/", modifiers: .command)
                    Text(L10n.t(.aboutNoTelemetry))
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
            }
        }
    }
}
