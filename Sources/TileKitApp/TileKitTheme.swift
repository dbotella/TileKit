import AppKit
import SwiftUI
import TileKit

/// TileKit design system — spacing/type are fixed; colors follow `AppChromeStore`
/// (same presets as the layout wheel).
enum TileKitTheme {
    @MainActor
    private static var chrome: AppChromePalette { AppChromeStore.current }

    @MainActor static var accent: Color { chrome.accent }
    @MainActor static var focus: Color { chrome.focus }
    @MainActor static var ok: Color { chrome.ok }
    @MainActor static var danger: Color { chrome.danger }
    @MainActor static var warn: Color { chrome.warn }

    @MainActor static var panelBackground: Color { chrome.panelBackground }
    @MainActor static var cardFill: Color { chrome.cardFill }
    @MainActor static var border: Color { chrome.border }
    @MainActor static var mutedFill: Color { chrome.mutedFill }
    @MainActor static var suggest: Color { chrome.suggest }
    @MainActor static var textPrimary: Color { chrome.textPrimary }
    @MainActor static var textSecondary: Color { chrome.textSecondary }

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
    var tint: Color?
    var scale: Double = 1

    var body: some View {
        let tint = self.tint ?? TileKitTheme.accent
        HStack(alignment: .top, spacing: TileKitTheme.spaceS) {
            Image(systemName: symbol)
                .tkFont(.callout)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .tkFont(.subheadline, weight: .semibold)
                    .foregroundStyle(tint)
                Text(detail)
                    .tkFont(.callout)
                    .foregroundStyle(TileKitTheme.textSecondary)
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
                .tkFont(.subheadline, weight: .semibold)
                .foregroundStyle(TileKitTheme.textPrimary)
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
            .tkFont(.caption, weight: .semibold)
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
        case .neutral: return TileKitTheme.textSecondary
        }
    }
}

struct TileKitKeyCap: View {
    var label: String

    var body: some View {
        Text(label)
            .tkFont(size: 11, weight: .semibold, design: .monospaced)
            .foregroundStyle(TileKitTheme.textPrimary)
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
                .tkFont(size: 36, weight: .light)
                .foregroundStyle(TileKitTheme.accent)
                .accessibilityHidden(true)
            Text(title)
                .tkFont(.headline)
                .foregroundStyle(TileKitTheme.textPrimary)
            Text(detail)
                .tkFont(.callout)
                .foregroundStyle(TileKitTheme.textSecondary)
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
                    .tkFont(.caption)
                    .foregroundStyle(TileKitTheme.textPrimary)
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
            Label(L10n.t(.menuUndoHelp, label), systemImage: "arrow.uturn.backward")
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(TileKitTheme.cardFill, in: Capsule())
                .overlay(Capsule().strokeBorder(TileKitTheme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.t(.accessibilityUndoNamed, label))
    }
}

/// Applies chrome colors so solid dark themes stay readable even when macOS is in Light mode.
/// MenuBarExtra ignores SwiftUI `preferredColorScheme` alone — we also force the NSWindow appearance.
struct TileKitChromeHost<Content: View>: View {
    var chrome: AppChromePalette
    @ViewBuilder var content: Content

    var body: some View {
        Group {
            if let scheme = chrome.preferredColorScheme {
                content
                    .environment(\.colorScheme, scheme)
                    .preferredColorScheme(scheme)
            } else {
                content
            }
        }
        .tint(chrome.accent)
        .foregroundStyle(chrome.textPrimary)
        .background(chrome.panelBackground)
        .background(TileKitWindowAppearanceBinder(chrome: chrome))
    }
}

/// Forces Aqua / Dark Aqua on the hosting window (MenuBarExtra + panels).
private struct TileKitWindowAppearanceBinder: NSViewRepresentable {
    var chrome: AppChromePalette

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { apply(to: view.window) }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { apply(to: nsView.window) }
    }

    private func apply(to window: NSWindow?) {
        guard let window else { return }
        switch chrome.preferredColorScheme {
        case .some(.dark):
            window.appearance = NSAppearance(named: .darkAqua)
        case .some(.light):
            window.appearance = NSAppearance(named: .aqua)
        default:
            window.appearance = nil
        }
        if !chrome.usesSystemMaterials {
            window.backgroundColor = NSColor(chrome.panelBackground)
            window.isOpaque = true
        }
    }
}

extension View {
    /// Force readable text/background for the active app chrome preset.
    func tileKitChrome(_ chrome: AppChromePalette) -> some View {
        TileKitChromeHost(chrome: chrome) { self }
    }
}

// MARK: - Panel text scale (⌘+ / ⌘−)

/// Text multiplier for TileKit panels. Set once at a panel root with
/// `.environment(\.tkTextScale, model.panelTextScale)`; read by `.tkFont`.
/// Replaces `scaleEffect`, which blurs text and clips the hosting window.
private struct TKTextScaleKey: EnvironmentKey {
    static let defaultValue: Double = 1
}

extension EnvironmentValues {
    var tkTextScale: Double {
        get { self[TKTextScaleKey.self] }
        set { self[TKTextScaleKey.self] = newValue }
    }
}

private struct TKScaledFont: ViewModifier {
    @Environment(\.tkTextScale) private var scale
    let baseSize: CGFloat
    let weight: Font.Weight
    let design: Font.Design

    func body(content: Content) -> some View {
        content.font(.system(size: (baseSize * CGFloat(scale)).rounded(), weight: weight, design: design))
    }
}

enum TKTextMetrics {
    /// System point size of a text style (asked of AppKit, not hard-coded).
    static func pointSize(_ style: Font.TextStyle) -> CGFloat {
        let nsStyle: NSFont.TextStyle
        switch style {
        case .largeTitle: nsStyle = .largeTitle
        case .title: nsStyle = .title1
        case .title2: nsStyle = .title2
        case .title3: nsStyle = .title3
        case .headline: nsStyle = .headline
        case .subheadline: nsStyle = .subheadline
        case .callout: nsStyle = .callout
        case .footnote: nsStyle = .footnote
        case .caption: nsStyle = .caption1
        case .caption2: nsStyle = .caption2
        default: nsStyle = .body
        }
        return NSFont.preferredFont(forTextStyle: nsStyle).pointSize
    }
}

extension View {
    /// Text style scaled by `tkTextScale`.
    func tkFont(_ style: Font.TextStyle, weight: Font.Weight = .regular, design: Font.Design = .default) -> some View {
        modifier(TKScaledFont(baseSize: TKTextMetrics.pointSize(style), weight: weight, design: design))
    }

    /// Fixed point size scaled by `tkTextScale` (badges, small glyph labels).
    func tkFont(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> some View {
        modifier(TKScaledFont(baseSize: size, weight: weight, design: design))
    }
}
