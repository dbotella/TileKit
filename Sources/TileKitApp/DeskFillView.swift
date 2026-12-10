import AppKit
import SwiftUI
import TileKit

/// Snap Assist–lite: fill each layout cell from open windows, then apply.
struct DeskFillView: View {
    @Bindable var model: AppModel
    @State private var saveName: String = ""

    private var fill: DeskFillSession? { model.deskFill }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t(.deskFillTitle))
                        .tkFont(.title3, weight: .semibold)
                    if let fill {
                        Text(
                            L10n.t(
                                .deskFillProgress,
                                fill.kind.displayName,
                                fill.focusCell + 1,
                                fill.cellCount
                            )
                        )
                            .tkFont(.caption)
                            .foregroundStyle(TileKitTheme.textSecondary)
                    }
                }
                Spacer()
                Button(L10n.t(.close)) { model.dismissDeskFill() }
                    .keyboardShortcut(.cancelAction)
            }

            if let fill {
                cellStrip(fill)
                Text(L10n.t(.deskFillAvailable))
                    .tkFont(.caption, weight: .semibold)
                    .foregroundStyle(TileKitTheme.textSecondary)
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 120), spacing: 8)],
                    spacing: 8
                ) {
                    ForEach(fill.remaining, id: \.windowID) { cand in
                        Button {
                            assign(cand.windowID)
                        } label: {
                            HStack(spacing: 6) {
                                Image(nsImage: icon(for: cand))
                                    .resizable()
                                    .frame(width: 18, height: 18)
                                Text(cand.ownerName)
                                    .lineLimit(1)
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(TileKitTheme.mutedFill)
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(model.isBusy)
                    }
                }

                HStack {
                    Button(L10n.t(.skip)) { skip() }
                        .disabled(model.isBusy)
                    TextField(L10n.t(.nameDeskOptional), text: $saveName)
                        .textFieldStyle(.roundedBorder)
                    Spacer()
                    Button(L10n.t(.applyAction)) {
                        Task { await model.applyDeskFill(saveAs: saveName.isEmpty ? nil : saveName) }
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(model.isBusy || (fill.orderedWindowIDs.isEmpty))
                }
            } else {
                Text(L10n.t(.deskFillNoSession))
                    .foregroundStyle(TileKitTheme.textSecondary)
            }
        }
        .padding(16)
        .frame(width: 560 * CGFloat(model.panelTextScale), height: 420 * CGFloat(model.panelTextScale))
        .environment(\.tkTextScale, model.panelTextScale)
        .onExitCommand { model.dismissDeskFill() }
        .onKeyPress(.escape) {
            model.dismissDeskFill()
            return .handled
        }
    }

    private func cellStrip(_ fill: DeskFillSession) -> some View {
        HStack(spacing: 8) {
            ForEach(0..<fill.cellCount, id: \.self) { index in
                let id = fill.assignment(for: index)
                let name = id.flatMap { wid in fill.pool.first(where: { $0.windowID == wid })?.ownerName }
                VStack(spacing: 4) {
                    Text("\(index + 1)")
                        .tkFont(.caption2, weight: .bold)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    Text(name ?? L10n.t(.emptyCellShort))
                        .tkFont(.caption, weight: .semibold)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(index == fill.focusCell
                              ? Color.orange.opacity(0.22)
                              : Color.primary.opacity(0.05))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(
                            index == fill.focusCell ? Color.orange : Color.clear,
                            lineWidth: 2
                        )
                )
            }
        }
    }

    private func assign(_ windowID: UInt32) {
        guard var fill = model.deskFill else { return }
        _ = fill.assign(windowID: windowID)
        model.deskFill = fill
        model.refreshPointerChips()
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    private func skip() {
        guard var fill = model.deskFill else { return }
        fill.skip()
        model.deskFill = fill
        model.refreshPointerChips()
    }

    private func icon(for cand: DeskRecipeWindowCandidate) -> NSImage {
        if let bundle = cand.bundleID,
           let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle)
        {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSImage(systemSymbolName: "app.fill", accessibilityDescription: cand.ownerName)
            ?? NSImage(size: NSSize(width: 18, height: 18))
    }
}
