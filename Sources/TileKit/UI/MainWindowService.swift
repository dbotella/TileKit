import AppKit
import Foundation

public struct MainWindowReport: Equatable, Sendable, Codable {
    public var id: UInt32?
    public var app: String?
    public var bundleId: String?
    public var title: String?
    public var source: String
    public var spaceID: UInt64?

    public init(resolved: MainWindowPin.Resolved) {
        id = resolved.window?.id
        app = resolved.window?.ownerName
        title = resolved.window?.title
        source = resolved.source.rawValue
        spaceID = resolved.spaceID
        if let pid = resolved.window?.pid {
            bundleId = ProcessBundleID.bundleID(for: pid)
        } else {
            bundleId = nil
        }
    }
}

public enum MainWindowService {
    /// Resolve current Space primary without mutating (works offline via SpaceConfig + discovery).
    public static func resolve(spaceID: UInt64? = nil) -> MainWindowPin.Resolved {
        let spaces = SpaceDiscovery.discover()
        let sid = spaceID ?? SpaceDiscovery.currentSpaceIDs(from: spaces).first
        let windows = WindowDiscovery.discover(spaces: spaces).windows
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        guard let sid else {
            return MainWindowPin.Resolved(window: nil, source: .frontmost, spaceID: nil)
        }
        let cfg = SpaceConfigStore.loadOrEmpty().config(for: sid)
        return MainWindowPin.resolve(
            pin: cfg?.mainPin,
            mainApp: cfg?.mainApp,
            windows: windows,
            spaceID: sid,
            frontmostPID: front,
            bundleIDForPID: ProcessBundleID.bundleID(for:)
        )
    }

    public static func humanLine(_ resolved: MainWindowPin.Resolved) -> String {
        guard let window = resolved.window else {
            return "Principal : (aucune) · source \(resolved.source.rawValue)"
        }
        let title = window.title.map { " — \($0)" } ?? ""
        let pinLabel: String = {
            switch resolved.source {
            case .pin: return "épinglée"
            case .app: return "app"
            case .frontmost: return "premier plan"
            }
        }()
        return "Principal : \(window.ownerName)\(title) (id \(window.id), \(pinLabel))"
    }

    /// Compact line for the menu bar — no window id, no debug source noise.
    public static func menuLine(_ resolved: MainWindowPin.Resolved) -> String {
        guard let window = resolved.window else {
            return "Principal : —"
        }
        return "Principal : \(window.ownerName)"
    }
}
