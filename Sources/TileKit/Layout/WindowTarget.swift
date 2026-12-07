import Foundation

public enum WindowTargetError: Error, Equatable, Sendable {
    case notFound
    case ambiguous
}

/// CLI / IPC window selector (0.18).
public struct WindowTarget: Equatable, Sendable, Codable {
    public var id: UInt32?
    public var app: String?
    public var bundleId: String?
    public var title: String?
    public var strict: Bool

    public init(
        id: UInt32? = nil,
        app: String? = nil,
        bundleId: String? = nil,
        title: String? = nil,
        strict: Bool = false
    ) {
        self.id = id
        self.app = app
        self.bundleId = bundleId
        self.title = title
        self.strict = strict
    }

    public var isEmpty: Bool {
        id == nil && Self.norm(app) == nil && Self.norm(bundleId) == nil && Self.norm(title) == nil
    }

    /// Resolve to a single window id. `--app` may be an owner name or a bundle id.
    public static func resolve(
        _ target: WindowTarget,
        windows: [WindowInfo],
        frontmostPID: Int32?,
        bundleIDForPID: (Int32) -> String?
    ) throws -> UInt32 {
        let eligible = windows.filter { $0.eligibility == .eligible }
        if let id = target.id {
            guard eligible.contains(where: { $0.id == id }) else { throw WindowTargetError.notFound }
            return id
        }

        var candidates = eligible
        if let appOrBundle = norm(target.app) ?? norm(target.bundleId) {
            candidates = candidates.filter { window in
                MainWindowOrdering.matches(owner: window.ownerName, preference: appOrBundle)
                    || (bundleIDForPID(window.pid).map {
                        $0.localizedCaseInsensitiveCompare(appOrBundle) == .orderedSame
                    } ?? false)
            }
        }
        if let title = norm(target.title) {
            candidates = candidates.filter {
                ($0.title ?? "").localizedCaseInsensitiveContains(title)
            }
        }

        guard !candidates.isEmpty else { throw WindowTargetError.notFound }

        if target.strict, candidates.count > 1 {
            // Still ambiguous after filters — unless frontmost uniquely picks one and no title filter?
            // Spec: with --strict, error if several remain.
            throw WindowTargetError.ambiguous
        }

        if let pid = frontmostPID,
           !FrontmostPIDCapture.isTileKitPID(pid),
           let match = candidates.first(where: { $0.pid == pid })
        {
            return match.id
        }
        // Discovery order = front→back; do not prefer oldest CGWindowID.
        return candidates[0].id
    }

    private static func norm(_ value: String?) -> String? {
        guard let value else { return nil }
        let t = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}
