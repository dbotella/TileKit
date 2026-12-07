import AppKit
import SwiftUI
import TileKit

struct UsageOnboardingView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: TileKitTheme.spaceL) {
            VStack(alignment: .leading, spacing: TileKitTheme.spaceS) {
                Text(L10n.t(.usageOnboardingTitle))
                    .tkFont(.title2, weight: .semibold)
                    .foregroundStyle(TileKitTheme.textPrimary)
                Text(L10n.t(.usageOnboardingSubtitle))
                    .tkFont(.callout)
                    .foregroundStyle(TileKitTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: TileKitTheme.spaceM) {
                ForEach(UsagePreset.choosable) { preset in
                    usageCard(preset)
                }
            }

            if model.rectangleShortcutConflict {
                TileKitCallout(
                    symbol: "exclamationmark.triangle",
                    title: L10n.t(.usageRectangleConflict),
                    detail: model.competingWindowManagers.joined(separator: ", "),
                    tint: TileKitTheme.warn
                )
            }

            TileKitCallout(
                symbol: "keyboard",
                title: L10n.t(.usageThirdsDifferFromRectangle),
                detail: "",
                tint: TileKitTheme.textSecondary
            )
        }
        .padding(24)
        .frame(width: 440 * CGFloat(model.panelTextScale))
        .environment(\.tkTextScale, model.panelTextScale)
        .tileKitChrome(model.resolvedChrome)
        .alert(
            L10n.t(.usageConfirmTitle),
            isPresented: Binding(
                get: { model.usageConfirmManagedCount > 0 },
                set: { if !$0 { model.cancelPendingUsagePreset() } }
            )
        ) {
            Button(L10n.t(.usageConfirmDisable), role: .destructive) {
                model.confirmPendingUsagePreset()
                UsageOnboardingController.shared.hide()
            }
            Button(L10n.t(.usageCancel), role: .cancel) {
                model.cancelPendingUsagePreset()
            }
        } message: {
            Text(L10n.t(.usageConfirmDetail, model.usageConfirmManagedCount))
        }
        .onChange(of: model.showUsageOnboarding) { _, show in
            if !show {
                UsageOnboardingController.shared.hide()
            }
        }
    }

    private func usageCard(_ preset: UsagePreset) -> some View {
        Button {
            if model.requestUsagePreset(preset) {
                UsageOnboardingController.shared.hide()
            }
        } label: {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: symbol(for: preset))
                    .tkFont(.title2)
                    .foregroundStyle(TileKitTheme.accent)
                    .frame(width: 28, alignment: .center)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title(for: preset))
                        .tkFont(.headline)
                        .foregroundStyle(TileKitTheme.textPrimary)
                    Text(detail(for: preset))
                        .tkFont(.callout)
                        .foregroundStyle(TileKitTheme.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .tkFont(.caption, weight: .semibold)
                    .foregroundStyle(TileKitTheme.textSecondary)
                    .padding(.top, 6)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(TileKitTheme.cardFill, in: RoundedRectangle(cornerRadius: TileKitTheme.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: TileKitTheme.cardRadius, style: .continuous)
                    .stroke(TileKitTheme.border, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title(for: preset)). \(detail(for: preset))")
    }

    private func title(for preset: UsagePreset) -> String {
        switch preset {
        case .placement: return L10n.t(.usagePlacement)
        case .paving: return L10n.t(.usagePaving)
        case .both: return L10n.t(.usageBoth)
        case .custom: return L10n.t(.usageCustom)
        }
    }

    private func detail(for preset: UsagePreset) -> String {
        switch preset {
        case .placement: return L10n.t(.usagePlacementDetail)
        case .paving: return L10n.t(.usagePavingDetail)
        case .both: return L10n.t(.usageBothDetail)
        case .custom: return L10n.t(.usageCustomDetail)
        }
    }

    private func symbol(for preset: UsagePreset) -> String {
        switch preset {
        case .placement: return "rectangle.split.2x1"
        case .paving: return "square.grid.3x3"
        case .both: return "rectangle.split.3x1"
        case .custom: return "slider.horizontal.3"
        }
    }
}

@MainActor
final class UsageOnboardingController {
    static let shared = UsageOnboardingController()

    private var panel: NSPanel?
    private var hosting: NSHostingView<UsageOnboardingView>?

    func show(model: AppModel) {
        let panel = ensurePanel(model: model)
        hosting?.rootView = UsageOnboardingView(model: model)
        NSApp.activate(ignoringOtherApps: true)
        panel.center()
        panel.makeKeyAndOrderFront(nil)
    }

    func hide() {
        panel?.orderOut(nil)
    }

    private func ensurePanel(model: AppModel) -> NSPanel {
        if let panel {
            hosting?.rootView = UsageOnboardingView(model: model)
            return panel
        }
        let root = UsageOnboardingView(model: model)
        let host = NSHostingView(rootView: root)
        hosting = host
        host.frame = NSRect(x: 0, y: 0, width: 480, height: 420)

        let panel = NSPanel(
            contentRect: host.frame,
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.title = "TileKit"
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.contentView = host
        panel.isMovableByWindowBackground = true
        self.panel = panel
        return panel
    }
}
