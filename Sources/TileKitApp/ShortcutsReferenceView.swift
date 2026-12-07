import AppKit
import SwiftUI
import TileKit

/// Full keyboard reference — single source rendered from `KeybindingCatalog`.
struct ShortcutsReferenceView: View {
    var chrome: WheelKeyChrome = WheelKeyboardLayout.currentChrome()
    var showsDismiss: Bool = false
    var onDismiss: (() -> Void)? = nil
    var compact: Bool = false

    private var groups: [KeybindingGroup] {
        KeybindingCatalog.grouped(chrome: chrome)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 10 : 14) {
            header
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(groups, id: \.context.id) { group in
                        section(group)
                    }
                }
            }
            if showsDismiss {
                HStack {
                    Spacer()
                    Button("Compris") { onDismiss?() }
                        .keyboardShortcut(.defaultAction)
                        .controlSize(.large)
                }
            }
        }
        .padding(compact ? 12 : 20)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Raccourcis TileKit")
                .font(compact ? .title3.weight(.semibold) : .title2.weight(.semibold))
            Text("Clavier détecté : \(chrome.homeRow) · les touches de la roue suivent ton layout")
                .font(.caption)
                .foregroundStyle(TileKitTheme.textSecondary)
        }
    }

    private func section(_ group: KeybindingGroup) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(group.context.title)
                .font(.caption.weight(.bold))
                .foregroundStyle(TileKitTheme.textSecondary)
                .textCase(.uppercase)
            VStack(spacing: 0) {
                ForEach(Array(group.entries.enumerated()), id: \.element.id) { index, entry in
                    shortcutRow(entry)
                    if index < group.entries.count - 1 {
                        Divider().opacity(0.35)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.primary.opacity(0.05))
            )
        }
    }

    private func shortcutRow(_ entry: KeybindingEntry) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Group {
                if entry.isUnassigned {
                    Text(L10n.t(.kbUnassigned))
                        .font(.caption2)
                        .foregroundStyle(TileKitTheme.textSecondary)
                } else {
                    HStack(spacing: 4) {
                        ForEach(Array(entry.keys.enumerated()), id: \.offset) { _, token in
                            if token == "/" || token == "ou" {
                                Text(token)
                                    .font(.caption2)
                                    .foregroundStyle(TileKitTheme.textSecondary)
                            } else {
                                KeyCapBadge(token)
                            }
                        }
                    }
                }
            }
            .frame(minWidth: compact ? 120 : 160, alignment: .leading)
            Text(entry.action)
                .font(.callout)
                .foregroundStyle(TileKitTheme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 7)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(entry.keysLabel), \(entry.action)")
    }
}

struct KeyCapBadge: View {
    var label: String

    init(_ label: String) {
        self.label = label
    }

    var body: some View {
        TileKitKeyCap(label: label)
    }
}

struct ShortcutsSheet: View {
    @Bindable var model: AppModel

    var body: some View {
        ShortcutsReferenceView(
            chrome: WheelKeyboardLayout.currentChrome(),
            showsDismiss: true,
            onDismiss: { model.showDiscoverySheet = false }
        )
        .frame(width: 520, height: 560)
        .onExitCommand { model.showDiscoverySheet = false }
        .onKeyPress(.escape) {
            model.showDiscoverySheet = false
            return .handled
        }
    }
}
