import AppKit
import Foundation

/// Wire format for daemon `windowOp` (0.17.1 / 0.18).
public struct WindowOpIPC: Codable, Equatable, Sendable {
    public var op: String
    public var direction: String?
    public var degrees: Int?
    public var ratio: Double?
    public var spaceID: UInt64?
    public var pinOnly: Bool?
    public var target: WindowTarget?

    public init(
        op: String,
        direction: String? = nil,
        degrees: Int? = nil,
        ratio: Double? = nil,
        spaceID: UInt64? = nil,
        pinOnly: Bool? = nil,
        target: WindowTarget? = nil
    ) {
        self.op = op
        self.direction = direction
        self.degrees = degrees
        self.ratio = ratio
        self.spaceID = spaceID
        self.pinOnly = pinOnly
        self.target = target
    }

    public init(action: WindowOpsAction, spaceID: UInt64? = nil, target: WindowTarget? = nil) {
        self.spaceID = spaceID
        self.target = target
        switch action {
        case .focus(let dir):
            op = "focus"; direction = dir.cliName
        case .focusNext:
            op = "focus"; direction = "next"
        case .focusPrev:
            op = "focus"; direction = "prev"
        case .swap(let dir):
            op = "swap"; direction = dir.cliName
        case .warp(let dir):
            op = "warp"; direction = dir.cliName
        case .ratio(let value):
            op = "ratio"; ratio = value
        case .zoom:
            op = "zoom"
        case .rotate(let deg):
            op = "rotate"; degrees = deg
        case .balance:
            op = "balance"
        case .equalize:
            op = "equalize"
        case .mirrorVertical:
            op = "mirror"; direction = "vertical"
        case .mirrorHorizontal:
            op = "mirror"; direction = "horizontal"
        case .main(let pinOnly):
            op = "main"; self.pinOnly = pinOnly
        case .mainClear:
            op = "mainClear"
        case .float:
            op = "float"
        case .unfloat:
            op = "unfloat"
        }
    }

    public func toAction() throws -> WindowOpsAction {
        try WindowOpsService.parseAction(cliArgs)
    }

    public var cliArgs: [String] {
        var args = [op]
        if let direction { args.append(direction) }
        if let degrees { args.append(String(degrees)) }
        if let ratio { args.append(String(ratio)) }
        if pinOnly == true { args.append("--pin-only") }
        return args
    }
}

public struct WindowOpResult: Equatable, Sendable {
    public var ok: Bool
    public var message: String
    public var focusedWindowID: UInt32?
    public var applied: Int
    public var failed: Int
    public var spaceID: UInt64?
    public var errorCode: String?

    public init(
        ok: Bool,
        message: String,
        focusedWindowID: UInt32? = nil,
        applied: Int = 0,
        failed: Int = 0,
        spaceID: UInt64? = nil,
        errorCode: String? = nil
    ) {
        self.ok = ok
        self.message = message
        self.focusedWindowID = focusedWindowID
        self.applied = applied
        self.failed = failed
        self.spaceID = spaceID
        self.errorCode = errorCode
    }
}

public enum ProcessBundleID {
    public static func bundleID(for pid: Int32) -> String? {
        NSRunningApplication(processIdentifier: pid)?.bundleIdentifier
    }
}
