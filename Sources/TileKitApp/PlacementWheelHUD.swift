import AppKit
import SwiftUI
import TileKit

/// Compass HUD: direction = place, size pills = ½·⅔·⅓.
@MainActor
final class PlacementWheelHUDController {
    static let shared = PlacementWheelHUDController()

    private let size = NSSize(width: 400, height: 500)
    private var panel: NSPanel?
    private var hosting: NSHostingView<PlacementWheelHUDView>?

    func show(
        session: PlacementWheelSession,
        at center: NSPoint,
        chrome: WheelKeyChrome = WheelKeyboardLayout.currentChrome(),
        managedBanner: String? = nil,
        cornersDisabled: Bool = false
    ) {
        let root = PlacementWheelHUDView(
            session: session,
            chrome: chrome,
            theme: WheelThemeStore.resolved(),
            managedBanner: managedBanner,
            cornersDisabled: cornersDisabled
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
            // Stay below screenSaver; floating is enough and avoids WindowServer thrash.
            panel.level = .floating
            panel.backgroundColor = .clear
            panel.isOpaque = false
            panel.hasShadow = true
            panel.ignoresMouseEvents = true
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            panel.contentView = host
            self.panel = panel
        }
        guard let panel else { return }
        let origin = NSPoint(x: center.x - size.width / 2, y: center.y - size.height / 2)
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        panel.orderFrontRegardless()
    }

    func update(
        session: PlacementWheelSession,
        chrome: WheelKeyChrome = WheelKeyboardLayout.currentChrome(),
        managedBanner: String? = nil,
        cornersDisabled: Bool = false
    ) {
        hosting?.rootView = PlacementWheelHUDView(
            session: session,
            chrome: chrome,
            theme: WheelThemeStore.resolved(),
            managedBanner: managedBanner,
            cornersDisabled: cornersDisabled
        )
    }

    func hide() {
        panel?.orderOut(nil)
    }
}

struct PlacementWheelHUDView: View {
    var session: PlacementWheelSession
    var chrome: WheelKeyChrome = WheelKeyboardLayout.currentChrome()
    var theme: WheelTheme = WheelThemeStore.resolved()
    var managedBanner: String? = nil
    var cornersDisabled: Bool = false
    var compact: Bool = false

    private let outer: CGFloat = 128
    private let inner: CGFloat = 44

    private var cornerUnavailable: Bool {
        cornersDisabled && session.selected.isCorner
    }

    var body: some View {
        VStack(spacing: compact ? 6 : 10) {
            if !compact {
                if let managedBanner, !managedBanner.isEmpty {
                    HStack(spacing: 6) {
                        Image(systemName: "square.split.2x1")
                            .font(.caption.weight(.bold))
                        Text(managedBanner)
                            .font(.caption.weight(.semibold))
                            .multilineTextAlignment(.leading)
                    }
                    .foregroundStyle(theme.selection)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .frame(maxWidth: 360, alignment: .leading)
                    .background(capsuleBackplate)
                }

                Text(L10n.t(.placementWheelBanner))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(theme.selection)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(capsuleBackplate)

                VStack(spacing: 4) {
                    Text(
                        cornerUnavailable
                            ? L10n.t(.placementCornerUnavailable)
                            : session.target.shortLabel
                    )
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(theme.text)
                        .multilineTextAlignment(.center)
                    Text(
                        cornersDisabled
                            ? L10n.t(.placementManagedIntentHint)
                            : L10n.t(.placementWheelIntentHint)
                    )
                        .font(.caption.weight(.medium))
                        .foregroundStyle(theme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .frame(maxWidth: 360)
                .background(capsuleBackplate)
            }

            ZStack {
                Circle()
                    .fill(themeFillStyle)
                    .frame(width: compact ? 220 : 290, height: compact ? 220 : 290)
                    .shadow(color: .black.opacity(0.28), radius: compact ? 8 : 16, y: 4)

                Canvas { context, size in
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    drawPetals(context: context, center: center)
                    drawHubRing(context: context, center: center)
                }
                .frame(width: compact ? 240 : 310, height: compact ? 240 : 310)

                if !compact {
                    petalChip(.left).offset(x: -100, y: 0)
                    petalChip(.right).offset(x: 100, y: 0)
                    petalChip(.top).offset(x: 0, y: -100)
                    petalChip(.bottom).offset(x: 0, y: 100)
                    petalChip(.topLeft).offset(x: -72, y: -72)
                        .opacity(cornersDisabled ? 0.28 : 1)
                    petalChip(.topRight).offset(x: 72, y: -72)
                        .opacity(cornersDisabled ? 0.28 : 1)
                    petalChip(.bottomLeft).offset(x: -72, y: 72)
                        .opacity(cornersDisabled ? 0.28 : 1)
                    petalChip(.bottomRight).offset(x: 72, y: 72)
                        .opacity(cornersDisabled ? 0.28 : 1)
                }

                hub
            }
            .frame(width: compact ? 240 : 310, height: compact ? 240 : 310)

            if !compact {
                sizePills
                legend
            }
        }
        .frame(width: compact ? 260 : 400, height: compact ? 260 : 500)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.t(.placementWheelBanner))
        .accessibilityValue(
            session.target.shortLabel + ". " + chrome.placementLegendLines.joined(separator: ". ")
        )
    }

    private var legend: some View {
        VStack(spacing: 2) {
            ForEach(Array(chrome.placementLegendLines.enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(theme.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(capsuleBackplate)
    }

    @ViewBuilder
    private var sizePills: some View {
        if session.showsSizePills {
            HStack(spacing: 8) {
                ForEach(PlacementSizeStep.allCases) { step in
                    let active = session.sizeIndex == step.rawValue
                    Text(step.label)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(active ? theme.selection : theme.textSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule(style: .continuous)
                                .fill(active ? theme.chipSelectedFill : theme.chipIdleFill)
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(
                                    active ? theme.selection : theme.stroke,
                                    lineWidth: active ? theme.strokeWidthSelected : theme.strokeWidth
                                )
                        )
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(capsuleBackplate)
        } else if session.selected == .center {
            HStack(spacing: 8) {
                hubPill(title: L10n.t(.placementHubMaximize), active: session.sizeIndex == 0)
                hubPill(title: L10n.t(.placementHubCenter), active: session.sizeIndex == 1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(capsuleBackplate)
        }
    }

    private func hubPill(title: String, active: Bool) -> some View {
        Text(title)
            .font(.caption.weight(.bold))
            .foregroundStyle(active ? theme.selection : theme.textSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                Capsule(style: .continuous)
                    .fill(active ? theme.chipSelectedFill : theme.chipIdleFill)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(
                        active ? theme.selection : theme.stroke,
                        lineWidth: active ? theme.strokeWidthSelected : theme.strokeWidth
                    )
            )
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

    private var hub: some View {
        let selected = session.selected == .center
        return VStack(spacing: 4) {
            if !compact {
                keyCap(chrome.placementKey(for: .center), compact: true)
            }
            PlacementGeometryGlyph(
                cells: session.target.relativeCells,
                fill: theme.selection,
                desk: theme.stroke.opacity(0.35)
            )
            .frame(width: compact ? 40 : 52, height: compact ? 28 : 36)
            Text(cornersDisabled ? L10n.t(.placementHubMain) : L10n.t(.placementHubOneWindow))
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(theme.textSecondary)
                .textCase(.uppercase)
        }
        .padding(10)
        .frame(width: compact ? 76 : 96, height: compact ? 76 : 96)
        .background(
            Circle()
                .fill(selected ? theme.chipSelectedFill : theme.chipIdleFill)
        )
        .overlay(
            Circle()
                .strokeBorder(
                    selected ? theme.selection : theme.stroke,
                    lineWidth: selected ? theme.strokeWidthSelected : theme.strokeWidth
                )
        )
        .scaleEffect(selected ? 1.05 : 1)
        .animation(.easeOut(duration: 0.12), value: session.selected)
        .animation(.easeOut(duration: 0.12), value: session.sizeIndex)
    }

    private func petalChip(_ slot: PlacementWheelSlot) -> some View {
        let selected = session.selected == slot
        let target = selected
            ? session.target
            : PlacementCompassTarget(slot: slot, sizeIndex: 0)
        return VStack(spacing: 3) {
            keyCap(chrome.placementKey(for: slot), compact: slot.isCorner)
            PlacementGeometryGlyph(
                cells: target.relativeCells,
                fill: selected ? theme.selection : theme.text.opacity(0.85),
                desk: theme.stroke.opacity(0.4)
            )
            .frame(width: slot.isCorner ? 28 : 36, height: slot.isCorner ? 20 : 26)
        }
        .padding(.horizontal, slot.isCorner ? 6 : 8)
        .padding(.vertical, slot.isCorner ? 5 : 7)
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
        .scaleEffect(selected ? 1.12 : 1)
        .animation(.easeOut(duration: 0.12), value: session.selected)
        .animation(.easeOut(duration: 0.12), value: session.sizeIndex)
        .accessibilityLabel(target.shortLabel + ", " + chrome.placementKey(for: slot))
    }

    private func keyCap(_ label: String, compact: Bool) -> some View {
        Text(label)
            .font(.system(size: compact ? 9 : 11, weight: .bold, design: .rounded))
            .foregroundStyle(Color.primary)
            .frame(minWidth: compact ? 16 : 22, minHeight: compact ? 14 : 18)
            .padding(.horizontal, compact ? 3 : 5)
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
        let petals: [(PlacementWheelSlot, Double, Double)] = [
            (.right, -22.5, 22.5),
            (.bottomRight, 22.5, 67.5),
            (.bottom, 67.5, 112.5),
            (.bottomLeft, 112.5, 157.5),
            (.left, 157.5, 202.5),
            (.topLeft, 202.5, 247.5),
            (.top, 247.5, 292.5),
            (.topRight, 292.5, 337.5),
        ]
        for (slot, startDeg, endDeg) in petals {
            let selected = session.selected == slot
            let disabled = cornersDisabled && slot.isCorner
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
            let fill: Color = {
                if disabled { return theme.petalIdle.opacity(0.28) }
                return selected ? theme.petalSelected : theme.petalIdle
            }()
            context.fill(path, with: .color(fill))
            context.stroke(
                path,
                with: .color(
                    disabled
                        ? theme.stroke.opacity(0.35)
                        : (selected ? theme.strokeSelected : theme.stroke)
                ),
                lineWidth: selected && !disabled ? theme.strokeWidthSelected : theme.strokeWidth
            )
        }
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

struct PlacementGeometryGlyph: View {
    var cells: [PlacementMenuCell]
    var fill: Color
    var desk: Color

    init(cells: [PlacementMenuCell], fill: Color, desk: Color) {
        self.cells = cells
        self.fill = fill
        self.desk = desk
    }

    init(action: PlacementAction, fill: Color, desk: Color) {
        self.cells = PlacementMenuIcon.relativeCells(for: action)
        self.fill = fill
        self.desk = desk
    }

    var body: some View {
        GeometryReader { geo in
            let pad = min(geo.size.width, geo.size.height) * 0.08
            let deskRect = CGRect(
                x: pad,
                y: pad,
                width: geo.size.width - pad * 2,
                height: geo.size.height - pad * 2
            )
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .strokeBorder(desk, lineWidth: 1)
                    .background(
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(desk.opacity(0.15))
                    )
                    .frame(width: deskRect.width, height: deskRect.height)
                    .offset(x: deskRect.minX, y: deskRect.minY)

                ForEach(Array(cells.enumerated()), id: \.offset) { _, cell in
                    // Cells are CG top-left — same as SwiftUI (y grows down).
                    let rect = CGRect(
                        x: deskRect.minX + deskRect.width * cell.x,
                        y: deskRect.minY + deskRect.height * cell.y,
                        width: max(2, deskRect.width * cell.width - 1),
                        height: max(2, deskRect.height * cell.height - 1)
                    )
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(fill)
                        .frame(width: rect.width, height: rect.height)
                        .offset(x: rect.minX, y: rect.minY)
                }
            }
        }
    }
}
