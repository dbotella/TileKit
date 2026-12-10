import AppKit
import Carbon.HIToolbox
import CoreGraphics
import Foundation
import TileKit

/// ⌃⌥ input path (ADR 028): CGEventTap on a **dedicated thread**, pure `ChordFSM`,
/// actions dispatched to the main queue. Callback never does AX / AppKit / Task work.
final class ModifierHoldMonitor: @unchecked Sendable {
    static let shared = ModifierHoldMonitor()

    var onHoldBegan: (() -> Void)?
    var onHoldMoved: ((NSPoint) -> Void)?
    var onHoldEnded: (() -> Void)?
    var onExpertApply: ((LayoutWheelSector) -> Void)?
    var onEscape: (() -> Void)?
    var onCycle: (() -> Void)?
    var onHistory: ((Bool) -> Void)?
    var onRefine: (() -> Void)?
    var onCycleMain: ((Bool) -> Void)?
    var onSelectSector: ((LayoutWheelSector) -> Void)?
    var onConfirm: (() -> Void)?
    var onPanelChord: (() -> Void)?
    var onCancelClick: (() -> Void)?
    var onPeekChanged: ((Bool) -> Void)?
    var onSketchCut: (() -> Void)?
    /// One-shot snap with size index (½/⅔/⅓) — applied only after chord-up.
    var onRectangleSnap: ((RectangleSnapAction, Int) -> Void)?
    var onShowZonePreview: ((RectangleSnapAction, Int) -> Void)?
    var onHideZonePreview: (() -> Void)?
    var onMainPin: (() -> Void)?
    var onStopTiling: (() -> Void)?
    var onCornerDragDwell: (() -> Void)?

    /// Edge drag-snap (Windows / Rectangle style) — main-thread sinks only.
    var onEdgeSnapPreview: ((EdgeSnapZone, LayoutRect) -> Void)?
    var onEdgeSnapHidePreview: (() -> Void)?
    var onEdgeSnapApply: ((UInt32, EdgeSnapZone, LayoutRect) -> Void)?
    var onEdgeSnapAssist: ((UInt32, EdgeSnapZone) -> Void)?

    var onPlacementHoldBegan: (() -> Void)?
    var onPlacementHoldMoved: ((NSPoint) -> Void)?
    var onPlacementHoldEnded: (() -> Void)?
    var onPlacementExpertApply: ((PlacementWheelSlot) -> Void)?
    var onPlacementCycle: (() -> Void)?
    var onPlacementEscape: (() -> Void)?
    var onPlacementSelectSlot: ((PlacementWheelSlot) -> Void)?
    /// Full compass aim (slot + size) from ChordFSM `.updateHUD` / cycle.
    var onPlacementSelectTarget: ((PlacementCompassTarget) -> Void)?
    /// Tab / ⇧Tab while the placement HUD owns the chord — cycle target window.
    var onPlacementCycleApp: ((Bool) -> Void)?

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var tapThread: Thread?
    private var tapRunLoop: CFRunLoop?

    private var fsm = ChordFSM()
    private var context = ChordContext()
    private var chordWasActive = false
    private var shiftWasDown = false
    private var holdOrigin: NSPoint?
    private var lastPointerDx: Double = 0
    private var lastPointerDy: Double = 0
    private let holdDelay: TimeInterval = 0.40
    private let expertThreshold: CGFloat = 40

    private var delayTimer: CFRunLoopTimer?
    private var guardTimer: CFRunLoopTimer?
    /// Pointer poll while armed/holding/expert — never put mouseMoved in the tap mask
    /// (that caused tap timeouts → keystrokes delayed / “typing into the void”).
    private var pointerPollTimer: CFRunLoopTimer?

    // Corner-drag (legacy; default off — edge snap owns the gesture).
    private var mouseButtonDown = false
    private var cornerDwellTimer: CFRunLoopTimer?
    private var cornerDwellArmed = false

    // Edge drag-snap FSM (ADR 028 — tap thread only; no AX in callback).
    private var dragSnap = DragSnapFSM()
    private var edgeSnapIdentifyToken: UInt64 = 0
    private var edgeSnapFrameSampleInFlight = false
    /// Cached desk tiling state for zone filtering (updated from main via setDeskManaged).
    private var deskManagedCached = false
    private let edgeSnapIdentifyQueue = DispatchQueue(
        label: "TileKit.EdgeSnapIdentify",
        qos: .userInitiated
    )

    private var hudKind: WheelChordKind?
    private var reenableGuard = TapReenableGuard()
    private var deferredReenableTimer: CFRunLoopTimer?
    /// Last polled AppKit point — skip notePointer when movement < noise.
    private var lastPolledPoint: NSPoint?
    /// After a keyboard petal choice, ignore pointer until it moves ≥ resume threshold.
    private var keyboardAnchored = false
    private let pointerNoise: CGFloat = 2
    private let pointerResumeAfterKeyboard: CGFloat = 12

    private(set) var lastError: String?
    private(set) var isEnabled = false

    /// Refresh context fields readable without AX (call from main when settings change).
    func updateContext(_ mutate: @escaping (inout ChordContext) -> Void) {
        performOnTapThread {
            mutate(&self.context)
            self.handle(event: .profileChanged)
        }
    }

    /// Rebuild paving/placement/snaps/side from UserDefaults (Settings toggles).
    func reloadContextFromSettings(accessibilityTrusted: Bool? = nil) {
        performOnTapThread {
            let trusted = accessibilityTrusted ?? self.context.accessibilityTrusted
            self.refreshContextFromSettings()
            self.context.accessibilityTrusted = trusted
            self.handle(event: .profileChanged)
        }
    }

    func setAccessibilityTrusted(_ trusted: Bool) {
        performOnTapThread {
            self.context.accessibilityTrusted = trusted
        }
    }

    func setFrontmost(windowID: UInt32?, pid: Int32?) {
        performOnTapThread {
            self.context.frontmostWindowID = windowID
            self.context.frontmostPID = pid
        }
    }

    /// Whether the current Space is dynamically tiled — filters edge-snap zones (ADR 028).
    func setDeskManaged(_ managed: Bool) {
        performOnTapThread {
            self.deskManagedCached = managed
        }
    }

    func postSystemEvent(_ event: ChordEvent) {
        performOnTapThread {
            self.handle(event: event)
        }
    }

    func notePanelChord() {
        performOnTapThread {
            self.handle(event: .keyDown(.panelT, keycode: kVK_ANSI_T))
        }
    }

    func start() {
        stop()
        refreshContextFromSettings()
        if InputInterceptionSettings.isSuspended {
            lastError = L10n.t(.interceptionSuspendedSettings)
            isEnabled = false
            return
        }

        let thread = Thread { [weak self] in
            self?.runTapThread()
        }
        thread.name = "TileKit.ChordTap"
        thread.qualityOfService = .userInteractive
        tapThread = thread
        thread.start()

        // Wait briefly for runloop + tap install.
        for _ in 0 ..< 50 {
            if isEnabled || lastError != nil { break }
            Thread.sleep(forTimeInterval: 0.01)
        }
    }

    func stop() {
        performOnTapThread {
            self.teardownTapLocked()
            if let rl = self.tapRunLoop {
                CFRunLoopStop(rl)
            }
        }
        tapThread?.cancel()
        // Give the thread a moment to exit.
        Thread.sleep(forTimeInterval: 0.02)
        tapThread = nil
        tapRunLoop = nil
        isEnabled = false
    }

    // MARK: - Tap thread

    private func runTapThread() {
        let rl = CFRunLoopGetCurrent()
        tapRunLoop = rl
        installTap()
        // Guard / pointer timers are installed only while a gesture is active.
        CFRunLoopRun()
        teardownTapLocked()
        tapRunLoop = nil
    }

    private func installTap() {
        func bit(_ type: CGEventType) -> CGEventMask { 1 << type.rawValue }
        // No mouseMoved — every pixel through the tap timed it out (0.28 regression).
        let mask: CGEventMask =
            bit(.flagsChanged)
            | bit(.keyDown)
            | bit(.keyUp)
            | bit(.scrollWheel)
            | bit(.leftMouseDown)
            | bit(.leftMouseUp)
            | bit(.leftMouseDragged)
            | bit(.rightMouseDown)
            | bit(.otherMouseDown)

        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            guard let userInfo else { return Unmanaged.passUnretained(event) }
            let monitor = Unmanaged<ModifierHoldMonitor>.fromOpaque(userInfo).takeUnretainedValue()
            if monitor.handleTap(type: type, event: event) {
                return nil
            }
            return Unmanaged.passUnretained(event)
        }

        guard let created = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: callback,
            userInfo: UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        ) else {
            lastError = L10n.t(.accessibilityRequiredWheel)
            isEnabled = false
            return
        }

        tap = created
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, created, 0)
        if let runLoopSource {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        }
        CGEvent.tapEnable(tap: created, enable: true)
        isEnabled = true
        lastError = nil
    }

    private func teardownTapLocked() {
        cancelDelayTimer()
        cancelGuardTimer()
        cancelDeferredReenableTimer()
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        }
        tap = nil
        runLoopSource = nil
        cancelPointerPollTimer()
        fsm = ChordFSM()
        chordWasActive = false
        shiftWasDown = false
        holdOrigin = nil
        lastPolledPoint = nil
        keyboardAnchored = false
        hudKind = nil
        mouseButtonDown = false
        cancelCornerDwellTimer()
        cornerDwellArmed = false
        let hide = dragSnap.feed(.cancel)
        dispatchDragSnapActions(hide)
        dragSnap.reset()
        edgeSnapIdentifyToken &+= 1
        edgeSnapFrameSampleInFlight = false
    }

    private func handleTap(type: CGEventType, event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            handle(event: .tapDisabled)
            return false
        }
        if InputInterceptionSettings.isSuspended || context.suspended {
            return false
        }

        switch type {
        case .flagsChanged:
            return handleFlags(event)
        case .keyDown:
            return handleKeyDown(event)
        case .keyUp:
            return handleKeyUp(event)
        case .leftMouseDown:
            mouseButtonDown = true
            cornerDwellArmed = false
            cancelCornerDwellTimer()
            if fsm.phase == .holding {
                handle(event: .clickConfirm)
                return true
            }
            if fsm.phase == .armed {
                handle(event: .mouseDown)
                return false
            }
            beginEdgeSnapIfNeeded()
            return false
        case .leftMouseUp:
            mouseButtonDown = false
            cancelCornerDwellTimer()
            if cornerDwellArmed {
                cornerDwellArmed = false
                DispatchQueue.main.async {
                    LayoutWheelController.shared.noteCornerDragMouseUp()
                }
            }
            endEdgeSnap()
            return false
        case .leftMouseDragged:
            handleEdgeSnapDragged(event)
            handleCornerDragDwell()
            if cornerDwellArmed {
                let point = NSEvent.mouseLocation
                DispatchQueue.main.async {
                    LayoutWheelController.shared.noteCornerDragMoved(point)
                }
            } else if fsm.phase == .holding || fsm.phase == .armed || fsm.phase == .expert {
                notePointer(NSEvent.mouseLocation)
            }
            return false
        case .rightMouseDown, .otherMouseDown:
            if fsm.phase == .holding {
                handle(event: .clickCancel)
                return true
            }
            return false
        case .scrollWheel:
            if fsm.phase == .holding {
                let shift = event.flags.contains(.maskShift)
                let delta = event.getDoubleValueField(.scrollWheelEventDeltaAxis1)
                if fsm.lockedKind == .paving {
                    DispatchQueue.main.async { [weak self] in
                        guard let self else { return }
                        if shift {
                            self.onHistory?(delta > 0)
                        } else {
                            self.onCycle?()
                        }
                    }
                } else if fsm.lockedKind == .placement {
                    handle(event: .keyDown(.wheelOwned(.cycle), keycode: kVK_ANSI_R))
                }
                return true
            }
            return false
        default:
            return false
        }
    }

    private func handleFlags(_ event: CGEvent) -> Bool {
        let flags = event.flags
        let input = WheelChordInput.from(flags: flags)
        let base = WheelChordClassifier.baseChordActive(input)
        let shiftDown = input.shift

        if shiftDown != shiftWasDown {
            shiftWasDown = shiftDown
            if fsm.phase == .armed || chordWasActive {
                handle(event: .shiftChanged(down: shiftDown))
            }
        }

        if base && !chordWasActive {
            chordWasActive = true
            holdOrigin = NSEvent.mouseLocation
            handle(event: .chordDown(
                shift: shiftDown,
                leftOption: input.leftOption,
                rightOption: input.rightOption
            ))
        } else if !base && chordWasActive {
            chordWasActive = false
            holdOrigin = nil
            handle(event: .chordUp)
        }
        return false
    }

    private func handleKeyDown(_ event: CGEvent) -> Bool {
        let keycode = Int(event.getIntegerValueField(.keyboardEventKeycode))
        let flags = event.flags
        if flags.contains(.maskAlternate) && !flags.contains(.maskControl) && !flags.contains(.maskCommand) {
            return false // Option typing
        }

        let chord = flags.contains(.maskControl)
            && flags.contains(.maskAlternate)
            && !flags.contains(.maskCommand)

        // Without ⌃⌥: never consume. If the FSM is stuck mid-gesture (missed ChordUp),
        // recover via the same path as the guard-fou — then pass this key through.
        if !chord {
            if fsm.phase != .idle {
                handle(event: .guardChordReleased)
            }
            return false
        }

        let shift = flags.contains(.maskShift)
        let carbonExacts = BindingRegistry.shared.snapshot()
        let klass = ChordKeyClassifier.classify(
            keycode: keycode,
            shift: shift,
            phase: fsm.phase,
            lockedKind: fsm.lockedKind,
            snapEnabled: { [context] in context.snapEnabled($0) },
            carbonExacts: carbonExacts,
            control: flags.contains(.maskControl),
            option: flags.contains(.maskAlternate),
            command: flags.contains(.maskCommand)
        )
        let result = handle(event: .keyDown(klass, keycode: keycode))
        return result.consume
    }

    private func handleKeyUp(_ event: CGEvent) -> Bool {
        let keycode = Int(event.getIntegerValueField(.keyboardEventKeycode))
        if keycode == kVK_ANSI_P || keycode == kVK_ANSI_Grave {
            DispatchQueue.main.async { [weak self] in self?.onPeekChanged?(false) }
        }
        return handle(event: .keyUp(keycode: keycode)).consume
    }

    private func notePointer(_ point: NSPoint) {
        if let last = lastPolledPoint {
            let moved = hypot(point.x - last.x, point.y - last.y)
            if moved < pointerNoise { return }
        }
        lastPolledPoint = point

        guard let origin = holdOrigin else {
            holdOrigin = point
            return
        }
        let dx = Double(point.x - origin.x)
        let dy = Double(origin.y - point.y)
        let distance = hypot(dx, dy)
        lastPointerDx = dx
        lastPointerDy = dy

        if keyboardAnchored, distance < Double(pointerResumeAfterKeyboard) {
            return
        }
        if keyboardAnchored, distance >= Double(pointerResumeAfterKeyboard) {
            keyboardAnchored = false
        }

        _ = handle(event: .pointerMoved(dx: dx, dy: dy, threshold: Double(expertThreshold)))
        // Display-only callback: controllers must not recompute selection (ADR 028).
        if fsm.phase == .holding {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if self.hudKind == .placement {
                    self.onPlacementHoldMoved?(point)
                } else {
                    self.onHoldMoved?(point)
                }
            }
        }
    }

    /// Keyboard chose a petal — re-anchor so stationary polls cannot overwrite it.
    private func reanchorPointerAfterKeyboard() {
        let point = NSEvent.mouseLocation
        holdOrigin = point
        lastPolledPoint = point
        lastPointerDx = 0
        lastPointerDy = 0
        keyboardAnchored = true
    }

    // MARK: - FSM

    @discardableResult
    private func handle(event: ChordEvent) -> ChordFeedResult {
        let result = fsm.feed(event, context: &context, now: ProcessInfo.processInfo.systemUptime)
        if case .keyDown = event,
           result.actions.contains(where: {
               if case .updateHUD = $0 { return true }
               return false
           })
        {
            reanchorPointerAfterKeyboard()
        }
        applyActions(result.actions)
        syncTimersAfterFeed()
        return result
    }

    private func applyActions(_ actions: [ChordAction]) {
        let willApply = actions.contains { if case .apply = $0 { return true }; return false }
        var didHide = false

        for action in actions {
            switch action {
            case .scheduleDelay:
                scheduleDelayTimer()
            case .cancelDelay:
                cancelDelayTimer()
            case let .showHUD(kind):
                hudKind = kind
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    if kind == .placement {
                        self.onPlacementHoldBegan?()
                    } else {
                        self.onHoldBegan?()
                    }
                }
            case let .updateHUD(selection):
                DispatchQueue.main.async { [weak self] in
                    self?.dispatchSelection(selection)
                }
            case .hideHUD, .hidePreview:
                guard !didHide else { continue }
                didHide = true
                let kind = hudKind ?? fsm.lockedKind
                if willApply {
                    // Apply in this batch will drive end(apply:).
                    continue
                }
                if fsm.phase == .pendingApply {
                    // Hide chrome only — keep controller sessions. AX runs on Apply (ChordUp).
                    hudKind = nil
                    _ = kind
                    DispatchQueue.main.async { [weak self] in
                        self?.onHideZonePreview?()
                        LayoutWheelHUDController.shared.hide()
                        LayoutWheelShieldController.shared.hide()
                        LayoutPreviewOverlayController.shared.hide()
                        PlacementWheelHUDController.shared.hide()
                        PlacementPreviewOverlayController.shared.hide()
                    }
                } else {
                    hudKind = nil
                    DispatchQueue.main.async { [weak self] in
                        guard let self else { return }
                        self.onHideZonePreview?()
                        if kind == .placement {
                            self.onPlacementEscape?()
                        } else {
                            self.onEscape?()
                            self.onCancelClick?()
                        }
                    }
                }
            case let .showZonePreview(action, sizeIndex):
                DispatchQueue.main.async { [weak self] in
                    self?.onShowZonePreview?(action, sizeIndex)
                }
            case let .requestPreview(_, selection, _):
                DispatchQueue.main.async { [weak self] in
                    self?.dispatchSelection(selection)
                }
            case let .apply(payload):
                hudKind = nil
                DispatchQueue.main.async { [weak self] in
                    self?.dispatchApply(payload)
                }
            case .openPanel:
                DispatchQueue.main.async { [weak self] in self?.onPanelChord?() }
            case .pinMain:
                DispatchQueue.main.async { [weak self] in self?.onMainPin?() }
            case .stopTiling:
                DispatchQueue.main.async { [weak self] in self?.onStopTiling?() }
            case .refine:
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    if self.hudKind == .placement || self.fsm.lockedKind == .placement {
                        self.onPlacementCycle?()
                    } else {
                        self.onRefine?()
                    }
                }
            case let .cycleMain(forward):
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    if self.hudKind == .placement || self.fsm.lockedKind == .placement {
                        self.onPlacementCycleApp?(forward)
                    } else {
                        self.onCycleMain?(forward)
                    }
                }
            case let .peekChanged(active):
                DispatchQueue.main.async { [weak self] in self?.onPeekChanged?(active) }
            case .sketchCut:
                DispatchQueue.main.async { [weak self] in self?.onSketchCut?() }
            case .reenableTap:
                reenableTapIfAllowed()
            case .disableTap:
                if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
            case .enableTap:
                if tap == nil {
                    DispatchQueue.main.async { [weak self] in self?.start() }
                } else {
                    reenableTapIfAllowed()
                }
            }
        }
    }

    private func dispatchSelection(_ selection: ChordSelection) {
        switch selection {
        case let .paving(sector):
            onSelectSector?(sector)
        case let .placement(target):
            if let onPlacementSelectTarget {
                onPlacementSelectTarget(target)
            } else {
                onPlacementSelectSlot?(target.slot)
            }
        }
    }

    private func dispatchApply(_ payload: ChordApplyPayload) {
        onHideZonePreview?()
        switch payload {
        case let .wheel(kind, selection, _, _):
            switch (kind, selection) {
            case let (.paving, .paving(sector)):
                // applyExpert uses an existing HUD session when present (no double apply).
                onExpertApply?(sector)
            case let (.placement, .placement(target)):
                onPlacementExpertApply?(target.slot)
            default:
                if kind == .placement {
                    onPlacementHoldEnded?()
                } else {
                    onHoldEnded?()
                }
            }
        case let .oneShot(action, sizeIndex, _, _):
            onRectangleSnap?(action, sizeIndex)
        }
    }

    /// Loop-style anti-cascade: at most 5 re-enables / 2 s, else pause 2 s (ADR 029).
    /// On pause, schedule a deferred wake — a disabled tap gets no further events.
    private func reenableTapIfAllowed() {
        guard tap != nil else { return }
        let now = ProcessInfo.processInfo.systemUptime
        switch reenableGuard.decide(at: now) {
        case .allow:
            cancelDeferredReenableTimer()
            if let tap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            lastError = nil
        case let .deferUntil(until):
            lastError = "tap re-enable paused (cascade guard) until +\(String(format: "%.2f", max(0, until - now)))s"
            scheduleDeferredReenable(at: until)
        }
    }

    private func scheduleDeferredReenable(at until: TimeInterval) {
        cancelDeferredReenableTimer()
        let delay = max(0.05, until - ProcessInfo.processInfo.systemUptime)
        let fireAt = CFAbsoluteTimeGetCurrent() + delay
        let timer = CFRunLoopTimerCreateWithHandler(
            kCFAllocatorDefault,
            fireAt,
            0,
            0,
            0
        ) { [weak self] _ in
            guard let self else { return }
            self.deferredReenableTimer = nil
            // Tap may have been torn down (suspend / sleep / stop).
            guard self.tap != nil, self.isEnabled else { return }
            guard !InputInterceptionSettings.isSuspended, !self.context.suspended else { return }
            // Direct retry — ChordEvent has no reenableTap; action path would recurse the same way.
            self.reenableTapIfAllowed()
        }
        deferredReenableTimer = timer
        if let timer, let runLoop = tapRunLoop ?? CFRunLoopGetCurrent() {
            CFRunLoopAddTimer(runLoop, timer, .commonModes)
        }
    }

    private func cancelDeferredReenableTimer() {
        if let deferredReenableTimer {
            CFRunLoopTimerInvalidate(deferredReenableTimer)
            self.deferredReenableTimer = nil
        }
    }

    // MARK: - Timers (tap thread)

    private func syncTimersAfterFeed() {
        if fsm.phase == .idle {
            cancelGuardTimer()
            cancelPointerPollTimer()
        } else {
            installGuardTimer()
            switch fsm.phase {
            case .armed, .holding, .expert:
                installPointerPollTimer()
            default:
                cancelPointerPollTimer()
            }
        }
    }

    private func scheduleDelayTimer() {
        cancelDelayTimer()
        let interval = holdDelay
        let timer = CFRunLoopTimerCreateWithHandler(
            kCFAllocatorDefault,
            CFAbsoluteTimeGetCurrent() + interval,
            0,
            0,
            0
        ) { [weak self] _ in
            guard let self else { return }
            self.delayTimer = nil
            self.handle(event: .delayElapsed)
        }
        delayTimer = timer
        if let timer {
            CFRunLoopAddTimer(CFRunLoopGetCurrent(), timer, .commonModes)
        }
    }

    private func cancelDelayTimer() {
        if let delayTimer {
            CFRunLoopTimerInvalidate(delayTimer)
        }
        delayTimer = nil
    }

    private func installGuardTimer() {
        guard guardTimer == nil else { return }
        let timer = CFRunLoopTimerCreateWithHandler(
            kCFAllocatorDefault,
            CFAbsoluteTimeGetCurrent() + 0.1,
            0.1,
            0,
            0
        ) { [weak self] _ in
            self?.guardPoll()
        }
        guardTimer = timer
        if let timer {
            CFRunLoopAddTimer(CFRunLoopGetCurrent(), timer, .commonModes)
        }
    }

    private func cancelGuardTimer() {
        if let guardTimer {
            CFRunLoopTimerInvalidate(guardTimer)
        }
        guardTimer = nil
    }

    private func installPointerPollTimer() {
        guard pointerPollTimer == nil else { return }
        let timer = CFRunLoopTimerCreateWithHandler(
            kCFAllocatorDefault,
            CFAbsoluteTimeGetCurrent() + 0.05,
            0.05,
            0,
            0
        ) { [weak self] _ in
            guard let self else { return }
            switch self.fsm.phase {
            case .armed:
                guard WheelPointerSettings.expertFlickEnabled() else { return }
                self.notePointer(NSEvent.mouseLocation)
            case .holding, .expert:
                guard WheelPointerSettings.aimWithMouseEnabled() else { return }
                self.notePointer(NSEvent.mouseLocation)
            default:
                break
            }
        }
        pointerPollTimer = timer
        if let timer {
            CFRunLoopAddTimer(CFRunLoopGetCurrent(), timer, .commonModes)
        }
    }

    private func cancelPointerPollTimer() {
        if let pointerPollTimer {
            CFRunLoopTimerInvalidate(pointerPollTimer)
        }
        pointerPollTimer = nil
    }

    private func guardPoll() {
        guard fsm.phase != .idle else {
            cancelGuardTimer()
            return
        }
        let flags = CGEventSource.flagsState(.combinedSessionState)
        let active = flags.contains(.maskControl)
            && flags.contains(.maskAlternate)
            && !flags.contains(.maskCommand)
        if !active && (chordWasActive || fsm.phase != .idle) {
            chordWasActive = false
            handle(event: .guardChordReleased)
        }

        // Purge swallowed keys that are physically up.
        var stillDown: Set<Int> = []
        for kc in fsm.swallowedKeycodes {
            if CGEventSource.keyState(.combinedSessionState, key: CGKeyCode(kc)) {
                stillDown.insert(kc)
            }
        }
        if stillDown.count != fsm.swallowedKeycodes.count {
            handle(event: .guardKeysReleased(stillDown: stillDown))
        }
    }

    // MARK: - Edge drag-snap (ADR 028)

    private func beginEdgeSnapIfNeeded() {
        guard EdgeSnapSettings.isEnabled() else { return }
        guard fsm.phase == .idle || fsm.phase == .suppressed else { return }
        guard dragSnap.phase == .idle else { return }
        let actions = dragSnap.feed(.mouseDown)
        dispatchDragSnapActions(actions)
    }

    private func endEdgeSnap() {
        guard dragSnap.phase != .idle else { return }
        let actions = dragSnap.feed(.mouseUp)
        dispatchDragSnapActions(actions)
    }

    private func handleEdgeSnapDragged(_ event: CGEvent) {
        switch dragSnap.phase {
        case .idle, .identifying:
            return
        case .watching:
            requestEdgeSnapFrameSample(command: event.flags.contains(.maskCommand))
        case .dragging:
            feedEdgeSnapDragged(command: event.flags.contains(.maskCommand), currentFrame: nil)
        }
    }

    private func requestEdgeSnapFrameSample(command: Bool) {
        guard case let .watching(windowID, _) = dragSnap.phase else { return }
        guard !edgeSnapFrameSampleInFlight else { return }
        edgeSnapFrameSampleInFlight = true
        let primaryMaxY = NSScreen.screens.map(\.frame.maxY).max() ?? 0
        edgeSnapIdentifyQueue.async { [weak self] in
            let frame = WindowUnderCursor.appKitFrame(windowID: windowID, primaryMaxY: primaryMaxY)
            self?.performOnTapThread {
                guard let self else { return }
                self.edgeSnapFrameSampleInFlight = false
                guard case .watching = self.dragSnap.phase else { return }
                self.feedEdgeSnapDragged(command: command, currentFrame: frame)
            }
        }
    }

    private func feedEdgeSnapDragged(command: Bool, currentFrame: LayoutRect?) {
        let point = NSEvent.mouseLocation
        let screens = NSScreen.screens.map { s in
            let f = s.visibleFrame
            return LayoutRect(x: f.minX, y: f.minY, width: f.width, height: f.height)
        }
        let actions = dragSnap.feed(.dragged(
            x: point.x,
            y: point.y,
            command: command,
            screens: screens,
            now: ProcessInfo.processInfo.systemUptime,
            currentFrame: currentFrame,
            managedDesk: deskManagedCached
        ))
        dispatchDragSnapActions(actions)
    }

    private func dispatchDragSnapActions(_ actions: [DragSnapAction]) {
        for action in actions {
            switch action {
            case .requestIdentify:
                startEdgeSnapIdentify()
            case let .showPreview(zone, screen):
                DispatchQueue.main.async { [weak self] in
                    self?.onEdgeSnapPreview?(zone, screen)
                }
            case .hidePreview:
                DispatchQueue.main.async { [weak self] in
                    self?.onEdgeSnapHidePreview?()
                }
            case let .apply(windowID, zone, screen):
                DispatchQueue.main.async { [weak self] in
                    self?.onEdgeSnapApply?(windowID, zone, screen)
                }
            case let .snapAssist(windowID, zone):
                DispatchQueue.main.async { [weak self] in
                    self?.onEdgeSnapAssist?(windowID, zone)
                }
            }
        }
    }

    private func startEdgeSnapIdentify() {
        edgeSnapIdentifyToken &+= 1
        let token = edgeSnapIdentifyToken
        let point = NSEvent.mouseLocation
        let primaryMaxY = NSScreen.screens.map(\.frame.maxY).max() ?? 0
        let selfPID = ProcessInfo.processInfo.processIdentifier
        edgeSnapIdentifyQueue.async { [weak self] in
            let match = WindowUnderCursor.resolve(
                appKitX: point.x,
                appKitY: point.y,
                primaryMaxY: primaryMaxY,
                excludingPID: selfPID
            )
            self?.performOnTapThread {
                guard let self else { return }
                guard token == self.edgeSnapIdentifyToken else { return }
                guard self.dragSnap.phase == .identifying else { return }
                let actions: [DragSnapAction]
                if let match {
                    actions = self.dragSnap.feed(.identified(
                        windowID: match.id,
                        frame: match.appKitFrame
                    ))
                } else {
                    actions = self.dragSnap.feed(.identifyFailed)
                }
                self.dispatchDragSnapActions(actions)
            }
        }
    }

    // MARK: - Corner drag (legacy; off by default)

    private func handleCornerDragDwell() {
        // Mode conflict: edge snap owns drag-to-edge when enabled.
        guard EdgeSnapSettings.isCornerDwellEnabled(), !EdgeSnapSettings.isEnabled() else {
            cancelCornerDwellTimer()
            return
        }
        guard mouseButtonDown, fsm.phase == .idle || fsm.phase == .suppressed else {
            cancelCornerDwellTimer()
            return
        }
        guard WheelHoldSettings.isEnabled() else { return }
        let point = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) }
            ?? NSScreen.main
        guard let frame = screen?.visibleFrame else { return }
        let rect = LayoutRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height)
        guard ScreenCornerZone.hit(x: point.x, y: point.y, in: rect, inset: 28) != nil else {
            cancelCornerDwellTimer()
            cornerDwellArmed = false
            return
        }
        guard !cornerDwellArmed, cornerDwellTimer == nil else { return }
        // Timer on the tap run-loop — never mutate cornerDwellArmed from main (ADR 028 race).
        let timer = CFRunLoopTimerCreateWithHandler(
            kCFAllocatorDefault,
            CFAbsoluteTimeGetCurrent() + 0.35,
            0,
            0,
            0
        ) { [weak self] _ in
            guard let self else { return }
            self.cornerDwellTimer = nil
            guard self.mouseButtonDown, !self.cornerDwellArmed else { return }
            self.cornerDwellArmed = true
            DispatchQueue.main.async { self.onCornerDragDwell?() }
        }
        cornerDwellTimer = timer
        if let rl = tapRunLoop {
            CFRunLoopAddTimer(rl, timer, .commonModes)
        }
    }

    private func cancelCornerDwellTimer() {
        if let cornerDwellTimer {
            CFRunLoopTimerInvalidate(cornerDwellTimer)
        }
        cornerDwellTimer = nil
    }

    // MARK: - Helpers

    private func refreshContextFromSettings() {
        context.pavingEnabled = WheelHoldSettings.isEnabled()
        context.placementEnabled = PlacementWheelHoldSettings.isEnabled()
        context.sideDistinctionEnabled = WheelSideDistinctionSettings.isEnabled()
        context.suspended = InputInterceptionSettings.isSuspended
        // accessibilityTrusted preserved by callers / setAccessibilityTrusted
        var snaps = Set<RectangleSnapAction>()
        for action in RectangleSnapAction.allCases {
            let placement = PlacementAction.from(snap: action)
            if PlacementBindingStore.isEnabled(placement) {
                snaps.insert(action)
            }
        }
        context.enabledSnaps = snaps
    }

    private func performOnTapThread(_ body: @escaping () -> Void) {
        if Thread.current === tapThread {
            body()
            return
        }
        guard let rl = tapRunLoop else {
            body()
            return
        }
        CFRunLoopPerformBlock(rl, CFRunLoopMode.commonModes.rawValue) {
            body()
        }
        CFRunLoopWakeUp(rl)
    }
}
