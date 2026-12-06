import AppKit
import Carbon.HIToolbox
import CoreGraphics
import Foundation
import TileKit

/// ⌃⌥ wheel arming + expert marking.
/// Consumes keys **only** while `holding` / `expert`.
/// Rectangle-style snaps are **opt-in** (`rectangleSnapsEnabled`); when off,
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
    /// Shift+scroll while holding — browse undo history (forward = older).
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
    /// Pointer dwell in a screen corner while dragging → open corner-anchored wheel.
    var onCornerDragDwell: (() -> Void)?

    private var tap: CFMachPort?
    private var mouseButtonDown = false
    private var cornerDwellWork: DispatchWorkItem?
    private var cornerDwellArmed = false
    private var runLoopSource: CFRunLoopSource?
    private var arming = ModifierHoldArming()
    private let holdDelay: TimeInterval = 0.40
    private let expertThreshold: CGFloat = 40
    private var delayWork: DispatchWorkItem?
    private var holdOrigin: NSPoint?
    private let lock = NSLock()
    /// Global mouse monitor — only while armed/holding (keeps the CGEvent tap off the hot path).
    private var pointerMonitor: Any?
    /// keycodes whose keyDown we swallowed — only those keyUps may be swallowed (symmetry).
    private var swallowedKeyDowns: Set<Int> = []

    private(set) var lastError: String?
    private(set) var isEnabled = false

    private var phase: ModifierHoldArming.Phase {
        lock.lock()
        defer { lock.unlock() }
        return arming.phase
    }

    private var shouldConsume: Bool {
        lock.lock()
        defer { lock.unlock() }
        return arming.shouldConsumeKeys
    }

    func start() {
        stop()
        if InputInterceptionSettings.isSuspended {
            lastError = "Interception suspendue (Réglages)"
            isEnabled = false
            return
        }
        // No mouseMoved in the tap — every pixel would risk tap timeouts and typing glitches.
        let mask =
            (1 << CGEventType.flagsChanged.rawValue)
            | (1 << CGEventType.keyDown.rawValue)
            | (1 << CGEventType.keyUp.rawValue)
            | (1 << CGEventType.scrollWheel.rawValue)
            | (1 << CGEventType.leftMouseDown.rawValue)
            | (1 << CGEventType.leftMouseUp.rawValue)
            | (1 << CGEventType.leftMouseDragged.rawValue)
            | (1 << CGEventType.rightMouseDown.rawValue)
            | (1 << CGEventType.otherMouseDown.rawValue)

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
        lock.lock()
        arming = ModifierHoldArming()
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
            let flags = event.flags
            let combo = flags.contains(.maskControl) && flags.contains(.maskAlternate)
            let clean = combo && !flags.contains(.maskCommand)
            if clean {
                holdOrigin = NSEvent.mouseLocation
                startPointerMonitor()
            }
            applyEffect(performModifiers(active: clean))
            if !clean {
                holdOrigin = nil
                // Keep pointer monitor while HUD/expert still owns the gesture.
                if phase == .idle || phase == .suppressed {
                    stopPointerMonitor()
                    swallowedKeyDowns.removeAll()
                }
            }
            return false

        case .keyDown:
            return handleKeyDown(event)

        case .keyUp:
            let keycode = Int(event.getIntegerValueField(.keyboardEventKeycode))
            // Symmetry: only swallow keyUp if we swallowed the matching keyDown.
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
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    self.onCancelClick?()
                    self.applyEffect(self.performKey(.panelChord))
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
            } else if phase == .holding {
                handleMouseMoved()
            }
            return false

        case .rightMouseDown, .otherMouseDown:
            guard phase == .holding else { return false }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.onCancelClick?()
                self.applyEffect(self.performKey(.panelChord))
            }
            return true

        case .scrollWheel:
            guard phase == .holding else { return false }
            let shift = event.flags.contains(.maskShift)
            let delta = event.getDoubleValueField(.scrollWheelEventDeltaAxis1)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if shift {
                    // Positive delta = scroll up → older history.
                    self.onHistory?(delta > 0)
                } else {
                    self.onCycle?()
                }
            }
            return true

        default:
            return false
        }
    }

    private func handleMouseMoved() {
        let point = NSEvent.mouseLocation
        let current = phase
        if current == .holding {
            DispatchQueue.main.async { [weak self] in
                self?.onHoldMoved?(point)
            }
            return
        }
        guard current == .armed || current == .expert, let origin = holdOrigin else { return }
        let dx = Double(point.x - origin.x)
        let dy = Double(origin.y - point.y) // AppKit Y up → session down+
        applyEffect(performPointer(dx: dx, dy: dy))
    }

    private func handleCornerDragDwell() {
        guard mouseButtonDown, phase == .idle || phase == .suppressed else {
            cornerDwellWork?.cancel()
            cornerDwellWork = nil
            return
        }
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
        // Hard rule: Option typing (pipe, @, brackets on AZERTY) always passes.
        if flags.isOptionTyping {
            return false
        }

        let chord = flags.isWheelChord
        let snapsOn = UserDefaults.standard.bool(forKey: RectangleSnap.enabledDefaultsKey)
        let snapAction = RectangleSnap.action(keycode: keycode)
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

        // ⌃⌥M = main pin (product binding). Maximize snap moved to Z.
        if chord, keycode == kVK_ANSI_M, phase != .holding, phase != .expert {
            DispatchQueue.main.async { [weak self] in self?.onMainPin?() }
            swallowedKeyDowns.insert(keycode)
            return true
        }

        if snapsOn, chord, !shouldConsume, let action = snapAction {
            applyEffect(performKey(.foreignShortcut))
            DispatchQueue.main.async { [weak self] in self?.onRectangleSnap?(action) }
            swallowedKeyDowns.insert(keycode)
            return true
        }

        if !chord && phase != .holding && phase != .expert {
            return false
        }

        let kind = Self.keyKind(keycode)
        let owned = Self.isWheelOwnedKey(keycode)

        // Before the wheel owns the gesture: contaminate or expert-commit only.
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
            snapsEnabled: snapsOn,
            isSnapKey: snapAction != nil,
            interceptionSuspended: InputInterceptionSettings.isSuspended
        )

        // Holding or expert — TileKit owns matching keys.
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
            DispatchQueue.main.async { [weak self] in
                guard let self, self.phase == .holding else { return }
                self.onSelectSector?(sector)
            }
            if mayConsume { swallowedKeyDowns.insert(keycode) }
            return mayConsume
        case .foreignShortcut:
            if phase == .holding, let sector = Self.sector(forArrow: keycode) {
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

    private func startPointerMonitor() {
        guard pointerMonitor == nil else { return }
        pointerMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak self] _ in
            self?.handleMouseMoved()
        }
    }

    private func stopPointerMonitor() {
        if let pointerMonitor {
            NSEvent.removeMonitor(pointerMonitor)
        }
        pointerMonitor = nil
    }

    private func handleWheelControl(keycode: Int, shift: Bool) -> Bool {
        guard phase == .holding else { return false }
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

    private func applyEffect(_ effect: ModifierHoldArming.Effect) {
        switch effect {
        case .none:
            break
        case .scheduleBegin:
            delayWork?.cancel()
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.applyEffect(self.performDelayElapsed())
            }
            delayWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + holdDelay, execute: work)
        case .cancelScheduled:
            delayWork?.cancel()
            delayWork = nil
        case .commitExpert:
            delayWork?.cancel()
            delayWork = nil
            startPointerMonitor()
        case .beginHold:
            delayWork = nil
            startPointerMonitor()
            DispatchQueue.main.async { [weak self] in self?.onHoldBegan?() }
        case .cancelHold:
            delayWork?.cancel()
            delayWork = nil
            stopPointerMonitor()
            swallowedKeyDowns.removeAll()
            DispatchQueue.main.async { [weak self] in self?.onEscape?() }
        case .endApply:
            delayWork?.cancel()
            delayWork = nil
            stopPointerMonitor()
            swallowedKeyDowns.removeAll()
            DispatchQueue.main.async { [weak self] in self?.onHoldEnded?() }
        case .endExpertApply(let sector):
            delayWork?.cancel()
            delayWork = nil
            stopPointerMonitor()
            swallowedKeyDowns.removeAll()
            DispatchQueue.main.async { [weak self] in self?.onExpertApply?(sector) }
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
            return true // arrows swallowed only while consuming (holding)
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
