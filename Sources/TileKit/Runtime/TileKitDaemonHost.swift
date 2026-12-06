import Foundation

/// In-process daemon host: IPC + observers + dynamic runtime.
@MainActor
public final class TileKitDaemonHost {
    public let runtime: DynamicTilingRuntime
    public private(set) var observer: SystemEventObserver?
    private var server: UnixSocketServer?
    public private(set) var isRunning = false
    private var shouldStopRunLoop = false

    public init(dryRun: Bool = false) {
        self.runtime = DynamicTilingRuntime(dryRun: dryRun)
    }

    public func start(bridgeHandler: @escaping @Sendable (DaemonEnvelope) -> DaemonResponse) throws {
        guard !isRunning else { return }

        // Do not prompt from the daemon spawn path — a modal dialog wedges service start.
        _ = AccessibilityTrust.report(prompt: false)

        let observer = SystemEventObserver(runtime: runtime)
        observer.start()
        self.observer = observer

        let server = UnixSocketServer(handler: bridgeHandler)
        try server.start()
        self.server = server

        try RuntimePaths.ensureSupportDirectory()
        try "\(ProcessInfo.processInfo.processIdentifier)\n"
            .write(to: RuntimePaths.pidURL, atomically: true, encoding: .utf8)

        isRunning = true
    }

    /// Convenience for in-process tests without a Sendable bridge.
    public func start() throws {
        final class Box: @unchecked Sendable {
            var response: DaemonResponse?
            weak var host: TileKitDaemonHost?
        }
        let box = Box()
        box.host = self
        try start { envelope in
            let semaphore = DispatchSemaphore(value: 0)
            DispatchQueue.main.async {
                box.response = box.host?.handlePublic(envelope)
                    ?? DaemonResponse(id: envelope.id, ok: false, message: "unavailable")
                semaphore.signal()
            }
            _ = semaphore.wait(timeout: .now() + 10)
            return box.response
                ?? DaemonResponse(id: envelope.id, ok: false, message: "timeout")
        }
    }

    public func start(bridge: DaemonIPCHandling) throws {
        try start(bridgeHandler: { envelope in
            bridge.handle(envelope)
        })
    }

    public func stop() {
        observer?.stop()
        observer = nil
        server?.stop()
        server = nil
        try? FileManager.default.removeItem(at: RuntimePaths.pidURL)
        isRunning = false
        shouldStopRunLoop = true
        CFRunLoopStop(CFRunLoopGetMain())
    }

    public func runLoopForever() {
        while !shouldStopRunLoop {
            _ = CFRunLoopRunInMode(CFRunLoopMode.defaultMode, 1.0, false)
        }
    }

    public func handlePublic(_ envelope: DaemonEnvelope) -> DaemonResponse {
        switch envelope.request {
        case .ping:
            return DaemonResponse(id: envelope.id, ok: true, message: "pong")
        case .status:
            return encodeStatus(id: envelope.id)
        case .metrics:
            return encodeMetrics(id: envelope.id)
        case .applyDynamic(let kindRaw, let gap, let ratio, let mainApp, let frontmostPID):
            return applyDynamic(
                id: envelope.id,
                kindRaw: kindRaw,
                gap: gap,
                ratio: ratio,
                mainApp: mainApp,
                frontmostPID: frontmostPID
            )
        case .windowOp(let payload):
            let result = runtime.performWindowOp(payload)
            return DaemonResponse(id: envelope.id, ok: result.ok, message: result.message)
        case .off:
            let message = runtime.disable(spaceID: currentSpaceID())
            return DaemonResponse(id: envelope.id, ok: true, message: message)
        case .offAll:
            let message = runtime.disable(spaceID: nil)
            return DaemonResponse(id: envelope.id, ok: true, message: message)
        case .shutdown:
            DispatchQueue.main.async { self.stop() }
            return DaemonResponse(id: envelope.id, ok: true, message: "shutting down")
        }
    }

    private func applyDynamic(
        id: String,
        kindRaw: String,
        gap: Double?,
        ratio: Double?,
        mainApp: String?,
        frontmostPID: Int32?
    ) -> DaemonResponse {
        guard let kind = LayoutKind(rawValue: kindRaw) else {
            return DaemonResponse(id: id, ok: false, message: "unknown layout '\(kindRaw)'")
        }
        let descriptor = LayoutRegistry.descriptor(for: kind)
        guard descriptor.supportedPolicies.contains(.dynamic) else {
            return DaemonResponse(id: id, ok: false, message: "layout does not support --dynamic")
        }
        guard let spaceID = currentSpaceID() else {
            return DaemonResponse(id: id, ok: false, message: "current Space unavailable")
        }
        let displays = DisplayDiscovery.discover()
        let workArea = PreviewService.workAreaCG(from: displays)
        var config = LayoutConfig()
        if let gap { config.gap = gap }
        if let ratio { config.mainRatio = ratio }
        let resolvedMain = mainApp
            ?? SpaceConfigStore.loadOrEmpty().config(for: spaceID)?.mainApp
        do {
            let message = try runtime.enable(
                spaceID: spaceID,
                kind: kind,
                config: config,
                workArea: workArea,
                mainApp: resolvedMain,
                frontmostPID: frontmostPID
            )
            runtime.reconcileAll()
            return DaemonResponse(id: id, ok: true, message: message)
        } catch {
            return DaemonResponse(id: id, ok: false, message: "\(error)")
        }
    }

    private func currentSpaceID() -> UInt64? {
        let spaces = SpaceDiscovery.discover()
        return SpaceDiscovery.currentSpaceIDs(from: spaces).first
    }

    private func encodeStatus(id: String) -> DaemonResponse {
        let competing = WindowManagerProbe.detect().filter(\.running).map(\.name)
        let metrics = runtime.snapshotMetrics(competing: competing)
        let spaces = SpaceDiscovery.discover()
        let report = DaemonStatusReport(
            running: true,
            pid: ProcessInfo.processInfo.processIdentifier,
            socketPath: RuntimePaths.socketPath,
            managedSpaces: runtime.managedSpacesDTO(),
            metrics: metrics,
            accessibilityTrusted: AccessibilityTrust.report(prompt: false).trusted,
            spaceCapability: spaces.capability.rawValue
        )
        let json = try? OutputEncoding.jsonString(report)
        return DaemonResponse(id: id, ok: true, message: "ok", payloadJSON: json)
    }

    private func encodeMetrics(id: String) -> DaemonResponse {
        let competing = WindowManagerProbe.detect().filter(\.running).map(\.name)
        let metrics = runtime.snapshotMetrics(competing: competing)
        let json = try? OutputEncoding.jsonString(metrics)
        return DaemonResponse(id: id, ok: true, message: "ok", payloadJSON: json)
    }
}

/// IPC handler capability used by `tilekitd` bridge.
public protocol DaemonIPCHandling: AnyObject, Sendable {
    func handle(_ envelope: DaemonEnvelope) -> DaemonResponse
}
