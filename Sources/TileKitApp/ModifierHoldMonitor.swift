import AppKit
import Carbon.HIToolbox
import CoreGraphics
import Foundation
import TileKit

/// Shared ⌃⌥(+⇧) hold: kind locked at arm / expert time (profile + Shift + optional Option side).
/// Shift after lock never switches wheels; releasing Shift first never applies.
/// Consumes keys **only** while a wheel is `holding` / `expert`.
/// Positioning snaps are **opt-in** (per-action `PlacementBindingStore`); when off,
/// ⌃⌥← etc. contaminate arming and pass through (0.12.3 / 0.15.2 freeze).
final class ModifierHoldMonitor: @unchecked Sendable {
    static let shared = ModifierHoldMonitor()

    var onHoldBegan: (() -> Void)?
    var onHoldMoved: ((NSPoint) -> Void)?
    var onHoldEnded: (() -> Void)?
    /// Expert flick / sector key — apply without showing the HUD.
    var onExpertApply: ((LayoutWheelSector) -> Void)?
    var onEscape: (() -> Void)?
    var onCycle: (() -> Void)?
    /// Shift+scroll while holding paving — browse undo history (forward = older).
    var onHistory: ((Bool) -> Void)?
    var onRefine: (() -> Void)?
    var onCycleMain: ((Bool) -> Void)?
    var onSelectSector: ((LayoutWheelSector) -> Void)?
    var onConfirm: (() -> Void)?
    var onPanelChord: (() -> Void)?
    var onCancelClick: (() -> Void)?
    /// Hold P / ` — peek quasimode (overlay highlight only).
    var onPeekChanged: ((Bool) -> Void)?
    /// X — successive BSP cuts on the mini-desk sketch.
    var onSketchCut: (() -> Void)?
    /// ⌃⌥ + Rectangle chords while the wheel is not owning the gesture.
    var onRectangleSnap: ((RectangleSnapAction) -> Void)?
    /// ⌃⌥M — pin frontmost as main (0.18). Always armed when chord held.
    var onMainPin: (() -> Void)?
    /// ⌃⌥O — stop dynamic tiling on the current Space (U stays Rectangle top-left).
    var onStopTiling: (() -> Void)?
    /// Pointer dwell in a screen corner while dragging → open corner-anchored wheel.
    var onCornerDragDwell: (() -> Void)?

    // Placement wheel (locked kind == .placement)
    var onPlacementHoldBegan: (() -> Void)?
    var onPlacementHoldMoved: ((NSPoint) -> Void)?
    var onPlacementHoldEnded: (() -> Void)?
    var onPlacementExpertApply: ((PlacementWheelSlot) -> Void)?
    var onPlacementCycle: (() -> Void)?
    var onPlacementEscape: (() -> Void)?

    private var tap: CFMachPort?
    private var mouseButtonDown = false
    private var cornerDwellWork: DispatchWorkItem?
    private var cornerDwellArmed = false
    private var runLoopSource: CFRunLoopSource?
    private var arming = ModifierHoldArming()
    private var kindLock = WheelKindLock()
    private var lastChordFlags: UInt64 = 0
    private var lastPointerDx: Double = 0
    private var lastPointerDy: Double = 0
    private let holdDelay: TimeInterval = 0.40
    private let expertThreshold: CGFloat = 40
    private var delayWork: DispatchWorkItem?
    private var holdOrigin: NSPoint?
    private let lock = NSLock()
    /// Global mouse monitor — only while armed/holding (keeps the CGEvent tap off the hot path).
    private var pointerMonitor: Any?
    /// keycodes whose keyDown we swallowed — only those keyUps may be swallowed (symmetry).
    private var swallowedKeyDowns: Set<Int> = []
    /// Invalidates a pending async `beginHold` when release wins the race.
    private var holdGeneration: UInt64 = 0
    private var pendingBeginGeneration: UInt64?
    /// Coalesced pointer delivery while holding (one main hop per burst).
    private var pendingPointerPoint: NSPoint?
    private var pendingPointerWork: DispatchWorkItem?
    /// Placement uses a timer poll instead of NSEvent global monitor (tap + global monitor freezes).
    private var placementPollTimer: Timer?

    private(set) var lastError: String?
    private(set) var isEnabled = false

    private var phase: ModifierHoldArming.Phase {
        lock.lock()
        defer { lock.unlock() }
        return arming.phase
    }

    private var lockedKind: WheelChordKind? {
        lock.lock()
        defer { lock.unlock() }
        return kindLock.kind
    }

    private var shouldConsume: Bool {
        lock.lock()
        defer { lock.unlock() }
        return arming.shouldConsumeKeys
    }

    private var gestureActive: Bool {
        let p = phase
        return p == .armed || p == .holding || p == .expert
    }

    private var isPlacementHolding: Bool {
        lockedKind == .placement && (phase == .holding || phase == .expert)
    }

    func start() {
        stop()
        if InputInterceptionSettings.isSuspended {
            lastError = "Interception suspendue (Réglages)"
            isEnabled = false
            return
        }
        // No mouseMoved in the tap — every pixel would risk tap timeouts and typing glitches.
        // Split shifts for Swift 6.1 type-checker (Intel CI); one giant `|` expression times out there.
        func bit(_ type: CGEventType) -> CGEventMask { 1 << type.rawValue }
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
            if monitor.handle(type: type, event: event) {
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
            lastError = "Accessibility required for ⌃⌥ wheel"
            isEnabled = false
            return
        }

        tap = created
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, created, 0)
        if let runLoopSource {
            CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        CGEvent.tapEnable(tap: created, enable: true)
        isEnabled = true
        lastError = nil
    }

    func stop() {
        delayWork?.cancel()
        delayWork = nil
        stopPointerMonitor()
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        tap = nil
        runLoopSource = nil
        holdOrigin = nil
        mouseButtonDown = false
        cornerDwellWork?.cancel()
        cornerDwellWork = nil
        cornerDwellArmed = false
        swallowedKeyDowns.removeAll()
        delayWork?.cancel()
        delayWork = nil
        lock.lock()
        arming = ModifierHoldArming()
        kindLock.reset()
        lock.unlock()
        isEnabled = false
    }

    func notePanelChord() {
        applyEffect(performKey(.panelChord))
    }

    @discardableResult
    private func handle(type: CGEventType, event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if InputInterceptionSettings.isSuspended { return false }
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        if InputInterceptionSettings.isSuspended {
            return false
        }

        switch type {
        case .flagsChanged:
            lastChordFlags = event.flags.rawValue
            let input = WheelChordInput.from(flags: event.flags)
            let context = WheelChordContext.fromSettings()
            let base = WheelChordClassifier.baseChordActive(input)
            let anyWheel = context.pavingEnabled || context.placementEnabled

            // Shift alone must not end or apply — only loss of ⌃/⌥ (or Hyper ⌘) does.
            if base, anyWheel {
                holdOrigin = NSEvent.mouseLocation
                applyEffect(performModifiers(active: true))
            } else {
                // Must clear `.suppressed` too (click-to-apply leaves that phase while
                // ⌃⌥ are still down). `gestureActive` is false in suppressed, so the
                // old branch never returned to idle → shortcut dead until relaunch.
                if gestureActive || phase == .suppressed {
                    applyEffect(performModifiers(active: false))
                }
                holdOrigin = nil
                DispatchQueue.main.async {
                    PlacementWheelController.shared.noteChordIdle()
                }
            }

            if !base {
                stopPointerMonitor()
                swallowedKeyDowns.removeAll()
            }
            return false

        case .keyDown:
            return handleKeyDown(event)

        case .keyUp:
            let keycode = Int(event.getIntegerValueField(.keyboardEventKeycode))
            guard swallowedKeyDowns.contains(keycode) else { return false }
            swallowedKeyDowns.remove(keycode)
            if keycode == kVK_ANSI_P || keycode == kVK_ANSI_Grave {
                DispatchQueue.main.async { [weak self] in self?.onPeekChanged?(false) }
            }
            return true

        case .leftMouseDown:
            mouseButtonDown = true
            cornerDwellArmed = false
            cornerDwellWork?.cancel()
            if phase == .holding {
                let kind = lockedKind
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.phase == .holding || kind == .placement else { return }
                    if kind == .placement {
                        // Click confirms placement (user: select → click). Do not route
                        // through paving cancel + panelChord suppress while ⌃⌥ still held.
                        self.finishPlacementGesture(apply: true)
                    } else {
                        self.onCancelClick?()
                        self.applyEffect(self.performKey(.panelChord))
                    }
                }
                return true
            }
            return false

        case .leftMouseUp:
            mouseButtonDown = false
            cornerDwellWork?.cancel()
            cornerDwellWork = nil
            if cornerDwellArmed {
                cornerDwellArmed = false
                DispatchQueue.main.async {
                    LayoutWheelController.shared.noteCornerDragMouseUp()
                }
            }
            return false

        case .leftMouseDragged:
            handleCornerDragDwell()
            if cornerDwellArmed {
                let point = NSEvent.mouseLocation
                DispatchQueue.main.async {
                    LayoutWheelController.shared.noteCornerDragMoved(point)
                }
            } else if phase == .holding, lockedKind != .placement {
                // Placement aims via timer poll; ignore drag storms from the tap.
                handleMouseMoved()
            }
            return false

        case .rightMouseDown, .otherMouseDown:
            if phase == .holding {
                let kind = lockedKind
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    if kind == .placement {
                        self.finishPlacementGesture(apply: false)
                    } else {
                        self.onCancelClick?()
                        self.applyEffect(self.performKey(.panelChord))
                    }
                }
                return true
            }
            return false

        case .scrollWheel:
            if phase == .holding, lockedKind == .paving {
                let shift = event.flags.contains(.maskShift)
                let delta = event.getDoubleValueField(.scrollWheelEventDeltaAxis1)
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    if shift {
                        self.onHistory?(delta > 0)
                    } else {
                        self.onCycle?()
                    }
                }
                return true
            }
            if phase == .holding, lockedKind == .placement {
                DispatchQueue.main.async { [weak self] in self?.onPlacementCycle?() }
                return true
            }
            return false

        default:
            return false
        }
    }

    private func handleMouseMoved() {
        let point = NSEvent.mouseLocation
        if phase == .holding {
            // Coalesce: only the latest point matters; avoid flooding main with one block per pixel.
            pendingPointerPoint = point
            guard pendingPointerWork == nil else { return }
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.pendingPointerWork = nil
                let p = self.pendingPointerPoint ?? NSEvent.mouseLocation
                self.pendingPointerPoint = nil
                guard self.phase == .holding else { return }
                if self.lockedKind == .placement {
                    self.onPlacementHoldMoved?(p)
                } else {
                    self.onHoldMoved?(p)
                }
            }
            pendingPointerWork = work
            DispatchQueue.main.async(execute: work)
            return
        }
        if phase == .armed || phase == .expert, let origin = holdOrigin {
            let dx = Double(point.x - origin.x)
            let dy = Double(origin.y - point.y)
            lastPointerDx = dx
            lastPointerDy = dy
            applyEffect(performPointer(dx: dx, dy: dy))
        }
    }

    private func handleCornerDragDwell() {
        guard mouseButtonDown, phase == .idle || phase == .suppressed else {
            cornerDwellWork?.cancel()
            cornerDwellWork = nil
            return
        }
        // Corner drag is paving-only.
        guard WheelHoldSettings.isEnabled() else { return }
        let point = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) }
            ?? NSScreen.main
        guard let frame = screen?.visibleFrame else { return }
        let rect = LayoutRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height)
        guard ScreenCornerZone.hit(x: point.x, y: point.y, in: rect, inset: 28) != nil else {
            cornerDwellWork?.cancel()
            cornerDwellWork = nil
            cornerDwellArmed = false
            return
        }
        guard !cornerDwellArmed, cornerDwellWork == nil else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.mouseButtonDown, !self.cornerDwellArmed else { return }
            self.cornerDwellArmed = true
            DispatchQueue.main.async { self.onCornerDragDwell?() }
        }
        cornerDwellWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    private func handleKeyDown(_ event: CGEvent) -> Bool {
        let keycode = Int(event.getIntegerValueField(.keyboardEventKeycode))
        let flags = KeyboardConsumePolicy.Flags(
            control: event.flags.contains(.maskControl),
            option: event.flags.contains(.maskAlternate),
            shift: event.flags.contains(.maskShift),
            command: event.flags.contains(.maskCommand)
        )
        if flags.isOptionTyping {
            return false
        }

        lastChordFlags = event.flags.rawValue
        let chord = flags.isWheelChord
        let snapAction = RectangleSnap.action(keycode: keycode)
        let placementEnabled = snapAction.map {
            PlacementBindingStore.isEnabled(PlacementAction.from(snap: $0))
        } ?? false
        let policyPhase: KeyboardConsumePolicy.Phase = {
            switch phase {
            case .idle: return .idle
            case .armed: return .armed
            case .expert: return .expert
            case .holding: return .holding
            case .suppressed: return .suppressed
            }
        }()

        if keycode == kVK_ANSI_T && chord {
            applyEffect(performKey(.panelChord))
            DispatchQueue.main.async { [weak self] in self?.onPanelChord?() }
            return false
        }

        if chord, keycode == kVK_ANSI_M, phase != .holding, phase != .expert {
            DispatchQueue.main.async { [weak self] in self?.onMainPin?() }
            swallowedKeyDowns.insert(keycode)
            return true
        }

        if chord, keycode == kVK_ANSI_O {
            // Cancel any in-flight wheel arming/hold, then stop tiling on this Space.
            // (U remains Rectangle top-left — do not steal it.)
            applyEffect(performKey(.panelChord))
            DispatchQueue.main.async { [weak self] in self?.onStopTiling?() }
            swallowedKeyDowns.insert(keycode)
            return true
        }

        if placementEnabled, chord, !shouldConsume, let action = snapAction {
            applyEffect(performKey(.foreignShortcut))
            DispatchQueue.main.async { [weak self] in self?.onRectangleSnap?(action) }
            swallowedKeyDowns.insert(keycode)
            return true
        }

        // Placement wheel owns R / Esc / arrows while locked to placement.
        if isPlacementHolding {
            if keycode == kVK_Escape {
                applyEffect(performKey(.panelChord))
                swallowedKeyDowns.insert(keycode)
                return true
            }
            if keycode == kVK_ANSI_R {
                DispatchQueue.main.async { [weak self] in self?.onPlacementCycle?() }
                swallowedKeyDowns.insert(keycode)
                return true
            }
            if let slot = Self.placementSlot(forArrow: keycode) {
                DispatchQueue.main.async {
                    PlacementWheelController.shared.selectSlot(slot)
                }
                swallowedKeyDowns.insert(keycode)
                return true
            }
        }

        if !chord && phase != .holding && phase != .expert {
            return false
        }

        let kind = Self.keyKind(keycode)
        let owned = Self.isWheelOwnedKey(keycode)

        if !shouldConsume {
            switch kind {
            case .expertSector(let sector):
                applyEffect(performKey(.expertSector(sector)))
                if phase == .expert {
                    swallowedKeyDowns.insert(keycode)
                    return true
                }
                return false
            case .foreignShortcut, .other, .wheelControl:
                applyEffect(performKey(kind == .wheelControl ? .foreignShortcut : kind))
                return false
            case .panelChord:
                applyEffect(performKey(.panelChord))
                return false
            }
        }

        let mayConsume = KeyboardConsumePolicy.mayConsumeKeyDown(
            flags: flags,
            phase: policyPhase,
            isWheelOwnedKey: owned,
            snapsEnabled: placementEnabled,
            isSnapKey: snapAction != nil,
            interceptionSuspended: InputInterceptionSettings.isSuspended
        )

        switch kind {
        case .panelChord:
            applyEffect(performKey(.panelChord))
            return false
        case .expertSector(let sector):
            if phase == .expert {
                applyEffect(performKey(.expertSector(sector)))
                if mayConsume { swallowedKeyDowns.insert(keycode) }
                return mayConsume
            }
            if lockedKind == .paving {
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.phase == .holding else { return }
                    self.onSelectSector?(sector)
                }
            }
            if mayConsume { swallowedKeyDowns.insert(keycode) }
            return mayConsume
        case .foreignShortcut:
            if phase == .holding, lockedKind == .paving, let sector = Self.sector(forArrow: keycode) {
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.phase == .holding else { return }
                    self.onSelectSector?(sector)
                }
                if mayConsume { swallowedKeyDowns.insert(keycode) }
                return mayConsume
            }
            return false
        case .wheelControl:
            let consumed = handleWheelControl(keycode: keycode, shift: flags.shift)
            if consumed { swallowedKeyDowns.insert(keycode) }
            return consumed
        case .other:
            return false
        }
    }

    /// End placement without going through panelChord suppress while modifiers stay down.
    private func finishPlacementGesture(apply: Bool) {
        stopPointerMonitor()
        swallowedKeyDowns.removeAll()
        pendingBeginGeneration = nil
        holdGeneration &+= 1
        resetKindLock()
        lock.lock()
        arming.suppressAfterApply()
        lock.unlock()
        if apply {
            onPlacementHoldEnded?()
        } else {
            onPlacementEscape?()
        }
    }

    private func startPointerMonitor() {
        stopPlacementPointerPoll()
        guard pointerMonitor == nil else { return }
        pointerMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak self] _ in
            self?.handleMouseMoved()
        }
    }

    private func startPlacementPointerPoll() {
        guard placementPollTimer == nil else { return }
        // 20 Hz is enough for sector aiming; avoids NSEvent global monitor under the tap.
        let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
            self?.handleMouseMoved()
        }
        RunLoop.main.add(timer, forMode: .common)
        placementPollTimer = timer
    }

    private func stopPlacementPointerPoll() {
        placementPollTimer?.invalidate()
        placementPollTimer = nil
    }

    private func stopPointerMonitor() {
        if let pointerMonitor {
            NSEvent.removeMonitor(pointerMonitor)
        }
        pointerMonitor = nil
        stopPlacementPointerPoll()
        pendingPointerWork?.cancel()
        pendingPointerWork = nil
        pendingPointerPoint = nil
    }

    private func handleWheelControl(keycode: Int, shift: Bool) -> Bool {
        guard phase == .holding, lockedKind == .paving else { return false }
        switch keycode {
        case kVK_Escape:
            applyEffect(performKey(.panelChord))
            return true
        case kVK_ANSI_R:
            DispatchQueue.main.async { [weak self] in
                guard let self, self.phase == .holding else { return }
                self.onRefine?()
            }
            return true
        case kVK_Tab:
            DispatchQueue.main.async { [weak self] in
                guard let self, self.phase == .holding else { return }
                self.onCycleMain?(!shift)
            }
            return true
        case kVK_ANSI_P, kVK_ANSI_Grave:
            DispatchQueue.main.async { [weak self] in
                guard let self, self.phase == .holding else { return }
                self.onPeekChanged?(true)
            }
            return true
        case kVK_ANSI_X:
            DispatchQueue.main.async { [weak self] in
                guard let self, self.phase == .holding else { return }
                self.onSketchCut?()
            }
            return true
        case kVK_Return, kVK_ANSI_KeypadEnter:
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.onConfirm?()
                self.lock.lock()
                self.arming.suppressAfterApply()
                self.lock.unlock()
            }
            return true
        default:
            return false
        }
    }

    private func performModifiers(active: Bool) -> ModifierHoldArming.Effect {
        lock.lock()
        defer { lock.unlock() }
        return arming.modifiersChanged(active: active)
    }

    private func performKey(_ kind: ModifierHoldArming.KeyKind) -> ModifierHoldArming.Effect {
        lock.lock()
        defer { lock.unlock() }
        return arming.keyPressed(kind: kind)
    }

    private func performPointer(dx: Double, dy: Double) -> ModifierHoldArming.Effect {
        lock.lock()
        defer { lock.unlock() }
        return arming.pointerMoved(dx: dx, dy: dy, threshold: Double(expertThreshold))
    }

    private func performDelayElapsed() -> ModifierHoldArming.Effect {
        lock.lock()
        defer { lock.unlock() }
        return arming.delayElapsed()
    }

    private func lockKindFromCurrentFlags() -> WheelChordKind? {
        lock.lock()
        defer { lock.unlock() }
        let candidate = WheelChordClassifier.kind(
            rawFlags: lastChordFlags,
            context: .fromSettings()
        )
        return kindLock.resolve(candidate)
    }

    private func resetKindLock() {
        lock.lock()
        kindLock.reset()
        lock.unlock()
    }

    private func applyEffect(_ effect: ModifierHoldArming.Effect) {
        switch effect {
        case .none:
            break
        case .scheduleBegin:
            delayWork?.cancel()
            // Light poll during arm so expert flick still works without a global monitor.
            startPlacementPointerPoll()
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.applyEffect(self.performDelayElapsed())
            }
            delayWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + holdDelay, execute: work)
        case .cancelScheduled:
            delayWork?.cancel()
            delayWork = nil
            stopPointerMonitor()
            resetKindLock()
        case .commitExpert:
            delayWork?.cancel()
            delayWork = nil
            let kind = lockKindFromCurrentFlags()
            if kind == .placement {
                startPlacementPointerPoll()
            } else {
                startPointerMonitor()
            }
            // Seed last pointer from current mouse vs hold origin for expert apply.
            if let origin = holdOrigin {
                let point = NSEvent.mouseLocation
                lastPointerDx = Double(point.x - origin.x)
                lastPointerDy = Double(origin.y - point.y)
            }
        case .beginHold:
            delayWork = nil
            let kind = lockKindFromCurrentFlags()
            if kind == .placement {
                startPlacementPointerPoll()
            } else {
                startPointerMonitor()
            }
            holdGeneration &+= 1
            let generation = holdGeneration
            pendingBeginGeneration = generation
            // Never show HUD / mutate AppKit from inside the CGEventTap callback.
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                guard self.pendingBeginGeneration == generation else { return }
                self.pendingBeginGeneration = nil
                guard self.phase == .holding else { return }
                switch kind {
                case .placement:
                    self.onPlacementHoldBegan?()
                case .paving:
                    self.onHoldBegan?()
                case nil:
                    self.applyEffect(self.performKey(.panelChord))
                }
            }
        case .cancelHold:
            delayWork?.cancel()
            delayWork = nil
            stopPointerMonitor()
            swallowedKeyDowns.removeAll()
            pendingBeginGeneration = nil
            holdGeneration &+= 1
            let kind = lockedKind
            resetKindLock()
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if kind == .placement {
                    self.onPlacementEscape?()
                } else {
                    self.onEscape?()
                }
            }
        case .endApply:
            delayWork?.cancel()
            delayWork = nil
            stopPointerMonitor()
            swallowedKeyDowns.removeAll()
            let beginWasPending = pendingBeginGeneration != nil
            pendingBeginGeneration = nil
            holdGeneration &+= 1
            let kind = lockedKind
            let dx = lastPointerDx
            let dy = lastPointerDy
            resetKindLock()
            // Defer out of the tap. If HUD begin never ran, apply expert-style from pointer.
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if kind == .placement {
                    if beginWasPending {
                        let slot = PlacementWheelSession.slot(dx: dx, dy: dy)
                        self.onPlacementExpertApply?(slot)
                    } else {
                        self.onPlacementHoldEnded?()
                    }
                } else if beginWasPending {
                    let sector = ModifierHoldArming.sector(dx: dx, dy: dy)
                    self.onExpertApply?(sector)
                } else {
                    self.onHoldEnded?()
                }
            }
        case .endExpertApply(let sector):
            delayWork?.cancel()
            delayWork = nil
            stopPointerMonitor()
            swallowedKeyDowns.removeAll()
            pendingBeginGeneration = nil
            holdGeneration &+= 1
            let kind = lockKindFromCurrentFlags() ?? lockedKind
            let dx = lastPointerDx
            let dy = lastPointerDy
            resetKindLock()
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if kind == .placement {
                    let slot = PlacementWheelSession.slot(dx: dx, dy: dy)
                    self.onPlacementExpertApply?(slot)
                } else {
                    self.onExpertApply?(sector)
                }
            }
        }
    }

    private static func keyKind(_ keycode: Int) -> ModifierHoldArming.KeyKind {
        if keycode == kVK_ANSI_T { return .panelChord }
        if let sector = sector(forHomeRow: keycode) {
            return .expertSector(sector)
        }
        if sector(forArrow: keycode) != nil {
            return .foreignShortcut
        }
        switch keycode {
        case kVK_ANSI_R, kVK_Tab, kVK_Return, kVK_ANSI_KeypadEnter, kVK_Escape,
             kVK_ANSI_P, kVK_ANSI_Grave, kVK_ANSI_X:
            return .wheelControl
        default:
            return .other
        }
    }

    private static func isWheelOwnedKey(_ keycode: Int) -> Bool {
        switch keyKind(keycode) {
        case .expertSector, .wheelControl:
            return true
        case .foreignShortcut:
            return true
        case .panelChord, .other:
            return false
        }
    }

    private static func sector(forArrow keycode: Int) -> LayoutWheelSector? {
        switch keycode {
        case kVK_LeftArrow: return .left
        case kVK_RightArrow: return .right
        case kVK_UpArrow: return .top
        case kVK_DownArrow: return .bottom
        default: return nil
        }
    }

    private static func placementSlot(forArrow keycode: Int) -> PlacementWheelSlot? {
        switch keycode {
        case kVK_LeftArrow: return .left
        case kVK_RightArrow: return .right
        case kVK_UpArrow: return .top
        case kVK_DownArrow: return .bottom
        case kVK_Space: return .center
        default: return nil
        }
    }

    private static func sector(forHomeRow keycode: Int) -> LayoutWheelSector? {
        switch keycode {
        case kVK_ANSI_W: return .top
        case kVK_ANSI_A: return .left
        case kVK_ANSI_S: return .bottom
        case kVK_ANSI_D: return .right
        case kVK_Space: return .center
        default: return nil
        }
    }
}
