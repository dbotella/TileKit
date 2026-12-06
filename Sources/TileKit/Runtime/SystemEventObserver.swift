import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

/// Native macOS event adapters → `DynamicTilingRuntime.handle`.
public final class SystemEventObserver: NSObject, @unchecked Sendable {
    private weak var runtime: DynamicTilingRuntime?
    private var axObservers: [pid_t: AXObserver] = [:]
    private let lock = NSLock()
    private var displayCallbackInstalled = false
    private var workspaceObservers: [NSObjectProtocol] = []
    public private(set) var isRunning = false
    public private(set) var lastStartError: String?

    public init(runtime: DynamicTilingRuntime) {
        self.runtime = runtime
        super.init()
    }

    public func start() {
        lock.lock()
        defer { lock.unlock() }
        guard !isRunning else { return }
        lastStartError = nil

        let center = NSWorkspace.shared.notificationCenter
        workspaceObservers = [
            center.addObserver(
                forName: NSWorkspace.didLaunchApplicationNotification,
                object: nil,
                queue: .main
            ) { [weak self] note in
                let pid = Self.pid(from: note)
                self?.onAppLaunched(pid: pid)
            },
            center.addObserver(
                forName: NSWorkspace.didTerminateApplicationNotification,
                object: nil,
                queue: .main
            ) { [weak self] note in
                let pid = Self.pid(from: note)
                self?.onAppTerminated(pid: pid)
            },
            center.addObserver(
                forName: NSWorkspace.didActivateApplicationNotification,
                object: nil,
                queue: .main
            ) { [weak self] note in
                let pid = Self.pid(from: note)
                self?.emit(.applicationFrontSwitched, processID: pid)
            },
            center.addObserver(
                forName: NSWorkspace.activeSpaceDidChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.emit(.spaceChanged)
            },
            center.addObserver(
                forName: NSWorkspace.didWakeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.emit(.spaceChanged)
            },
        ]

        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            let pid = app.processIdentifier
            if pid > 0 {
                _ = observeApplicationUnlocked(pid: pid)
            }
        }

        if !displayCallbackInstalled {
            CGDisplayRegisterReconfigurationCallback(Self.displayReconfigured, Unmanaged.passUnretained(self).toOpaque())
            displayCallbackInstalled = true
        }

        isRunning = true
    }

    public func stop() {
        lock.lock()
        defer { lock.unlock() }
        guard isRunning else { return }
        let center = NSWorkspace.shared.notificationCenter
        for token in workspaceObservers {
            center.removeObserver(token)
        }
        workspaceObservers.removeAll()

        for (_, observer) in axObservers {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
        }
        axObservers.removeAll()

        if displayCallbackInstalled {
            CGDisplayRemoveReconfigurationCallback(Self.displayReconfigured, Unmanaged.passUnretained(self).toOpaque())
            displayCallbackInstalled = false
        }
        isRunning = false
    }

    @discardableResult
    public func observeApplication(pid: pid_t) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return observeApplicationUnlocked(pid: pid)
    }

    private func observeApplicationUnlocked(pid: pid_t) -> Bool {
        if axObservers[pid] != nil { return true }

        var observer: AXObserver?
        let error = AXObserverCreate(pid, Self.axCallback, &observer)
        guard error == .success, let observer else {
            lastStartError = "AXObserverCreate failed for pid \(pid): \(error.rawValue)"
            return false
        }

        let app = AXUIElementCreateApplication(pid)
        let unsafeSelf = Unmanaged.passUnretained(self).toOpaque()
        for name in Self.windowNotifications {
            let add = AXObserverAddNotification(observer, app, name as CFString, unsafeSelf)
            if add != .success && add != .notificationAlreadyRegistered {
                continue
            }
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
        axObservers[pid] = observer
        return true
    }

    private func onAppLaunched(pid: pid_t?) {
        guard let pid else { return }
        _ = observeApplication(pid: pid)
        emit(.applicationLaunched, processID: pid)
    }

    private func onAppTerminated(pid: pid_t?) {
        guard let pid else { return }
        lock.lock()
        if let observer = axObservers.removeValue(forKey: pid) {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
        }
        lock.unlock()
        emit(.applicationTerminated, processID: pid)
    }

    private func emit(_ kind: YabaiEventKind, windowID: UInt32? = nil, processID: pid_t? = nil) {
        runtime?.handle(event: YabaiEvent(kind: kind, windowID: windowID, processID: processID))
    }

    private static func pid(from note: Notification) -> pid_t? {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
            return nil
        }
        let pid = app.processIdentifier
        return pid > 0 ? pid : nil
    }

    private static let windowNotifications: [String] = [
        kAXWindowCreatedNotification as String,
        kAXUIElementDestroyedNotification as String,
        kAXFocusedWindowChangedNotification as String,
        kAXWindowMovedNotification as String,
        kAXWindowResizedNotification as String,
        kAXWindowMiniaturizedNotification as String,
        kAXWindowDeminiaturizedNotification as String,
        kAXTitleChangedNotification as String,
    ]

    private static let axCallback: AXObserverCallback = { _, element, notification, refcon in
        guard let refcon else { return }
        let observer = Unmanaged<SystemEventObserver>.fromOpaque(refcon).takeUnretainedValue()
        let name = (notification as String)
        let windowID = PrivateAXBridge.shared.windowID(for: element)
        DispatchQueue.main.async {
            observer.handleAX(notification: name, windowID: windowID)
        }
    }

    private func handleAX(notification: String, windowID: UInt32?) {
        let kind: YabaiEventKind?
        if notification == (kAXWindowCreatedNotification as String) {
            kind = .windowCreated
        } else if notification == (kAXUIElementDestroyedNotification as String) {
            kind = .windowDestroyed
        } else if notification == (kAXFocusedWindowChangedNotification as String) {
            kind = .windowFocused
        } else if notification == (kAXWindowMovedNotification as String) {
            kind = .windowMoved
        } else if notification == (kAXWindowResizedNotification as String) {
            kind = .windowResized
        } else if notification == (kAXWindowMiniaturizedNotification as String) {
            kind = .windowMinimized
        } else if notification == (kAXWindowDeminiaturizedNotification as String) {
            kind = .windowDeminimized
        } else if notification == (kAXTitleChangedNotification as String) {
            kind = .windowTitleChanged
        } else {
            kind = nil
        }
        guard let kind else { return }
        emit(kind, windowID: windowID)
    }

    private static let displayReconfigured: CGDisplayReconfigurationCallBack = { _, flags, userInfo in
        guard let userInfo else { return }
        let observer = Unmanaged<SystemEventObserver>.fromOpaque(userInfo).takeUnretainedValue()
        let kind: YabaiEventKind
        if flags.contains(.addFlag) {
            kind = .displayAdded
        } else if flags.contains(.removeFlag) {
            kind = .displayRemoved
        } else if flags.contains(.movedFlag) {
            kind = .displayMoved
        } else if flags.contains(.desktopShapeChangedFlag) || flags.contains(.setModeFlag) {
            kind = .displayResized
        } else {
            kind = .displayChanged
        }
        DispatchQueue.main.async {
            observer.emit(kind)
        }
    }
}
