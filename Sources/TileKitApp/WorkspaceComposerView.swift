import SwiftUI
import TileKit

/// Graphical desk composition: layout + per-cell app assignment + preview.
struct WorkspaceComposerView: View {
    @Bindable var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var draft: DeskRecipe
    @State private var selectedCell: Int = 0
    @State private var isNew: Bool

    init(model: AppModel, recipe: DeskRecipe? = nil) {
        self.model = model
        if let recipe {
            _draft = State(initialValue: recipe)
            _isNew = State(initialValue: false)
        } else {
            _draft = State(initialValue: DeskRecipe(
                name: model.deskTitle,
                layout: model.activeKind?.rawValue ?? model.focusedKind?.rawValue ?? "columns",
                mainApp: model.mainApp,
                gap: model.gap,
                ratio: model.ratio,
                spaceID: model.primarySpaceID
            ))
            _isNew = State(initialValue: true)
        }
    }

    private var kind: LayoutKind {
        draft.layoutKind ?? .columns
    }

    private var cellCount: Int {
        max(draft.slots.count, max(2, model.previewWindowCount))
    }

    private var previewCells: [LayoutRect] {
        let count = max(cellCount, 1)
        return DeskRecipeAssigner.cellFrames(
            kind: kind,
            cellCount: count,
            workArea: LayoutRect(x: 0, y: 0, width: 1000, height: 640),
            config: draft.layoutConfig
        ).map { frame in
            LayoutRect(
                x: frame.x / 1000,
                y: frame.y / 640,
                width: frame.width / 1000,
                height: frame.height / 640
            )
        }
    }

    private var catalog: [RunningAppIdentity] {
        model.composerAppCatalog
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            HStack(alignment: .top, spacing: 16) {
                formColumn
                previewColumn
            }
            footer
        }
        .padding(16)
        .frame(width: 720 * CGFloat(model.panelTextScale), height: 520 * CGFloat(model.panelTextScale))
        .environment(\.tkTextScale, model.panelTextScale)
        .onAppear {
            model.prepareSelectorPresentation()
            ensureSlots()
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
        .onChange(of: draft.layout) { _, _ in
            ensureSlots()
        }
        .onExitCommand { dismiss() }
        .onKeyPress(.escape) {
            dismiss()
            return .handled
        }
    }

    private var header: some View {
        HStack {
            Text(isNew ? L10n.t(.composerNewRecipe) : L10n.t(.composerEditRecipe))
                .tkFont(.title3, weight: .semibold)
            Spacer()
            Button(L10n.t(.close)) { dismiss() }
                .keyboardShortcut(.cancelAction)
        }
    }

    private var formColumn: some View {
        Form {
            TextField(L10n.t(.nameLabel), text: $draft.name)
            Picker(L10n.t(.layoutLabel), selection: $draft.layout) {
                ForEach(LayoutKind.allCases.filter { LayoutRegistry.descriptor(for: $0).mutatesWindows }, id: \.rawValue) { kind in
                    Text(kind.displayName).tag(kind.rawValue)
                }
            }
            HStack {
                Text(L10n.t(.composerGap, Int(draft.gap ?? model.gap)))
                    .frame(width: 72, alignment: .leading)
                Slider(
                    value: Binding(
                        get: { draft.gap ?? model.gap },
                        set: { draft.gap = $0 }
                    ),
                    in: 0...32,
                    step: 1
                )
            }
            HStack {
                Text(L10n.t(.ratioValue, draft.ratio ?? model.ratio))
                    .frame(width: 72, alignment: .leading)
                Slider(
                    value: Binding(
                        get: { draft.ratio ?? model.ratio },
                        set: { draft.ratio = $0 }
                    ),
                    in: 0.2...0.8,
                    step: 0.05
                )
            }
            HStack {
                Text(L10n.t(.composerPadding, Int(draft.padding ?? 0)))
                    .frame(width: 72, alignment: .leading)
                Slider(
                    value: Binding(
                        get: { draft.padding ?? 0 },
                        set: { draft.padding = $0 }
                    ),
                    in: 0...32,
                    step: 1
                )
            }
            Picker(L10n.t(.emptyCellsLabel), selection: $draft.emptyCellBehavior) {
                Text(L10n.t(.composerLeaveEmpty)).tag(EmptyCellBehavior.leaveEmpty)
                Text(L10n.t(.composerFillFromOverflow)).tag(EmptyCellBehavior.fillFromOverflow)
            }
            Picker(L10n.t(.overflowLabel), selection: $draft.overflowBehavior) {
                Text(L10n.t(.composerLeaveUntiled)).tag(DeskOverflowBehavior.leaveUntiled)
            }
            Picker(L10n.t(.mainAppLabel), selection: Binding(
                get: { draft.mainApp ?? "" },
                set: { draft.mainApp = $0.isEmpty ? nil : $0 }
            )) {
                Text(L10n.t(.composerFrontmost)).tag("")
                ForEach(catalog) { app in
                    Text(app.name).tag(app.name)
                }
            }
            .onChange(of: draft.mainApp) { _, name in
                guard let name, let app = catalog.first(where: { $0.name == name }) else {
                    draft.mainBundleID = nil
                    return
                }
                draft.mainBundleID = app.bundleID
            }

            Section(L10n.t(.cellsSection)) {
                ForEach(draft.slots.indices, id: \.self) { index in
                    cellRow(index)
                }
                HStack {
                    Button(L10n.t(.addCell)) {
                        let index = draft.slots.count
                        draft.slots.append(
                            DeskRecipeSlot(cellIndex: index, ownerName: catalog.first?.name ?? "App")
                        )
                        selectedCell = index
                    }
                    if draft.slots.count > 1 {
                        Button(L10n.t(.removeLastCell), role: .destructive) {
                            draft.slots.removeLast()
                            selectedCell = min(selectedCell, max(0, draft.slots.count - 1))
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(maxWidth: 340)
    }

    private func cellRow(_ index: Int) -> some View {
        let binding = Binding<String>(
            get: { draft.slots[index].ownerName },
            set: { name in
                draft.slots[index].ownerName = name
                draft.slots[index].bundleID = catalog.first(where: { $0.name == name })?.bundleID
                draft.slots[index].cellIndex = index
                draft.slots[index].zone = index == 0 ? "main" : "cell-\(index)"
            }
        )
        return HStack {
            Text(L10n.t(.composerCell, index + 1))
                .tkFont(.caption, weight: .semibold)
                .foregroundStyle(selectedCell == index ? TileKitTheme.focus : .secondary)
                .frame(width: 52, alignment: .leading)
            Picker(L10n.t(.appLabel), selection: binding) {
                ForEach(catalog) { app in
                    Text(app.name).tag(app.name)
                }
            }
            .labelsHidden()
            .onTapGesture { selectedCell = index }
        }
    }

    private var previewColumn: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.t(.composerPreview))
                .tkFont(.caption, weight: .semibold)
                .foregroundStyle(TileKitTheme.textSecondary)
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(TileKitTheme.mutedFill)
                GeometryReader { geo in
                    let cells = previewCells
                    ForEach(Array(cells.enumerated()), id: \.offset) { index, cell in
                        let rect = CGRect(
                            x: cell.x * geo.size.width,
                            y: cell.y * geo.size.height,
                            width: max(4, cell.width * geo.size.width - 2),
                            height: max(4, cell.height * geo.size.height - 2)
                        )
                        let label = index < draft.slots.count ? draft.slots[index].ownerName : "—"
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(index == selectedCell ? TileKitTheme.focus.opacity(0.35) : Color.primary.opacity(0.12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(index == selectedCell ? TileKitTheme.focus : Color.clear, lineWidth: 2)
                            )
                            .overlay(
                                Text(label)
                                    .tkFont(.caption2, weight: .semibold)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.center)
                                    .padding(4)
                            )
                            .frame(width: rect.width, height: rect.height)
                            .position(x: rect.midX, y: rect.midY)
                            .onTapGesture { selectedCell = index }
                    }
                }
                .padding(10)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Text(L10n.t(.composerPreviewNote))
                .tkFont(.caption2)
                .foregroundStyle(TileKitTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var footer: some View {
        HStack {
            if !isNew {
                Button(L10n.t(.duplicate)) {
                    model.duplicateDeskRecipe(draft, as: L10n.t(.composerDuplicateName, draft.name))
                }
                Button(L10n.t(.recipeDelete), role: .destructive) {
                    model.deleteDeskRecipe(draft)
                    dismiss()
                }
            }
            Spacer()
            Button(L10n.t(.saveAction)) {
                ensureSlots()
                model.saveComposerRecipe(draft)
                isNew = false
            }
            .keyboardShortcut("s", modifiers: .command)
            Button(L10n.t(.applyAction)) {
                ensureSlots()
                model.saveComposerRecipe(draft)
                model.recallDeskRecipe(draft)
            }
            .keyboardShortcut(.defaultAction)
        }
    }

    private func ensureSlots() {
        let target = max(2, min(8, max(draft.slots.count, model.previewWindowCount)))
        if draft.slots.isEmpty {
            let owners = catalog.map(\.name)
            draft.slots = (0..<target).map { index in
                let name = index < owners.count ? owners[index] : (owners.first ?? "App")
                let bundle = catalog.first(where: { $0.name == name })?.bundleID
                return DeskRecipeSlot(
                    cellIndex: index,
                    ownerName: name,
                    bundleID: bundle,
                    zone: index == 0 ? "main" : "cell-\(index)"
                )
            }
        } else {
            for index in draft.slots.indices {
                draft.slots[index].cellIndex = index
            }
            while draft.slots.count < target {
                let index = draft.slots.count
                let name = catalog.first?.name ?? "App"
                draft.slots.append(
                    DeskRecipeSlot(
                        cellIndex: index,
                        ownerName: name,
                        bundleID: catalog.first?.bundleID,
                        zone: "cell-\(index)"
                    )
                )
            }
        }
        if let main = draft.mainApp, let app = catalog.first(where: { $0.name == main }) {
            draft.mainBundleID = app.bundleID
        }
    }
}
