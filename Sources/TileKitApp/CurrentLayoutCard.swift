import SwiftUI
import TileKit

struct CurrentLayoutCard: View {
    @Bindable var model: AppModel
    var showActions: Bool = true

    var body: some View {
        TileKitSectionCard(title: "Bureau actuel") {
            HStack(spacing: 10) {
                glyph
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .tkFont(.callout, weight: .semibold)
                    Text(detail)
                        .tkFont(.caption)
                        .foregroundStyle(TileKitTheme.textSecondary)
                    if case .managed = model.deskChrome {
                        Text(model.mainWindowDetailLine)
                            .tkFont(.caption2)
                            .foregroundStyle(TileKitTheme.textSecondary)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
                if showActions {
                    VStack(alignment: .trailing, spacing: 6) {
                        Button(model.undoLabel) { model.undoLastLayout() }
                            .disabled(!model.canUndo || model.isBusy)
                            .help(model.undoLabel)
                        Button("Arrêt") { model.off(all: false) }
                            .disabled(model.isBusy)
                    }
                    .controlSize(.small)
                }
            }
        }
    }

    @ViewBuilder
    private var glyph: some View {
        switch model.deskChrome {
        case .managed(let kind, _):
            LayoutGlyphView(
                thumbnail: model.displayThumbnail(for: kind),
                isSelected: true,
                aspectWidthOverHeight: model.workAreaAspect
            )
        default:
            Image(nsImage: model.menuBarIcon)
                .renderingMode(.template)
                .frame(width: 78, height: max(44, 78 / model.workAreaAspect))
                .background(TileKitTheme.mutedFill, in: RoundedRectangle(cornerRadius: 8))
        }
    }

    private var title: String {
        switch model.deskChrome {
        case .managed(let kind, _): return model.intentLabel(for: kind)
        case .unmanaged: return "Arrêt"
        case .daemonStopped: return "Daemon arrêté"
        case .unavailable: return "Spaces indisponibles"
        }
    }

    private var detail: String {
        switch model.deskChrome {
        case .managed(let kind, let policy):
            return UserFacingCopy.currentLayoutDetail(kind: kind, policy: policy)
        case .unmanaged:
            return "Ce Space n’est pas pavé tant que tu n’appliques pas une disposition"
        case .daemonStopped:
            return "Démarre le daemon pour activer le tiling dynamique"
        case .unavailable:
            return UserFacingCopy.unavailableSpaces()
        }
    }
}
