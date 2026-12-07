import Foundation

// MARK: - Selection / payload

/// Aim of a wheel gesture (paving sector or placement compass).
public enum ChordSelection: Equatable, Sendable {
    case paving(LayoutWheelSector)
    case placement(PlacementCompassTarget)
}

/// What to apply once we reach Idle via a “wanted” release.
public enum ChordApplyPayload: Equatable, Sendable {
    case wheel(kind: WheelChordKind, selection: ChordSelection, windowID: UInt32?, pid: Int32?)
    case oneShot(action: RectangleSnapAction, sizeIndex: Int, windowID: UInt32?, pid: Int32?)
}

// MARK: - Key classification (first consumer wins — pure)

public enum ChordWheelCommand: Equatable, Sendable {
    case escape
    case cycle // R / scroll
    case tabForward
    case tabBack
    case confirm
    case peek
    case sketchCut
    case selectPaving(LayoutWheelSector)
    case selectPlacement(PlacementWheelSlot)
}

public enum ChordKeyClass: Equatable, Sendable {
    case panelT
    case mainPin
    case stopTiling
    case oneShotSnap(RectangleSnapAction)
    case expertSector(LayoutWheelSector)
    case wheelOwned(ChordWheelCommand)
    /// Exact chord owned by Carbon — tap must not consume (ADR 029 measure).
    case carbonExact
    case foreign
    case quasimodeIgnore
    case other
}

/// Classifies a key under the ADR 028 “first consumer wins” order.
public enum ChordKeyClassifier {
    public static func classify(
        keycode: Int,
        shift: Bool,
        phase: ChordPhase,
        lockedKind: WheelChordKind?,
        snapEnabled: (RectangleSnapAction) -> Bool,
        carbonExacts: BindingSnapshot = BindingSnapshot(),
        control: Bool = true,
        option: Bool = true,
        command: Bool = false
    ) -> ChordKeyClass {
        let inQuasimode = phase == .holding || phase == .expert

        // HUD visible (Holding/Expert): wheel owns arrows / WASD — consume so Carbon
        // snaps on the same chords stay silent (measured: consume kills hotkey).
        // Armed / Idle: Carbon exacts still win so ⌃⌥← remains a snap before the HUD.
        if inQuasimode {
            if let owned = wheelOwned(keycode: keycode, shift: shift, kind: lockedKind) {
                return .wheelOwned(owned)
            }
        }

        if carbonExacts.containsCarbonExact(
            keyCode: keycode,
            control: control,
            option: option,
            shift: shift,
            command: command
        ) {
            return .carbonExact
        }

        if inQuasimode {
            // Quasimode: every non-modifier key is consumed; unknown = ignore.
            if keycode == 31 { return .stopTiling } // O
            if keycode == 17 { return .panelT } // T — still open panel / suppress
            return .quasimodeIgnore
        }

        if keycode == 17 { return .panelT } // T
        if keycode == 46 { return .mainPin } // M
        if keycode == 31 { return .stopTiling } // O

        if let snap = RectangleSnap.action(keycode: keycode, shift: shift), snapEnabled(snap) {
            return .oneShotSnap(snap)
        }
        if let sector = expertSector(keycode: keycode) {
            return .expertSector(sector)
        }
        // Contaminating foreign under chord (arrows when snaps off, etc.)
        if RectangleSnap.action(keycode: keycode, shift: shift) != nil {
            return .foreign
        }
        return .other
    }

    private static func wheelOwned(
        keycode: Int,
        shift: Bool,
        kind: WheelChordKind?
    ) -> ChordWheelCommand? {
        switch keycode {
        case 53: return .escape // Esc
        case 15: return .cycle // R
        case 48:
            // Both-profile placement already holds Shift — don't treat Tab as tabBack.
            if kind == .placement { return .tabForward }
            return shift ? .tabBack : .tabForward
        case 36, 76: return .confirm // Return / keypad enter
        case 35, 50: return .peek // P / `
        case 7: return .sketchCut // X
        default: break
        }
        if kind == .placement {
            if let slot = placementSlot(keycode: keycode) { return .selectPlacement(slot) }
        } else {
            // Paving (or unknown → paving commands)
            if let sector = arrowSector(keycode: keycode) ?? expertSector(keycode: keycode) {
                return .selectPaving(sector)
            }
        }
        return nil
    }

    public static func expertSector(keycode: Int) -> LayoutWheelSector? {
        switch keycode {
        case 13: return .top // W
        case 0: return .left // A
        case 1: return .bottom // S
        case 2: return .right // D
        case 49: return .center // Space
        default: return nil
        }
    }

    public static func arrowSector(keycode: Int) -> LayoutWheelSector? {
        switch keycode {
        case 123: return .left
        case 124: return .right
        case 126: return .top
        case 125: return .bottom
        default: return nil
        }
    }

    public static func placementSlot(keycode: Int) -> PlacementWheelSlot? {
        switch keycode {
        // Arrows
        case 123: return .left
        case 124: return .right
        case 126: return .top
        case 125: return .bottom
        // Physical WASD (ZQSD labels via WheelKeyChrome)
        case 0: return .left // A
        case 2: return .right // D
        case 13: return .top // W
        case 1: return .bottom // S
        case 49: return .center // Space
        // Rectangle-style corners (physical U/I/J/K)
        case 32: return .topLeft // U
        case 34: return .topRight // I
        case 38: return .bottomLeft // J
        case 40: return .bottomRight // K
        default: return nil
        }
    }
}

// MARK: - Phase / events / actions

public enum ChordPhase: Equatable, Sendable {
    case idle
    case armed
    case expert
    case holding
    case suppressed
    case pendingApply
}

public enum ChordEvent: Equatable, Sendable {
    case chordDown(shift: Bool, leftOption: Bool?, rightOption: Bool?)
    case chordUp
    case shiftChanged(down: Bool)
    case delayElapsed
    case pointerMoved(dx: Double, dy: Double, threshold: Double)
    case keyDown(ChordKeyClass, keycode: Int)
    case keyUp(keycode: Int)
    case mouseDown
    case clickConfirm
    case clickCancel
    case previewReady(epoch: UInt64)
    case applyFinished
    case tapDisabled
    case sleep
    case wake
    case suspendToggled(Bool)
    case profileChanged
    case guardChordReleased
    case guardKeysReleased(stillDown: Set<Int>)
}

public enum ChordAction: Equatable, Sendable {
    case scheduleDelay
    case cancelDelay
    case showHUD(WheelChordKind)
    case updateHUD(ChordSelection)
    case hideHUD
    case showZonePreview(RectangleSnapAction, sizeIndex: Int)
    case requestPreview(WheelChordKind, ChordSelection, epoch: UInt64)
    case hidePreview
    case apply(ChordApplyPayload)
    case openPanel
    case pinMain
    case stopTiling
    case refine
    case cycleMain(forward: Bool)
    case peekChanged(Bool)
    case sketchCut
    case reenableTap
    case disableTap
    case enableTap
}

public struct ChordContext: Equatable, Sendable {
    public var pavingEnabled: Bool
    public var placementEnabled: Bool
    public var sideDistinctionEnabled: Bool
    public var accessibilityTrusted: Bool
    public var suspended: Bool
    public var enabledSnaps: Set<RectangleSnapAction>
    public var frontmostWindowID: UInt32?
    public var frontmostPID: Int32?
    public var lastOneShot: RectangleSnapAction?
    public var lastOneShotSizeIndex: Int
    public var lastOneShotAt: TimeInterval?
    public var oneShotContinueWindow: TimeInterval

    public init(
        pavingEnabled: Bool = true,
        placementEnabled: Bool = true,
        sideDistinctionEnabled: Bool = false,
        accessibilityTrusted: Bool = true,
        suspended: Bool = false,
        enabledSnaps: Set<RectangleSnapAction> = [],
        frontmostWindowID: UInt32? = nil,
        frontmostPID: Int32? = nil,
        lastOneShot: RectangleSnapAction? = nil,
        lastOneShotSizeIndex: Int = 0,
        lastOneShotAt: TimeInterval? = nil,
        oneShotContinueWindow: TimeInterval = 1.5
    ) {
        self.pavingEnabled = pavingEnabled
        self.placementEnabled = placementEnabled
        self.sideDistinctionEnabled = sideDistinctionEnabled
        self.accessibilityTrusted = accessibilityTrusted
        self.suspended = suspended
        self.enabledSnaps = enabledSnaps
        self.frontmostWindowID = frontmostWindowID
        self.frontmostPID = frontmostPID
        self.lastOneShot = lastOneShot
        self.lastOneShotSizeIndex = lastOneShotSizeIndex
        self.lastOneShotAt = lastOneShotAt
        self.oneShotContinueWindow = oneShotContinueWindow
    }

    public var anyWheel: Bool { pavingEnabled || placementEnabled }

    public func snapEnabled(_ action: RectangleSnapAction) -> Bool {
        enabledSnaps.contains(action)
    }

    public func kindCandidate(shift: Bool, leftOption: Bool?, rightOption: Bool?) -> WheelChordKind? {
        WheelChordClassifier.kind(
            input: WheelChordInput(
                control: true,
                option: true,
                shift: shift,
                command: false,
                leftOption: leftOption,
                rightOption: rightOption
            ),
            context: WheelChordContext(
                pavingEnabled: pavingEnabled,
                placementEnabled: placementEnabled,
                sideDistinctionEnabled: sideDistinctionEnabled
            )
        )
    }
}

public struct ChordFeedResult: Equatable, Sendable {
    public var actions: [ChordAction]
    public var consume: Bool

    public static let none = ChordFeedResult(actions: [], consume: false)
}

// MARK: - FSM

/// Pure chord input state machine (ADR 028). Tap thread owns mutations via `feed`.
public struct ChordFSM: Equatable, Sendable {
    public private(set) var phase: ChordPhase = .idle
    public private(set) var kindCandidate: WheelChordKind?
    public private(set) var lockedKind: WheelChordKind?
    public private(set) var selection: ChordSelection?
    public private(set) var pendingPayload: ChordApplyPayload?
    public private(set) var epoch: UInt64 = 0
    public private(set) var swallowedKeycodes: Set<Int> = []
    public private(set) var armedShift: Bool = false
    public private(set) var armedLeftOption: Bool?
    public private(set) var armedRightOption: Bool?
    public private(set) var windowID: UInt32?
    public private(set) var windowPID: Int32?
    /// Size index while cycling one-shot snaps in the current chord hold.
    public private(set) var oneShotSizeIndex: Int = 0
    /// After a keyboard petal choice, ignore pointer until `distance` reaches this (pt).
    public private(set) var pointerResumeDistance: Double = 0

    public init() {}

    public var isIdle: Bool { phase == .idle }

    @discardableResult
    public mutating func feed(
        _ event: ChordEvent,
        context: inout ChordContext,
        now: TimeInterval = 0
    ) -> ChordFeedResult {
        switch event {
        case let .chordDown(shift, leftOpt, rightOpt):
            return onChordDown(shift: shift, leftOption: leftOpt, rightOption: rightOpt, context: context)
        case .chordUp, .guardChordReleased:
            return onChordUpWanted(context: &context, now: now)
        case let .shiftChanged(down):
            return onShiftChanged(down: down, context: context)
        case .delayElapsed:
            return onDelayElapsed(context: context)
        case let .pointerMoved(dx, dy, threshold):
            return onPointerMoved(dx: dx, dy: dy, threshold: threshold, context: context)
        case let .keyDown(klass, keycode):
            return onKeyDown(klass, keycode: keycode, context: &context, now: now)
        case let .keyUp(keycode):
            return onKeyUp(keycode)
        case .mouseDown:
            return onMouseDownArmed()
        case .clickConfirm:
            return onClickConfirm()
        case .clickCancel:
            return onClickCancel()
        case let .previewReady(readyEpoch):
            _ = readyEpoch // consumers filter by epoch; FSM ignores
            return .none
        case .applyFinished:
            return .none
        case .tapDisabled:
            return abortSystem(reenable: true)
        case .sleep:
            return abortSystem(reenable: false, disable: true)
        case .wake:
            guard phase == .idle, !context.suspended else { return .none }
            return ChordFeedResult(actions: [.enableTap], consume: false)
        case let .suspendToggled(on):
            context.suspended = on
            if on {
                return abortSystem(reenable: false, disable: true)
            }
            guard phase == .idle, context.accessibilityTrusted else { return .none }
            return ChordFeedResult(actions: [.enableTap], consume: false)
        case .profileChanged:
            return onProfileChanged(context: context)
        case let .guardKeysReleased(stillDown):
            swallowedKeycodes = swallowedKeycodes.intersection(stillDown)
            return .none
        }
    }

    // MARK: Transitions

    private mutating func onChordDown(
        shift: Bool,
        leftOption: Bool?,
        rightOption: Bool?,
        context: ChordContext
    ) -> ChordFeedResult {
        guard phase == .idle else { return .none }
        guard !context.suspended else { return .none }
        armedShift = shift
        armedLeftOption = leftOption
        armedRightOption = rightOption
        windowID = context.frontmostWindowID
        windowPID = context.frontmostPID
        oneShotSizeIndex = 0

        // Wheels need trust + at least one wheel enabled. Otherwise track chord as
        // suppressed so one-shots / T / M / O still have a ChordUp path.
        guard context.accessibilityTrusted, context.anyWheel else {
            phase = .suppressed
            return .none
        }

        let candidate = context.kindCandidate(
            shift: shift,
            leftOption: leftOption,
            rightOption: rightOption
        )
        kindCandidate = candidate
        lockedKind = nil
        selection = nil
        pendingPayload = nil
        epoch &+= 1
        phase = .armed
        return ChordFeedResult(actions: [.scheduleDelay], consume: false)
    }

    private mutating func onShiftChanged(down: Bool, context: ChordContext) -> ChordFeedResult {
        armedShift = down
        guard phase == .armed else { return .none }
        kindCandidate = context.kindCandidate(
            shift: down,
            leftOption: armedLeftOption,
            rightOption: armedRightOption
        )
        return .none
    }

    private mutating func onChordUpWanted(
        context: inout ChordContext,
        now: TimeInterval
    ) -> ChordFeedResult {
        var actions: [ChordAction] = []
        switch phase {
        case .idle:
            return .none
        case .armed:
            actions.append(.cancelDelay)
            resetToIdleKeepingSwallowed()
            return ChordFeedResult(actions: actions, consume: false)
        case .expert:
            if let payload = makeWheelPayload() {
                actions.append(.apply(payload))
                rememberIfOneShot(payload, context: &context, now: now)
            }
            resetToIdleKeepingSwallowed()
            return ChordFeedResult(actions: actions, consume: false)
        case .holding:
            actions.append(.hideHUD)
            actions.append(.hidePreview)
            if let payload = makeWheelPayload() {
                actions.append(.apply(payload))
                rememberIfOneShot(payload, context: &context, now: now)
            }
            resetToIdleKeepingSwallowed()
            return ChordFeedResult(actions: actions, consume: false)
        case .suppressed:
            resetToIdleKeepingSwallowed()
            return .none
        case .pendingApply:
            if let payload = pendingPayload {
                switch payload {
                case .wheel:
                    actions.append(.apply(payload))
                case let .oneShot(action, sizeIndex, _, _):
                    actions.append(.apply(payload))
                    context.lastOneShot = action
                    context.lastOneShotSizeIndex = sizeIndex
                    context.lastOneShotAt = now
                }
            }
            pendingPayload = nil
            resetToIdleKeepingSwallowed()
            return ChordFeedResult(actions: actions, consume: false)
        }
    }

    private mutating func onDelayElapsed(context: ChordContext) -> ChordFeedResult {
        guard phase == .armed else { return .none }
        let kind = kindCandidate ?? context.kindCandidate(
            shift: armedShift,
            leftOption: armedLeftOption,
            rightOption: armedRightOption
        )
        guard let kind else {
            phase = .suppressed
            return ChordFeedResult(actions: [.cancelDelay], consume: false)
        }
        lockedKind = kind
        let sel = defaultSelection(for: kind)
        selection = sel
        epoch &+= 1
        phase = .holding
        return ChordFeedResult(
            actions: [
                .showHUD(kind),
                .requestPreview(kind, sel, epoch: epoch),
            ],
            consume: false
        )
    }

    private mutating func onPointerMoved(
        dx: Double,
        dy: Double,
        threshold: Double,
        context: ChordContext
    ) -> ChordFeedResult {
        let distance = (dx * dx + dy * dy).squareRoot()
        switch phase {
        case .armed:
            guard distance >= threshold else { return .none }
            let kind = kindCandidate ?? context.kindCandidate(
                shift: armedShift,
                leftOption: armedLeftOption,
                rightOption: armedRightOption
            )
            guard let kind else {
                phase = .suppressed
                return ChordFeedResult(actions: [.cancelDelay], consume: false)
            }
            lockedKind = kind
            let sel = selectionFromPointer(kind: kind, dx: dx, dy: dy)
            selection = sel
            epoch &+= 1
            phase = .expert
            return ChordFeedResult(actions: [.cancelDelay], consume: false)
        case .expert:
            guard let kind = lockedKind else { return .none }
            let sel = selectionFromPointer(kind: kind, dx: dx, dy: dy)
            guard sel != selection else { return .none }
            selection = sel
            return .none
        case .holding:
            guard let kind = lockedKind else { return .none }
            // Keyboard petal wins until the pointer actually moves (AltTab-style).
            if pointerResumeDistance > 0 {
                if distance < pointerResumeDistance { return .none }
                pointerResumeDistance = 0
            }
            let sel = selectionFromPointer(kind: kind, dx: dx, dy: dy)
            // Same petal → no HUD/preview thrash (pointer poll otherwise fires 20×/s).
            guard sel != selection else { return .none }
            selection = sel
            return ChordFeedResult(
                actions: [
                    .updateHUD(sel),
                    .requestPreview(kind, sel, epoch: epoch),
                ],
                consume: false
            )
        default:
            return .none
        }
    }

    private mutating func onMouseDownArmed() -> ChordFeedResult {
        guard phase == .armed else { return .none }
        phase = .suppressed
        return ChordFeedResult(actions: [.cancelDelay], consume: false)
    }

    private mutating func onClickConfirm() -> ChordFeedResult {
        guard phase == .holding, let kind = lockedKind else { return .none }
        switch kind {
        case .placement:
            pendingPayload = makeWheelPayload()
            phase = .pendingApply
            return ChordFeedResult(actions: [.hideHUD, .hidePreview], consume: true)
        case .paving:
            phase = .suppressed
            selection = nil
            return ChordFeedResult(actions: [.hideHUD, .hidePreview], consume: true)
        }
    }

    private mutating func onClickCancel() -> ChordFeedResult {
        guard phase == .holding || phase == .expert else { return .none }
        phase = .suppressed
        selection = nil
        pendingPayload = nil
        return ChordFeedResult(actions: [.hideHUD, .hidePreview], consume: true)
    }

    private mutating func onKeyDown(
        _ klass: ChordKeyClass,
        keycode: Int,
        context: inout ChordContext,
        now: TimeInterval
    ) -> ChordFeedResult {
        // PendingApply keyboard
        if phase == .pendingApply {
            switch klass {
            case .wheelOwned(.escape):
                pendingPayload = nil
                phase = .suppressed
                swallow(keycode)
                return ChordFeedResult(actions: [], consume: true)
            case let .oneShotSnap(action):
                return advanceOneShot(action, keycode: keycode, context: &context, now: now)
            case .stopTiling:
                pendingPayload = nil
                phase = .suppressed
                swallow(keycode)
                return ChordFeedResult(actions: [.stopTiling], consume: true)
            default:
                // Quasimode while chord still down
                swallow(keycode)
                return ChordFeedResult(actions: [], consume: true)
            }
        }

        // Carbon exact: close the wheel without consuming so RegisterEventHotKey fires.
        if case .carbonExact = klass {
            return onCarbonExact()
        }

        if phase == .holding || phase == .expert {
            return onQuasimodeKey(klass, keycode: keycode)
        }

        switch klass {
        case .carbonExact:
            return onCarbonExact()

        case .panelT:
            var actions: [ChordAction] = [.openPanel]
            if phase == .armed {
                actions.insert(.cancelDelay, at: 0)
                phase = .suppressed
            } else if phase == .idle {
                // Chord may be held without Armed (no trust) — still open panel
            } else if phase == .suppressed {
                // already suppressed
            }
            swallow(keycode)
            return ChordFeedResult(actions: actions, consume: true)

        case .mainPin:
            swallow(keycode)
            return ChordFeedResult(actions: [.pinMain], consume: true)

        case .stopTiling:
            var actions: [ChordAction] = [.stopTiling]
            if phase == .armed {
                actions.insert(.cancelDelay, at: 0)
            }
            if phase != .idle {
                phase = .suppressed
            }
            swallow(keycode)
            return ChordFeedResult(actions: actions, consume: true)

        case let .oneShotSnap(action):
            return beginOrAdvanceOneShot(action, keycode: keycode, context: &context, now: now)

        case let .expertSector(sector):
            guard phase == .armed else { return .none }
            let kind = kindCandidate ?? .paving
            lockedKind = kind
            selection = selectionForExpert(kind: kind, sector: sector)
            epoch &+= 1
            phase = .expert
            swallow(keycode)
            return ChordFeedResult(actions: [.cancelDelay], consume: true)

        case .foreign:
            guard phase == .armed else { return .none }
            phase = .suppressed
            return ChordFeedResult(actions: [.cancelDelay], consume: false)

        case .wheelOwned, .quasimodeIgnore, .other:
            return .none
        }
    }

    /// Measured rule (ADR 029): Suppressed, consume=false, never swallow.
    private mutating func onCarbonExact() -> ChordFeedResult {
        var actions: [ChordAction] = []
        switch phase {
        case .idle:
            return .none
        case .armed:
            actions.append(.cancelDelay)
            phase = .suppressed
        case .holding, .expert, .pendingApply:
            actions.append(.hideHUD)
            actions.append(.hidePreview)
            selection = nil
            pendingPayload = nil
            phase = .suppressed
        case .suppressed:
            break
        }
        return ChordFeedResult(actions: actions, consume: false)
    }

    private mutating func onQuasimodeKey(_ klass: ChordKeyClass, keycode: Int) -> ChordFeedResult {
        switch klass {
        case .carbonExact:
            return onCarbonExact()

        case .wheelOwned(.escape), .stopTiling:
            var actions: [ChordAction] = [.hideHUD, .hidePreview]
            if case .stopTiling = klass {
                actions.append(.stopTiling)
            }
            phase = .suppressed
            selection = nil
            pendingPayload = nil
            swallow(keycode)
            return ChordFeedResult(actions: actions, consume: true)

        case .wheelOwned(.confirm):
            guard phase == .holding, lockedKind == .paving else {
                swallow(keycode)
                return ChordFeedResult(actions: [], consume: true)
            }
            pendingPayload = makeWheelPayload()
            phase = .pendingApply
            swallow(keycode)
            return ChordFeedResult(actions: [.hideHUD, .hidePreview], consume: true)

        case let .wheelOwned(.selectPaving(sector)):
            selection = .paving(sector)
            if phase == .holding { pointerResumeDistance = 12 }
            swallow(keycode)
            var actions: [ChordAction] = []
            if phase == .holding, let kind = lockedKind {
                actions = [.updateHUD(.paving(sector)), .requestPreview(kind, .paving(sector), epoch: epoch)]
            }
            return ChordFeedResult(actions: actions, consume: true)

        case let .wheelOwned(.selectPlacement(slot)):
            let currentTarget: PlacementCompassTarget?
            if case let .placement(t) = selection { currentTarget = t } else { currentTarget = nil }
            let target = PlacementCompassTarget.resolveKeyboard(current: currentTarget, requested: slot)
            selection = .placement(target)
            if phase == .holding { pointerResumeDistance = 12 }
            swallow(keycode)
            var actions: [ChordAction] = []
            if phase == .holding, let kind = lockedKind {
                actions = [
                    .updateHUD(.placement(target)),
                    .requestPreview(kind, .placement(target), epoch: epoch),
                ]
            }
            return ChordFeedResult(actions: actions, consume: true)

        case .wheelOwned(.cycle):
            swallow(keycode)
            if lockedKind == .placement {
                cycleSelectionSize()
                var actions: [ChordAction] = []
                if phase == .holding, let kind = lockedKind, let sel = selection {
                    actions = [.updateHUD(sel), .requestPreview(kind, sel, epoch: epoch)]
                }
                return ChordFeedResult(actions: actions, consume: true)
            }
            // Paving: R = refine ratio / layout
            return ChordFeedResult(actions: [.refine], consume: true)

        case .wheelOwned(.tabForward):
            swallow(keycode)
            return ChordFeedResult(actions: [.cycleMain(forward: true)], consume: true)

        case .wheelOwned(.tabBack):
            swallow(keycode)
            return ChordFeedResult(actions: [.cycleMain(forward: false)], consume: true)

        case .wheelOwned(.peek):
            swallow(keycode)
            return ChordFeedResult(actions: [.peekChanged(true)], consume: true)

        case .wheelOwned(.sketchCut):
            swallow(keycode)
            return ChordFeedResult(actions: [.sketchCut], consume: true)

        case .panelT:
            phase = .suppressed
            selection = nil
            swallow(keycode)
            return ChordFeedResult(actions: [.hideHUD, .hidePreview, .openPanel], consume: true)

        case .quasimodeIgnore, .mainPin, .oneShotSnap, .expertSector, .foreign, .other:
            swallow(keycode)
            return ChordFeedResult(actions: [], consume: true)
        }
    }

    private mutating func beginOrAdvanceOneShot(
        _ action: RectangleSnapAction,
        keycode: Int,
        context: inout ChordContext,
        now: TimeInterval
    ) -> ChordFeedResult {
        if phase == .armed {
            // Contaminate wheel arming into pending snap apply
            var actions: [ChordAction] = [.cancelDelay]
            let size = initialOneShotSize(action, context: context, now: now)
            oneShotSizeIndex = size
            pendingPayload = .oneShot(
                action: action,
                sizeIndex: size,
                windowID: windowID ?? context.frontmostWindowID,
                pid: windowPID ?? context.frontmostPID
            )
            phase = .pendingApply
            actions.append(.showZonePreview(action, sizeIndex: size))
            swallow(keycode)
            return ChordFeedResult(actions: actions, consume: true)
        }
        if phase == .idle || phase == .suppressed {
            // Chord held without wheel arm (or already suppressed): still allow one-shot pending
            let size = initialOneShotSize(action, context: context, now: now)
            oneShotSizeIndex = size
            pendingPayload = .oneShot(
                action: action,
                sizeIndex: size,
                windowID: windowID ?? context.frontmostWindowID,
                pid: windowPID ?? context.frontmostPID
            )
            phase = .pendingApply
            swallow(keycode)
            return ChordFeedResult(
                actions: [.showZonePreview(action, sizeIndex: size)],
                consume: true
            )
        }
        return advanceOneShot(action, keycode: keycode, context: &context, now: now)
    }

    private mutating func advanceOneShot(
        _ action: RectangleSnapAction,
        keycode: Int,
        context: inout ChordContext,
        now: TimeInterval
    ) -> ChordFeedResult {
        guard phase == .pendingApply else { return .none }
        if case let .oneShot(current, sizeIndex, wid, pid) = pendingPayload, current == action {
            let next = Self.nextSizeIndex(sizeIndex, for: action)
            oneShotSizeIndex = next
            pendingPayload = .oneShot(action: action, sizeIndex: next, windowID: wid, pid: pid)
            swallow(keycode)
            return ChordFeedResult(
                actions: [.showZonePreview(action, sizeIndex: next)],
                consume: true
            )
        }
        // Different snap action replaces pending
        let size = initialOneShotSize(action, context: context, now: now)
        oneShotSizeIndex = size
        pendingPayload = .oneShot(
            action: action,
            sizeIndex: size,
            windowID: windowID ?? context.frontmostWindowID,
            pid: windowPID ?? context.frontmostPID
        )
        swallow(keycode)
        return ChordFeedResult(
            actions: [.showZonePreview(action, sizeIndex: size)],
            consume: true
        )
    }

    private mutating func onKeyUp(_ keycode: Int) -> ChordFeedResult {
        guard swallowedKeycodes.contains(keycode) else {
            return .none
        }
        swallowedKeycodes.remove(keycode)
        return ChordFeedResult(actions: [], consume: true)
    }

    private mutating func onProfileChanged(context: ChordContext) -> ChordFeedResult {
        switch phase {
        case .armed:
            let cand = context.kindCandidate(
                shift: armedShift,
                leftOption: armedLeftOption,
                rightOption: armedRightOption
            )
            kindCandidate = cand
            if cand == nil {
                phase = .suppressed
                return ChordFeedResult(actions: [.cancelDelay], consume: false)
            }
            return .none
        case .holding, .expert:
            if let kind = lockedKind {
                let stillOk =
                    (kind == .paving && context.pavingEnabled)
                    || (kind == .placement && context.placementEnabled)
                if !stillOk {
                    phase = .suppressed
                    return ChordFeedResult(actions: [.hideHUD, .hidePreview], consume: false)
                }
            }
            return .none
        default:
            return .none
        }
    }

    private mutating func abortSystem(reenable: Bool, disable: Bool = false) -> ChordFeedResult {
        var actions: [ChordAction] = []
        if phase == .armed {
            actions.append(.cancelDelay)
        }
        if phase == .holding || phase == .expert || phase == .pendingApply {
            actions.append(.hideHUD)
            actions.append(.hidePreview)
        }
        // No Apply — abort
        pendingPayload = nil
        resetToIdleKeepingSwallowed()
        if disable {
            actions.append(.disableTap)
        }
        if reenable {
            actions.append(.reenableTap)
        }
        return ChordFeedResult(actions: actions, consume: false)
    }

    // MARK: Helpers

    private mutating func swallow(_ keycode: Int) {
        swallowedKeycodes.insert(keycode)
    }

    private mutating func resetToIdleKeepingSwallowed() {
        phase = .idle
        kindCandidate = nil
        lockedKind = nil
        selection = nil
        pendingPayload = nil
        armedShift = false
        // keep swallowedKeycodes, epoch, window hints optional clear:
        windowID = nil
        windowPID = nil
        oneShotSizeIndex = 0
        pointerResumeDistance = 0
    }

    private func makeWheelPayload() -> ChordApplyPayload? {
        guard let kind = lockedKind, let selection else { return nil }
        return .wheel(kind: kind, selection: selection, windowID: windowID, pid: windowPID)
    }

    private func defaultSelection(for kind: WheelChordKind) -> ChordSelection {
        switch kind {
        case .paving:
            return .paving(.center)
        case .placement:
            return .placement(PlacementCompassTarget(slot: .center, sizeIndex: 0))
        }
    }

    private func selectionForExpert(kind: WheelChordKind, sector: LayoutWheelSector) -> ChordSelection {
        switch kind {
        case .paving:
            return .paving(sector)
        case .placement:
            let slot = PlacementWheelSlot(rawValue: sector.rawValue) ?? .center
            return .placement(PlacementCompassTarget(slot: slot, sizeIndex: 0))
        }
    }

    private func selectionFromPointer(kind: WheelChordKind, dx: Double, dy: Double) -> ChordSelection {
        switch kind {
        case .paving:
            return .paving(ModifierHoldArming.sector(dx: dx, dy: dy))
        case .placement:
            let slot = PlacementWheelSession.slot(dx: dx, dy: dy)
            if case let .placement(current) = selection, current.slot == slot {
                return .placement(current)
            }
            return .placement(PlacementCompassTarget(slot: slot, sizeIndex: 0))
        }
    }

    private mutating func cycleSelectionSize() {
        guard case var .placement(target) = selection else { return }
        let maxIndex = PlacementCompassTarget.maxSizeIndex(for: target.slot)
        guard maxIndex > 0 else { return }
        target.sizeIndex = (target.sizeIndex + 1) % (maxIndex + 1)
        selection = .placement(target)
    }

    private func initialOneShotSize(
        _ action: RectangleSnapAction,
        context: ChordContext,
        now: TimeInterval
    ) -> Int {
        guard Self.cyclesSize(action) else { return 0 }
        if let last = context.lastOneShot,
           last == action,
           let at = context.lastOneShotAt,
           now - at <= context.oneShotContinueWindow
        {
            return Self.nextSizeIndex(context.lastOneShotSizeIndex, for: action)
        }
        return 0
    }

    private func rememberIfOneShot(
        _ payload: ChordApplyPayload,
        context: inout ChordContext,
        now: TimeInterval
    ) {
        if case let .oneShot(action, sizeIndex, _, _) = payload {
            context.lastOneShot = action
            context.lastOneShotSizeIndex = sizeIndex
            context.lastOneShotAt = now
        }
    }

    public static func cyclesSize(_ action: RectangleSnapAction) -> Bool {
        switch action {
        case .leftHalf, .rightHalf, .topHalf, .bottomHalf:
            return true
        default:
            return false
        }
    }

    public static func nextSizeIndex(_ current: Int, for action: RectangleSnapAction) -> Int {
        guard cyclesSize(action) else { return 0 }
        return (current + 1) % 3
    }

    /// Max size index for one-shot cardinals (½/⅔/⅓).
    public static func sizeRatio(for sizeIndex: Int) -> Double {
        switch sizeIndex % 3 {
        case 1: return 2.0 / 3.0
        case 2: return 1.0 / 3.0
        default: return 0.5
        }
    }
}
