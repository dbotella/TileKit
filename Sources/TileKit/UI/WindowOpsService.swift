import AppKit
import Foundation

public enum WindowOpsAction: Equatable, Sendable {
    case focus(YabaiDirection)
    case focusNext
    case focusPrev
    case swap(YabaiDirection)
    case warp(YabaiDirection)
    case ratio(Double)
    case zoom
    case rotate(degrees: Int)
    case balance
    case equalize
    case mirrorVertical
    case mirrorHorizontal
    /// Pin (+ place unless pinOnly). `promote` parses to `main(pinOnly: false)`.
    case main(pinOnly: Bool)
    case mainClear
    /// Detach window from dynamic tiling (floats; siblings reflow).
    case float
    /// Return a floated window to dynamic tiling.
    case unfloat
}

public struct WindowOpsReport: Equatable, Sendable {
    public var ok: Bool
    public var message: String
    public var focusedWindowID: UInt32?
    public var flush: WindowManagerFlushResult?
    public var viaDaemon: Bool
    public var errorCode: String?
    public var exitCode: Int32

    public init(
        ok: Bool,
        message: String,
        focusedWindowID: UInt32? = nil,
        flush: WindowManagerFlushResult? = nil,
        viaDaemon: Bool = false,
        errorCode: String? = nil,
        exitCode: Int32 = TilectlExitCode.failure
    ) {
        self.ok = ok
        self.message = message
        self.focusedWindowID = focusedWindowID
        self.flush = flush
        self.viaDaemon = viaDaemon
        self.errorCode = errorCode
        self.exitCode = ok ? TilectlExitCode.success : exitCode
    }
}

/// Window reorganisation — prefers daemon IPC when the Space is managed.
public enum WindowOpsService {
    /// Process-local manager for `--once` / unmanaged fallback.
    @MainActor
    private static let manager = WindowManager(dryRun: false)

    @MainActor
    @discardableResult
    public static func perform(
        _ action: WindowOpsAction,
        apply: Bool = true,
        allowOnce: Bool = false,
        target: WindowTarget? = nil
    ) -> WindowOpsReport {
        if ServiceController.status().running {
            if !apply {
                return WindowOpsReport(
                    ok: true,
                    message: "dry-run: would \(describe(action)) via daemon",
                    viaDaemon: true
                )
            }
            do {
                let response = try UnixSocketClient.request(
                    .windowOp(WindowOpIPC(action: action, target: target))
                )
                let code: Int32 = {
                    if response.ok { return TilectlExitCode.success }
                    if response.message.contains("not found") { return TilectlExitCode.target }
                    if response.message.contains("ambiguous") { return TilectlExitCode.target }
                    return TilectlExitCode.failure
                }()
                return WindowOpsReport(
                    ok: response.ok,
                    message: response.message,
                    viaDaemon: true,
                    exitCode: code
                )
            } catch {
                return WindowOpsReport(
                    ok: false,
                    message: "daemon unreachable: \(error)",
                    viaDaemon: true
                )
            }
        }

        if !allowOnce {
            return WindowOpsReport(
                ok: false,
                message: "daemon not running — space not managed (apply a dynamic layout first, or pass --once)"
            )
        }

        return performLocal(action, apply: apply)
    }

    @MainActor
    private static func performLocal(_ action: WindowOpsAction, apply: Bool) -> WindowOpsReport {
        guard AccessibilityTrust.report(prompt: false).trusted || !apply else {
            return WindowOpsReport(ok: false, message: "Accessibility not trusted")
        }

        let displays = DisplayDiscovery.discover()
        let windows = WindowDiscovery.discover()
        manager.reconcile(windowsReport: windows, displays: displays)

        let frontPID = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let eligible = windows.windows.filter {
            $0.eligibility == .eligible && ($0.onCurrentSpace == true || $0.onCurrentSpace == nil)
        }
        if let frontPID, let match = eligible.first(where: { $0.pid == frontPID }) {
            manager.focusedWindowID = match.id
        } else if manager.focusedWindowID == nil {
            manager.focusedWindowID = eligible.first?.id
        }

        let needsGeometryFlush: Bool
        let message: String
        var ok = true
        var focused = manager.focusedWindowID

        switch action {
        case .focus(let direction):
            if let id = manager.focus(direction: direction) {
                focused = id
                message = "focused \(direction.cliName) → \(id)"
            } else {
                ok = false
                message = "no window \(direction.cliName)"
            }
            needsGeometryFlush = false

        case .focusNext:
            if let id = manager.focusCycle(forward: true) {
                focused = id
                message = "focused next → \(id)"
            } else {
                ok = false
                message = "no next window"
            }
            needsGeometryFlush = false

        case .focusPrev:
            if let id = manager.focusCycle(forward: false) {
                focused = id
                message = "focused prev → \(id)"
            } else {
                ok = false
                message = "no prev window"
            }
            needsGeometryFlush = false

        case .swap(let direction):
            ok = manager.swap(direction: direction)
            message = ok ? "swapped \(direction.cliName)" : "swap failed"
            needsGeometryFlush = ok

        case .warp(let direction):
            ok = manager.warp(direction: direction)
            message = ok ? "warped \(direction.cliName)" : "warp failed"
            needsGeometryFlush = ok

        case .ratio(let ratio):
            ok = manager.adjustRatio(ratio)
            message = ok ? "ratio \(ratio)" : "ratio failed"
            needsGeometryFlush = ok

        case .zoom:
            ok = manager.toggleZoom()
            message = ok ? "zoom toggled" : "zoom failed"
            needsGeometryFlush = ok

        case .rotate(let degrees):
            ok = manager.rotate(degrees: degrees)
            message = ok ? "rotated \(degrees)" : "rotate failed"
            needsGeometryFlush = ok

        case .balance:
            ok = manager.balance()
            message = ok ? "balanced" : "balance failed"
            needsGeometryFlush = ok

        case .equalize:
            ok = manager.equalize()
            message = ok ? "equalized" : "equalize failed"
            needsGeometryFlush = ok

        case .mirrorVertical:
            ok = manager.mirror(axis: .vertical)
            message = ok ? "mirrored vertical" : "mirror failed"
            needsGeometryFlush = ok

        case .mirrorHorizontal:
            ok = manager.mirror(axis: .horizontal)
            message = ok ? "mirrored horizontal" : "mirror failed"
            needsGeometryFlush = ok

        case .main, .mainClear, .float, .unfloat:
            ok = false
            message = "\(describe(action)) requires daemon-managed Space"
            needsGeometryFlush = false
        }

        var flush: WindowManagerFlushResult?
        if needsGeometryFlush {
            flush = manager.flush(apply: apply)
            if apply, let flush, flush.failed > 0 {
                ok = false
            }
        }

        if let focused, let window = manager.windows[focused], apply {
            _ = WindowFocusApplicator.raise(windowID: focused, pid: window.pid)
        }

        return WindowOpsReport(
            ok: ok,
            message: "once: \(message)",
            focusedWindowID: focused,
            flush: flush,
            viaDaemon: false
        )
    }

    public static func describe(_ action: WindowOpsAction) -> String {
        WindowOpIPC(action: action).cliArgs.joined(separator: " ")
    }

    public static func parseAction(_ args: [String]) throws -> WindowOpsAction {
        guard let first = args.first else { throw TilectlParseError.missingCommand }
        let rest = Array(args.dropFirst())
        switch first {
        case "focus", "--focus":
            guard let token = rest.first else { throw TilectlParseError.invalidOptionValue("focus target") }
            switch token.lowercased() {
            case "next": return .focusNext
            case "prev", "previous": return .focusPrev
            default:
                guard let dir = YabaiDirection.parse(token) else {
                    throw TilectlParseError.invalidOptionValue("focus direction")
                }
                return .focus(dir)
            }
        case "swap", "--swap":
            guard let token = rest.first, let dir = YabaiDirection.parse(token) else {
                throw TilectlParseError.invalidOptionValue("swap direction")
            }
            return .swap(dir)
        case "warp", "--warp":
            guard let token = rest.first, let dir = YabaiDirection.parse(token) else {
                throw TilectlParseError.invalidOptionValue("warp direction")
            }
            return .warp(dir)
        case "ratio", "--ratio":
            guard let token = rest.first, let ratio = Double(token) else {
                throw TilectlParseError.invalidOptionValue("ratio")
            }
            return .ratio(ratio)
        case "zoom", "--zoom":
            return .zoom
        case "rotate", "--rotate":
            guard let token = rest.first, let degrees = Int(token) else {
                throw TilectlParseError.invalidOptionValue("rotate degrees")
            }
            return .rotate(degrees: degrees)
        case "balance", "--balance":
            return .balance
        case "equalize", "--equalize":
            return .equalize
        case "mirror", "--mirror":
            guard let token = rest.first?.lowercased() else {
                throw TilectlParseError.invalidOptionValue("mirror axis")
            }
            switch token {
            case "vertical", "x", "left-right": return .mirrorVertical
            case "horizontal", "y", "up-down": return .mirrorHorizontal
            default: throw TilectlParseError.invalidOptionValue("mirror axis")
            }
        case "main", "--main":
            let pinOnly = rest.contains("--pin-only")
            return .main(pinOnly: pinOnly)
        case "promote", "--promote":
            return .main(pinOnly: false)
        case "mainClear", "main-clear":
            return .mainClear
        case "float", "--float":
            return .float
        case "unfloat", "--unfloat":
            return .unfloat
        default:
            throw TilectlParseError.unknownCommand("window \(first)")
        }
    }
}
