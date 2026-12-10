import SwiftUI
import TileKit

/// Clickable “Suggested” tiling proposals for the menu bar and floating selector.
struct SuggestedLayoutsList: View {
    @Bindable var model: AppModel
    var onPick: ((LayoutKind) -> Void)? = nil
    /// Called with success flag so hosts can keep the panel open on failure.
    var onApplyResult: ((LayoutKind, Bool) -> Void)? = nil
    var limit: Int = 3
    var showStatusLabels: Bool = false
    var showKeyCaps: Bool = false
    /// Single horizontal row of compact glyphs (panel) vs stacked detail rows (menu bar).
    var compactRow: Bool = false

    private var suggestions: [LayoutKind] {
        Array(model.suggestedKinds.prefix(limit))
    }

    var body: some View {
        TileKitSectionCard(title: L10n.t(.suggestionsSection)) {
            if model.previewWindowCount == 0 {
                Text(L10n.t(.noEligibleWindows))
                    .tkFont(.callout)
                    .foregroundStyle(TileKitTheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if suggestions.isEmpty {
                Text(L10n.t(.noCompatibleSuggestions))
                    .tkFont(.callout)
                    .foregroundStyle(TileKitTheme.textSecondary)
            } else if compactRow {
                HStack(spacing: 10) {
                    ForEach(Array(suggestions.enumerated()), id: \.element) { index, kind in
                        compactTile(kind: kind, rank: index + 1)
                    }
                    Spacer(minLength: 0)
                }
            } else {
                VStack(spacing: 6) {
                    ForEach(Array(suggestions.enumerated()), id: \.element) { index, kind in
                        suggestionRow(kind: kind, rank: index + 1)
                    }
                }
            }
        }
    }

    private func compactTile(kind: LayoutKind, rank: Int) -> some View {
        let thumb = model.displayThumbnail(for: kind)
        let state = model.selectorState(for: kind)
        let focused = model.focusedKind == kind
        return Button {
            guard !model.isBusy else { return }
            model.focusedKind = kind
            Task {
                let ok = await model.applyAsync(kind)
                if ok { onPick?(kind) }
                onApplyResult?(kind, ok)
            }
        } label: {
            VStack(spacing: 4) {
                ZStack(alignment: .topLeading) {
                    LayoutGlyphView(
                        thumbnail: thumb,
                        isSelected: state == .active,
                        isFocused: focused,
                        isIncompatible: state == .incompatible,
                        aspectWidthOverHeight: model.workAreaAspect
                    )
                    Text("\(rank)")
                        .tkFont(size: 9, weight: .bold, design: .rounded)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(TileKitTheme.suggest, in: Capsule())
                        .offset(x: 4, y: 4)
                }
                Text(model.intentLabel(for: kind))
                    .tkFont(.caption2, weight: .medium)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(4)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(focused ? TileKitTheme.suggest.opacity(0.10) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(state == .incompatible || model.isBusy)
        .help(LayoutAdvisor.userFacingReason(
            evaluation: LayoutAdvisor.evaluate(kind: kind, context: model.advisorContext),
            context: model.advisorContext
        ))
        .accessibilityLabel(L10n.t(.accessibilitySuggestionRankNamed, rank, model.intentLabel(for: kind)))
    }

    private func suggestionRow(kind: LayoutKind, rank: Int) -> some View {
        let thumb = model.displayThumbnail(for: kind)
        let state = model.selectorState(for: kind)
        let evaluation = LayoutAdvisor.evaluate(kind: kind, context: model.advisorContext)
        let isCurrent = state == .active
        let focused = model.focusedKind == kind
        let reason = LayoutAdvisor.userFacingReason(evaluation: evaluation, context: model.advisorContext)

        return Button {
            guard !model.isBusy else { return }
            model.focusedKind = kind
            Task {
                let ok = await model.applyAsync(kind)
                if ok {
                    onPick?(kind)
                }
                onApplyResult?(kind, ok)
            }
        } label: {
            HStack(spacing: 10) {
                if showKeyCaps {
                    Text("\(rank)")
                        .tkFont(.caption, weight: .semibold, design: .rounded)
                        .foregroundStyle(TileKitTheme.textPrimary)
                        .frame(width: 18, height: 18)
                        .background(TileKitTheme.mutedFill, in: RoundedRectangle(cornerRadius: 4))
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .strokeBorder(TileKitTheme.border, lineWidth: 1)
                        )
                        .accessibilityLabel(L10n.t(.accessibilityShortcutRank, rank))
                }

                LayoutGlyphView(
                    thumbnail: thumb,
                    isSelected: isCurrent,
                    isFocused: focused,
                    isIncompatible: state == .incompatible,
                    aspectWidthOverHeight: model.workAreaAspect
                )

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(model.intentLabel(for: kind))
                            .tkFont(.callout, weight: .semibold)
                        if showStatusLabels, isCurrent {
                            Text(L10n.t(.currentBadge))
                                .tkFont(.caption2, weight: .semibold)
                                .foregroundStyle(TileKitTheme.accent)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(TileKitTheme.accent.opacity(0.12), in: Capsule())
                        }
                    }
                    Text(reason)
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 0)

                Image(systemName: "arrow.right")
                    .tkFont(.body, weight: .semibold)
                    .foregroundStyle(TileKitTheme.accent.opacity(0.85))
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 6)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(focused ? TileKitTheme.suggest.opacity(0.10) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(state == .incompatible || model.isBusy)
        .help(LayoutAdvisor.explanation(kind: kind, context: model.advisorContext))
        .accessibilityLabel(L10n.t(.accessibilitySuggestionNamed, model.intentLabel(for: kind)))
    }
}
