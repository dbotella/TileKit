import SwiftUI

/// TileKit design system — native SwiftUI, HotkeyClash discipline (verdict first,
/// never color alone), teal accent as product identity.
enum TileKitTheme {
    /// Brand accent — pétrole / turquoise.
    static let accent = Color(red: 0.18, green: 0.52, blue: 0.58)
    /// Keyboard / focus highlight (not the only cue).
    static let focus = Color.orange
    static let ok = Color(red: 0.22, green: 0.62, blue: 0.38)
    static let danger = Color(red: 0.82, green: 0.28, blue: 0.28)
    static let warn = Color.orange

    static let panelBackground = Color(nsColor: .windowBackgroundColor)
    static let cardFill = Color(nsColor: .controlBackgroundColor)
    static let border = Color.primary.opacity(0.12)
    static let mutedFill = Color.primary.opacity(0.06)
    static let suggest = focus

    static let cardRadius: CGFloat = 10
    static let glyphRadius: CGFloat = 8
    static let calloutRadius: CGFloat = 8
    static let keyCapRadius: CGFloat = 5

    static let spaceXS: CGFloat = 4
    static let spaceS: CGFloat = 8
    static let spaceM: CGFloat = 12
    static let spaceL: CGFloat = 16
    static let spaceXL: CGFloat = 24

    static func titleFont(_ scale: Double = 1) -> Font {
        .system(size: 20 * scale, weight: .semibold)
    }

    static func sectionFont(_ scale: Double = 1) -> Font {
        .system(size: 13 * scale, weight: .semibold)
    }

    static func bodyFont(_ scale: Double = 1) -> Font {
        .system(size: 13 * scale)
    }

    static func captionFont(_ scale: Double = 1) -> Font {
        .system(size: 11 * scale)
    }

    static func monoFont(_ scale: Double = 1) -> Font {
        .system(size: 11 * scale, weight: .semibold, design: .monospaced)
    }
}

struct TileKitCallout: View {
    var symbol: String
    var title: String
    var detail: String
    var tint: Color = TileKitTheme.accent
    var scale: Double = 1

    var body: some View {
        HStack(alignment: .top, spacing: TileKitTheme.spaceS) {
            Image(systemName: symbol)
                .font(.callout)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(TileKitTheme.sectionFont(scale))
                    .foregroundStyle(tint)
                Text(detail)
                    .font(TileKitTheme.bodyFont(scale))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(TileKitTheme.spaceM)
        .background(tint.opacity(0.08), in: RoundedRectangle(cornerRadius: TileKitTheme.calloutRadius))
        .accessibilityElement(children: .combine)
    }
}

struct TileKitSectionCard<Content: View>: View {
    var title: String
    var scale: Double = 1
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(TileKitTheme.sectionFont(scale))
                .foregroundStyle(.primary)
                .padding(.horizontal, 4)
                .padding(.bottom, TileKitTheme.spaceS)

            VStack(spacing: 0) {
                content
            }
            .padding(TileKitTheme.spaceM)
            .background(TileKitTheme.cardFill)
            .clipShape(RoundedRectangle(cornerRadius: TileKitTheme.cardRadius))
            .overlay(
                RoundedRectangle(cornerRadius: TileKitTheme.cardRadius)
                    .stroke(TileKitTheme.border, lineWidth: 1)
            )
        }
    }
}

struct TileKitStatusPill: View {
    enum Kind { case ok, warn, danger, neutral }

    var title: String
    var kind: Kind
    var symbol: String

    var body: some View {
        Label(title, systemImage: symbol)
            .font(TileKitTheme.captionFont())
            .fontWeight(.semibold)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .foregroundStyle(foreground)
            .background(foreground.opacity(0.12), in: Capsule())
            .accessibilityElement(children: .combine)
    }

    private var foreground: Color {
        switch kind {
        case .ok: return TileKitTheme.ok
        case .warn: return TileKitTheme.warn
        case .danger: return TileKitTheme.danger
        case .neutral: return .secondary
        }
    }
}

struct TileKitKeyCap: View {
    var label: String

    var body: some View {
        Text(label)
            .font(TileKitTheme.monoFont())
            .foregroundStyle(.primary)
            .padding(.horizontal, label.count > 3 ? 6 : 7)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: TileKitTheme.keyCapRadius, style: .continuous)
                    .fill(TileKitTheme.cardFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: TileKitTheme.keyCapRadius, style: .continuous)
                    .strokeBorder(TileKitTheme.border, lineWidth: 1)
            )
    }
}

struct TileKitEmptyState: View {
    var symbol: String
    var title: String
    var detail: String

    var body: some View {
        VStack(spacing: TileKitTheme.spaceM) {
            Image(systemName: symbol)
                .font(.system(size: 36, weight: .light))
                .foregroundStyle(TileKitTheme.accent)
                .accessibilityHidden(true)
            Text(title)
                .font(.headline)
            Text(detail)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(TileKitTheme.spaceXL)
        .accessibilityElement(children: .combine)
    }
}

struct TileKitErrorBanner<Actions: View>: View {
    var message: String
    @ViewBuilder var actions: () -> Actions

    var body: some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
            HStack(alignment: .top, spacing: TileKitTheme.spaceS) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(TileKitTheme.danger)
                    .accessibilityHidden(true)
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            actions()
        }
        .padding(TileKitTheme.spaceM)
        .background(TileKitTheme.danger.opacity(0.08), in: RoundedRectangle(cornerRadius: TileKitTheme.calloutRadius))
        .accessibilityElement(children: .contain)
    }
}

extension TileKitErrorBanner where Actions == EmptyView {
    init(message: String) {
        self.init(message: message) { EmptyView() }
    }
}

struct TileKitUndoToast: View {
    var label: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("Annuler · \(label)", systemImage: "arrow.uturn.backward")
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(TileKitTheme.cardFill, in: Capsule())
                .overlay(Capsule().strokeBorder(TileKitTheme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Annuler \(label)")
    }
}
