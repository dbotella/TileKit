import AppKit
import SwiftUI
import TileKit

/// Native Settings window with sidebar navigation and searchable sections.
struct SettingsRoot: View {
    @Bindable var model: AppModel
    @State private var selection: SettingsSection? = .general
    @State private var searchText = ""

    private var visibleSections: [SettingsSection] {
        SettingsSection.allCases.filter { $0.matches(query: searchText) }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section {
                    ForEach(visibleSections) { section in
                        Label(section.title, systemImage: section.symbol)
                            .tag(section)
                    }
                } header: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("TileKit")
                            .tkFont(.headline)
                            .foregroundStyle(TileKitTheme.textPrimary)
                        Text("\(TileKitVersion.string) · \(L10n.t(.settingsChromeTitle))")
                            .tkFont(.caption)
                            .foregroundStyle(TileKitTheme.textSecondary)
                    }
                    .textCase(nil)
                    .padding(.bottom, 4)
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 180, ideal: 210, max: 260)
        } detail: {
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .searchable(text: $searchText, placement: .sidebar, prompt: L10n.t(.settingsSearchPrompt))
        .onChange(of: searchText) { _, query in
            if let selection, !selection.matches(query: query) {
                self.selection = visibleSections.first
            } else if selection == nil {
                self.selection = visibleSections.first
            }
        }
        .onAppear {
            model.refresh(force: true)
            model.reloadDeskRecipes()
            model.refreshCompetingWindowManagers()
        }
        .sheet(isPresented: $model.showDiscoverySheet) {
            ShortcutsSheet(model: model)
        }
        .frame(minWidth: 780, minHeight: 520)
        .environment(\.tkTextScale, model.panelTextScale)
        .tileKitChrome(model.resolvedChrome)
        .id(model.languagePreference)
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
    }

    @ViewBuilder
    private var detail: some View {
        if let selection {
            SettingsDetailChrome(section: selection) {
                switch selection {
                case .general:
                    GeneralSettingsView(model: model)
                case .appearance:
                    AppearanceSettingsView(model: model)
                case .shortcuts:
                    ShortcutsSettingsView(model: model, externalQuery: $searchText)
                case .wheel:
                    WheelSettingsView(model: model)
                case .placement:
                    PlacementSettingsView(model: model)
                case .tiling:
                    TilingSettingsView(model: model)
                case .desks:
                    DesksSettingsView(model: model)
                case .applications:
                    ApplicationsSettingsView(model: model)
                case .permissions:
                    PermissionsSettingsView(model: model)
                case .diagnostics:
                    DiagnosticsSettingsView(model: model)
                case .about:
                    AboutSettingsView(model: model)
                }
            }
        } else {
            TileKitEmptyState(
                symbol: "magnifyingglass",
                title: L10n.t(.settingsSearchEmptyTitle),
                detail: L10n.t(.settingsSearchEmptyDetail)
            )
        }
    }
}

private struct SettingsDetailChrome<Content: View>: View {
    var section: SettingsSection
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TileKitTheme.spaceL) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(section.title)
                        .tkFont(.title2, weight: .semibold)
                    Text(section.subtitle)
                        .tkFont(.callout)
                        .foregroundStyle(TileKitTheme.textSecondary)
                }
                content
            }
            .padding(TileKitTheme.spaceXL)
            .frame(maxWidth: 720, alignment: .leading)
        }
        .background(TileKitTheme.panelBackground)
    }
}
