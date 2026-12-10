import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import TileKit

/// Intercepts clicks on the green traffic-light control and maximizes into the
/// visible work area instead of entering native Full Screen (Rectangle-style).
/// Reimplemented from observed behavior; does not copy Rectangle sources.
final class GreenButtonInterceptor: @unchecked Sendable {
    static let shared = GreenButtonInterceptor()

    private let lock = NSLock()
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var pendingWindow: AXUIElement?
    private var pendingButtonFrame: CGRect?
    private var pendingWindowID: UInt32?
    private var pendingPID: pid_t?

    private(set) var isEnabled = false
    private(set) var lastError: String?

    func setEnabled(_ enabled: Bool) {
        if enabled {
            start()
        } else {
            stop()
        }
    }

    func start() {
        lock.lock()
        defer { lock.unlock() }
        lastError = nil
        guard tap == nil else {
            isEnabled = true
            return
        }
        guard AccessibilityTrust.report(prompt: true).trusted else {
            lastError = L10n.t(.accessibilityRequiredGreenButton)
            isEnabled = false
            return
        }

        let mask = (1 << CGEventType.leftMouseDown.rawValue) | (1 << CGEventType.leftMouseUp.rawValue)
        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            guard let userInfo else { return Unmanaged.passUnretained(event) }
            let interceptor = Unmanaged<GreenButtonInterceptor>.fromOpaque(userInfo).takeUnretainedValue()
            return interceptor.handle(type: type, event: event)
        }

        guard let created = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            lastError = L10n.t(.greenButtonTapFailed)
            isEnabled = false
            return
        }

        tap = created
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, created, 0)
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: created, enable: true)
        isEnabled = true
    }

    func stop() {
        lock.lock()
        defer { lock.unlock() }
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        if let tap {
            CFMachPortInvalidate(tap)
        }
        tap = nil
        runLoopSource = nil
        pendingWindow = nil
        pendingButtonFrame = nil
        pendingWindowID = nil
        pendingPID = nil
        isEnabled = false
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if InputInterceptionSettings.isSuspended {
            return Unmanaged.passUnretained(event)
        }
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            lock.lock()
            if InputInterceptionSettings.isSuspended {
                lock.unlock()
                return Unmanaged.passUnretained(event)
            }
            if let tap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            lock.unlock()
            return Unmanaged.passUnretained(event)
        }

        // Modifier chords fall through to native Full Screen / Option-zoom.
        let flags = event.flags.intersection([.maskShift, .maskControl, .maskAlternate, .maskCommand])
        guard flags.isEmpty else {
            return Unmanaged.passUnretained(event)
        }

        let location = axPoint(fromQuartz: event.location)

        switch type {
        case .leftMouseDown:
            guard let hit = AXHitTesting.element(at: location),
                  AXHitTesting.isEnlargeButton(hit),
                  let buttonFrame = AXHitTesting.frame(of: hit),
                  let window = AXHitTesting.windowElement(from: hit),
                  let windowID = AXHitTesting.windowID(of: window),
                  let pid = AXHitTesting.pid(of: window)
            else {
                return Unmanaged.passUnretained(event)
            }
            lock.lock()
            pendingWindow = window
            pendingButtonFrame = buttonFrame
            pendingWindowID = windowID
            pendingPID = pid
            lock.unlock()
            return nil

        case .leftMouseUp:
            lock.lock()
            let window = pendingWindow
            let buttonFrame = pendingButtonFrame
            let windowID = pendingWindowID
            let pid = pendingPID
            pendingWindow = nil
            pendingButtonFrame = nil
            pendingWindowID = nil
            pendingPID = nil
            lock.unlock()

            guard let window, let buttonFrame, let windowID, let pid else {
                return Unmanaged.passUnretained(event)
            }
            // Release outside the button cancels, matching native control behavior.
            if buttonFrame.contains(location) {
                DispatchQueue.main.async {
                    Self.executeMaximize(window: window, windowID: windowID, pid: pid)
                }
            }
            return nil

        default:
            return Unmanaged.passUnretained(event)
        }
    }

    @MainActor
    private static func executeMaximize(window: AXUIElement, windowID: UInt32, pid: pid_t) {
        do {
            let report = try MaximizeService.toggle(element: window, windowID: windowID, pid: pid)
            AppSession.model.lastMessage = L10n.t(.greenButtonActionMsg, "\(report.action)", report.windowID)
            AppSession.model.lastError = report.success ? "" : (report.detail ?? L10n.t(.failureShort))
        } catch {
            AppSession.model.lastError = L10n.t(.greenButtonErrorMsg, "\(error)")
        }
    }

    /// CGEvent Quartz point (origin bottom-left of main display) → AX screen point (origin top-left).
    private func axPoint(fromQuartz point: CGPoint) -> CGPoint {
        let primaryMaxY = NSScreen.screens.first(where: { $0.frame.origin == .zero })?.frame.maxY
            ?? NSScreen.main?.frame.maxY
            ?? 0
        return CGPoint(x: point.x, y: primaryMaxY - point.y)
    }
}
