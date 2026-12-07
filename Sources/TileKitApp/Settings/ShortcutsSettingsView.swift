import SwiftUI
import TileKit

/// Product shortcuts browser — KeybindingCatalog is the only source of truth.
struct ShortcutsSettingsView: View {
    @Bindable var model: AppModel
    @Binding var externalQuery: String

    @State private var localQuery = ""
    @State private var filter: ShortcutBrowseFilter = .all

    private var chrome: WheelKeyChrome { WheelKeyboardLayout.currentChrome() }

    private var effectiveQuery: String {
        let local = localQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if !local.isEmpty { return local }
        return externalQuery
    }

    private var groups: [KeybindingCategoryGroup] {
        KeybindingCatalog.groupedByCategory(
            chrome: chrome,
            query: effectiveQuery,
            contexts: filter.contexts
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceL) {
            HStack {
                Text("Clavier détecté : \(chrome.homeRow)")
                    .tkFont(.caption)
                    .foregroundStyle(TileKitTheme.textSecondary)
                Spacer()
                Button("Aide complète…") { model.showDiscoverySheet = true }
                    .controlSize(.small)
            }

            Picker("Filtre", selection: $filter) {
                ForEach(ShortcutBrowseFilter.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            TextField("Filtrer les raccourcis", text: $localQuery)
                .textFieldStyle(.roundedBorder)

            TileKitCallout(
                symbol: "info.circle",
                title: "Source unique : KeybindingCatalog",
                detail: "Pavage / positionnement : interrupteur = raccourci global (off par défaut). Menu natif toujours listé si « Afficher le placement dans le menu » est on. Enregistrement des accords ensuite.",
                tint: TileKitTheme.accent
            )

            if groups.isEmpty {
                TileKitEmptyState(
                    symbol: "keyboard",
                    title: "Aucun raccourci",
                    detail: "Aucun résultat pour ce filtre. Efface la recherche ou change d’onglet."
                )
            } else {
                ForEach(groups) { group in
                    categoryBlock(group)
                }
            }
        }
    }

    private func categoryBlock(_ group: KeybindingCategoryGroup) -> some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
            Text(group.category.title.uppercased())
                .tkFont(.caption, weight: .bold)
                .foregroundStyle(TileKitTheme.textSecondary)

            VStack(spacing: 0) {
                ForEach(Array(group.entries.enumerated()), id: \.element.id) { index, entry in
                    shortcutRow(entry)
                    if index < group.entries.count - 1 {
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

    private func shortcutRow(_ entry: KeybindingEntry) -> some View {
        HStack(alignment: .center, spacing: 12) {
            if let action = entry.placementAction {
                Toggle(
                    isOn: Binding(
                        get: { model.isPlacementEnabled(action) },
                        set: { model.setPlacementEnabled(action, $0) }
                    )
                ) {
                    shortcutLabels(entry)
                }
                .toggleStyle(.switch)
                .controlSize(.small)
            } else {
                shortcutLabels(entry)
            }
            Spacer(minLength: 8)
            if entry.isUnassigned {
                Text(L10n.t(.kbUnassigned))
                    .tkFont(.caption2)
                    .foregroundStyle(TileKitTheme.textSecondary)
            } else {
                HStack(spacing: 4) {
                    ForEach(Array(entry.keys.enumerated()), id: \.offset) { _, token in
                        if token == "/" || token == "ou" {
                            Text(token)
                                .tkFont(.caption2)
                                .foregroundStyle(TileKitTheme.textSecondary)
                        } else {
                            TileKitKeyCap(label: token)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(entry.action), \(entry.scopeLabel), \(entry.keysLabel)")
    }

    private func shortcutLabels(_ entry: KeybindingEntry) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(entry.action)
                .tkFont(.callout)
                .foregroundStyle(TileKitTheme.textPrimary)
            Text(entry.scopeLabel)
                .tkFont(.caption2, weight: .semibold)
                .foregroundStyle(TileKitTheme.textSecondary)
        }
    }
}

enum ShortcutBrowseFilter: String, CaseIterable, Identifiable {
    case all
    case global
    case contextual

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "Tous"
        case .global: return "Globaux"
        case .contextual: return "Contextuels"
        }
    }

    var contexts: Set<KeybindingContext>? {
        switch self {
        case .all: return nil
        case .global: return [.global, .app]
        case .contextual: return [.wheel, .selector]
        }
    }
}
