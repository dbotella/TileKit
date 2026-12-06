import AppKit
import SwiftUI
import TileKit

/// DaisyDisk-style radial HUD: colored petals + keycaps + legend adapted to
/// the active keyboard layout (ZQSD / WASD).
@MainActor
final class LayoutWheelHUDController {
    static let shared = LayoutWheelHUDController()

    private let size = NSSize(width: 400, height: 520)
    private var panel: NSPanel?
    private var hosting: NSHostingView<LayoutWheelHUDView>?

    func show(
        session: LayoutWheelSession,
        at center: NSPoint,
        chrome: WheelKeyChrome = .azerty,
        idleHelp: Bool = false,
        banner: String? = nil
    ) {
        let root = LayoutWheelHUDView(
            session: session,
            chrome: chrome,
            idleHelp: idleHelp,
            banner: banner,
            theme: WheelThemeStore.resolved()
        )
        if let hosting {
            hosting.rootView = root
        } else {
            let host = NSHostingView(rootView: root)
            hosting = host
            let panel = NSPanel(
                contentRect: NSRect(origin: .zero, size: size),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isFloatingPanel = true
            panel.level = .screenSaver
            panel.backgroundColor = .clear
            panel.isOpaque = false
            panel.hasShadow = true
            panel.ignoresMouseEvents = true
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            panel.contentView = host
            self.panel = panel
        }
        guard let panel else { return }
        let height = idleHelp ? size.height : 460
        let origin = NSPoint(x: center.x - size.width / 2, y: center.y - height / 2)
        panel.setFrame(NSRect(origin: origin, size: NSSize(width: size.width, height: height)), display: true)
        panel.orderFrontRegardless()
    }

    func update(
        session: LayoutWheelSession,
        chrome: WheelKeyChrome = WheelKeyboardLayout.currentChrome(),
        idleHelp: Bool = false,
        banner: String? = nil
    ) {
        hosting?.rootView = LayoutWheelHUDView(
            session: session,
            chrome: chrome,
            idleHelp: idleHelp,
            banner: banner,
            theme: WheelThemeStore.resolved()
        )
    }

    func hide() {
        panel?.orderOut(nil)
    }
}

struct LayoutWheelHUDView: View {
    var session: LayoutWheelSession
    var chrome: WheelKeyChrome
    var idleHelp: Bool = false
    var banner: String? = nil
    var theme: WheelTheme = WheelThemeStore.resolved()
    /// Compact preview for Settings (hides legend / idle help).
    var compact: Bool = false

    private let outer: CGFloat = 132
    private let inner: CGFloat = 48

    var body: some View {
        VStack(spacing: compact ? 6 : 8) {
            if let banner, !banner.isEmpty {
                Text(banner)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.selection)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(capsuleBackplate)
            }
            if !compact {
                VStack(spacing: 4) {
                    Text(session.label)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(theme.text)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                    if !session.followsRecommendation, let reco = session.recommendationLabel {
                        Text("Suggestion : \(reco) — relâche pour appliquer ton choix")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(theme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: 360)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(capsuleBackplate)
            }

            ZStack {
                Circle()
                    .fill(themeFillStyle)
                    .frame(width: compact ? 220 : 300, height: compact ? 220 : 300)
                    .shadow(color: .black.opacity(0.28), radius: compact ? 8 : 16, y: 4)

                Canvas { context, size in
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    drawPetals(context: context, center: center)
                    if !compact {
                        drawSelectionCursor(context: context, center: center)
                    }
                    drawHubRing(context: context, center: center)
                }
                .frame(width: compact ? 240 : 320, height: compact ? 240 : 320)

                if !compact {
                    if session.layer == .refine, session.organization == .main {
                        edgeChip(.left, title: "Gauche").offset(x: -98, y: 0)
                        edgeChip(.right, title: "Droite").offset(x: 98, y: 0)
                        edgeChip(.top, title: "Haut").offset(x: 0, y: -98)
                        edgeChip(.bottom, title: "Bas").offset(x: 0, y: 98)
                    } else {
                        orgChip(.main, sector: .left).offset(x: -98, y: 0)
                        orgChip(.equal, sector: .right).offset(x: 98, y: 0)
                        orgChip(.grid, sector: .top).offset(x: 0, y: -98)
                        orgChip(.bsp, sector: .bottom).offset(x: 0, y: 98)
                    }
                }

                hub
            }
            .frame(width: compact ? 240 : 320, height: compact ? 240 : 320)

            if !compact, session.layer == .refine {
                Text("Niveau 2 — vise le bord · rapprocher = types")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(theme.selection)
            }

            if !compact {
                legend
                if idleHelp {
                    idleHelpBlock
                }
            }
        }
        .frame(width: compact ? 260 : 400, height: compact ? 260 : (idleHelp ? 520 : 460))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Layout wheel")
        .accessibilityValue(session.label + ". " + chrome.legendLines.joined(separator: ". "))
    }

    private var capsuleBackplate: some View {
        Capsule(style: .continuous)
            .fill(themeFillStyle)
            .shadow(color: .black.opacity(0.2), radius: 8, y: 2)
    }

    private var themeFillStyle: AnyShapeStyle {
        switch theme.backplateKind {
        case .regularMaterial:
            AnyShapeStyle(.regularMaterial.opacity(theme.backplateOpacity))
        case .solid:
            AnyShapeStyle(theme.backplateSolid.opacity(theme.backplateOpacity))
        }
    }

    private var legend: some View {
        VStack(spacing: 4) {
            ForEach(Array(chrome.legendLines.enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(theme.text)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: 380)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(themeFillStyle)
                .shadow(color: .black.opacity(0.18), radius: 8, y: 2)
        )
    }

    private var idleHelpBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Aide (maintenir sans bouger)")
                .font(.caption.weight(.bold))
            Text("1) Types sur les pétales · 2) Plus loin = bord/refine · 3) Relâcher applique")
                .font(.caption2)
            Text("Expert : flick avant 0,4 s · Esc annule · Tab change l’app")
                .font(.caption2)
            Text("P = coup d’œil · X = dessiner · ⇧molette = historique · coin = ancre")
                .font(.caption2)
        }
        .foregroundStyle(theme.text)
        .padding(10)
        .frame(maxWidth: 380, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(theme.chipSelectedFill)
        )
    }

    private var hub: some View {
        VStack(spacing: 3) {
            keyCap(chrome.center, compact: true)
            Text(session.organization == .advisor ? "Suggestion" : session.organization.displayName)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(theme.textSecondary)
                .textCase(.uppercase)
            Text(session.organization == .advisor
                 ? (session.suggestions.first?.displayLabel ?? "—")
                 : (session.mainApp ?? session.selectedIntent.displayLabel))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(theme.text)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .frame(width: compact ? 64 : 78)
        }
        .padding(8)
        .frame(width: compact ? 76 : 92, height: compact ? 76 : 92)
        .background(
            Circle()
                .fill(session.selectedSector == .center ? theme.chipSelectedFill : theme.chipIdleFill)
        )
        .overlay(
            Circle()
                .strokeBorder(
                    session.selectedSector == .center ? theme.selection : theme.stroke,
                    lineWidth: session.selectedSector == .center ? theme.strokeWidthSelected : theme.strokeWidth
                )
        )
        .scaleEffect(session.selectedSector == .center ? 1.05 : 1)
        .animation(.easeOut(duration: 0.12), value: session.selectedSector)
    }

    private func edgeChip(_ edge: LayoutEdge, title: String) -> some View {
        let selected = session.mainEdge == edge
        return Text(title)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(selected ? theme.selection : theme.text)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(selected ? theme.chipSelectedFill : theme.chipIdleFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        selected ? theme.selection : theme.stroke,
                        lineWidth: selected ? theme.strokeWidthSelected : theme.strokeWidth
                    )
            )
            .scaleEffect(selected ? 1.08 : 1)
            .animation(.easeOut(duration: 0.12), value: session.mainEdge)
    }

    private func orgChip(_ org: LayoutWheelOrganization, sector: LayoutWheelSector) -> some View {
        let selected = session.selectedSector == sector
        let recommended = session.recommendedSector == sector
        return VStack(spacing: 3) {
            HStack(spacing: 4) {
                keyCap(chrome.key(for: sector), compact: false)
                if recommended {
                    Text("★")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(theme.recommendMark)
                        .accessibilityLabel("Recommandé")
                }
            }
            OrganizationGlyph(organization: org, session: session, theme: theme)
                .frame(width: 44, height: 30)
            Text(org.displayName)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(selected ? theme.selection : theme.text)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(selected ? theme.chipSelectedFill : theme.chipIdleFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(
                    selected ? theme.selection
                        : (recommended ? theme.recommendMark : theme.stroke),
                    lineWidth: selected ? theme.strokeWidthSelected
                        : (recommended ? theme.strokeWidth + 0.5 : theme.strokeWidth)
                )
        )
        // No extra opacity multiply — idle chips use chipIdleFill contrast directly.
        .scaleEffect(selected ? 1.1 : 1)
        .animation(.easeOut(duration: 0.12), value: session.selectedSector)
    }

    private func keyCap(_ label: String, compact: Bool) -> some View {
        Text(label)
            .font(.system(size: compact ? 10 : 11, weight: .bold, design: .rounded))
            .foregroundStyle(Color.primary)
            .frame(minWidth: compact ? 18 : 22, minHeight: compact ? 16 : 18)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(theme.keyCapFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(theme.keyCapStroke, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.15), radius: 1, y: 1)
    }

    private func drawPetals(context: GraphicsContext, center: CGPoint) {
        let petals: [(LayoutWheelSector, Double, Double)] = [
            (.right, -45, 45),
            (.bottom, 45, 135),
            (.left, 135, 225),
            (.top, 225, 315),
        ]
        for (sector, startDeg, endDeg) in petals {
            let selected = session.selectedSector == sector
            var path = Path()
            path.addArc(
                center: center,
                radius: outer,
                startAngle: .degrees(startDeg),
                endAngle: .degrees(endDeg),
                clockwise: false
            )
            path.addArc(
                center: center,
                radius: inner,
                startAngle: .degrees(endDeg),
                endAngle: .degrees(startDeg),
                clockwise: true
            )
            path.closeSubpath()

            // Single fill opacity — never multiply with a second .opacity on the view.
            let fill: Color = selected
                ? theme.petalSelected
                : (session.selectedSector == .center ? theme.petalAccent(for: sector) : theme.petalIdle)
            context.fill(path, with: .color(fill))
            context.stroke(
                path,
                with: .color(selected ? theme.strokeSelected : theme.stroke),
                lineWidth: selected ? theme.strokeWidthSelected : theme.strokeWidth
            )
        }
    }

    private func drawSelectionCursor(context: GraphicsContext, center: CGPoint) {
        guard session.pointerDistance >= 6 else { return }
        let angle = session.pointerAngle
        let t = min(1, session.pointerDistance / max(session.deadZoneRadius * 2.2, 1))
        let reach = inner + 12 + CGFloat(t) * (outer - inner - 20)
        let tip = CGPoint(
            x: center.x + CGFloat(cos(angle)) * reach,
            y: center.y + CGFloat(sin(angle)) * reach
        )
        var ray = Path()
        ray.move(to: center)
        ray.addLine(to: tip)
        context.stroke(
            ray,
            with: .color(theme.stroke.opacity(0.85)),
            style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 5])
        )
        let glow = Path(ellipseIn: CGRect(x: tip.x - 7, y: tip.y - 7, width: 14, height: 14))
        context.fill(glow, with: .color(theme.pointerGlow))
        let dot = Path(ellipseIn: CGRect(x: tip.x - 4.5, y: tip.y - 4.5, width: 9, height: 9))
        context.fill(dot, with: .color(theme.selection))
        context.stroke(dot, with: .color(theme.strokeSelected), lineWidth: 1.5)
    }

    private func drawHubRing(context: GraphicsContext, center: CGPoint) {
        let ring = Path(
            ellipseIn: CGRect(
                x: center.x - inner,
                y: center.y - inner,
                width: inner * 2,
                height: inner * 2
            )
        )
        context.stroke(ring, with: .color(theme.stroke), lineWidth: theme.strokeWidth)
    }
}

private struct OrganizationGlyph: View {
    var organization: LayoutWheelOrganization
    var session: LayoutWheelSession
    var theme: WheelTheme

    var body: some View {
        GeometryReader { geo in
            let gap: CGFloat = 2
            ZStack {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(theme.chipIdleFill)
                switch organization {
                case .advisor:
                    EmptyView()
                case .main:
                    let r = CGFloat(min(0.85, max(0.15, session.edgeRatio)))
                    switch session.mainEdge {
                    case .left:
                        HStack(spacing: gap) {
                            cell((geo.size.width - gap) * r, geo.size.height, true)
                            cell((geo.size.width - gap) * (1 - r), geo.size.height, false)
                        }
                    case .right:
                        HStack(spacing: gap) {
                            cell((geo.size.width - gap) * (1 - r), geo.size.height, false)
                            cell((geo.size.width - gap) * r, geo.size.height, true)
                        }
                    case .top:
                        VStack(spacing: gap) {
                            cell(geo.size.width, (geo.size.height - gap) * r, true)
                            cell(geo.size.width, (geo.size.height - gap) * (1 - r), false)
                        }
                    case .bottom:
                        VStack(spacing: gap) {
                            cell(geo.size.width, (geo.size.height - gap) * (1 - r), false)
                            cell(geo.size.width, (geo.size.height - gap) * r, true)
                        }
                    }
                case .equal:
                    if session.equalAxis == .horizontal {
                        HStack(spacing: gap) {
                            cell((geo.size.width - gap) / 2, geo.size.height, true)
                            cell((geo.size.width - gap) / 2, geo.size.height, false)
                        }
                    } else {
                        VStack(spacing: gap) {
                            cell(geo.size.width, (geo.size.height - gap) / 2, true)
                            cell(geo.size.width, (geo.size.height - gap) / 2, false)
                        }
                    }
                case .grid:
                    let w = (geo.size.width - gap) / 2
                    let h = (geo.size.height - gap) / 2
                    VStack(spacing: gap) {
                        HStack(spacing: gap) {
                            cell(w, h, true)
                            cell(w, h, false)
                        }
                        HStack(spacing: gap) {
                            cell(w, h, false)
                            cell(w, h, true)
                        }
                    }
                case .bsp:
                    HStack(spacing: gap) {
                        cell((geo.size.width - gap) * 0.55, geo.size.height, true)
                        VStack(spacing: gap) {
                            cell((geo.size.width - gap) * 0.45, (geo.size.height - gap) / 2, false)
                            cell((geo.size.width - gap) * 0.45, (geo.size.height - gap) / 2, false)
                        }
                    }
                }
            }
        }
    }

    private func cell(_ width: CGFloat, _ height: CGFloat, _ main: Bool) -> some View {
        RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(main ? theme.selection : theme.petalIdle)
            .frame(width: max(2, width), height: max(2, height))
    }
}
