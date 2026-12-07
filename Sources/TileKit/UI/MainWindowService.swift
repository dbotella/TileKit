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

/// Snapshot for the menu / selector: resolved primary + eligible candidates.
public struct MainWindowStatus: Equatable, Sendable {
    public var resolved: MainWindowPin.Resolved
    public var candidates: [WindowInfo]
    public var isManaged: Bool

    public init(
        resolved: MainWindowPin.Resolved,
        candidates: [WindowInfo],
        isManaged: Bool
    ) {
        self.resolved = resolved
        self.candidates = candidates
        self.isManaged = isManaged
    }

    public var window: WindowInfo? { resolved.window }

    public var sourceBadgeKey: L10nKey {
        switch resolved.source {
        case .pin: return .mainSourcePinned
        case .app: return .mainSourceApp
        case .frontmost: return .mainSourceFollowed
        case .zorder: return .mainSourceGuessed
        }
    }

    public var isGuessed: Bool { resolved.source == .zorder }
}

public enum MainWindowService {
    /// Resolve current Space primary without mutating.
    /// Pass `frontmostPID` from remembered pre-menu focus — never read live when TileKit owns focus.
    public static func resolve(
        spaceID: UInt64? = nil,
        frontmostPID: Int32? = nil
    ) -> MainWindowPin.Resolved {
        let spaces = SpaceDiscovery.discover()
        let sid = spaceID ?? SpaceDiscovery.currentSpaceIDs(from: spaces).first
        let windows = WindowDiscovery.discover(spaces: spaces).windows
        let front = frontmostPID ?? FrontmostPIDCapture.usable()
        guard let sid else {
            return MainWindowPin.Resolved(window: nil, source: .zorder, spaceID: nil)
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

    public static func status(
        spaceID: UInt64?,
        frontmostPID: Int32?,
        isManaged: Bool,
        windows: [WindowInfo]? = nil
    ) -> MainWindowStatus {
        let spaces = SpaceDiscovery.discover()
        let sid = spaceID ?? SpaceDiscovery.currentSpaceIDs(from: spaces).first
        let all = windows ?? WindowDiscovery.discover(spaces: spaces).windows
        let eligible: [WindowInfo]
        if let sid {
            eligible = all.filter {
                $0.eligibility == .eligible
                    && ($0.spaceIDs?.contains(sid) == true || $0.onCurrentSpace == true)
            }
        } else {
            eligible = all.filter { $0.eligibility == .eligible }
        }
        let resolved: MainWindowPin.Resolved
        if let sid {
            let cfg = SpaceConfigStore.loadOrEmpty().config(for: sid)
            resolved = MainWindowPin.resolve(
                pin: cfg?.mainPin,
                mainApp: cfg?.mainApp,
                windows: eligible,
                spaceID: sid,
                frontmostPID: frontmostPID,
                bundleIDForPID: ProcessBundleID.bundleID(for:)
            )
        } else {
            resolved = MainWindowPin.Resolved(window: eligible.first, source: .zorder, spaceID: nil)
        }
        return MainWindowStatus(resolved: resolved, candidates: eligible, isManaged: isManaged)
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
            case .frontmost: return "suivie"
            case .zorder: return "devinée"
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

    public static func truncatedTitle(_ title: String?, limit: Int = 28) -> String? {
        guard let title else { return nil }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.count <= limit { return trimmed }
        let idx = trimmed.index(trimmed.startIndex, offsetBy: max(0, limit - 1))
        return String(trimmed[..<idx]) + "…"
    }
}
