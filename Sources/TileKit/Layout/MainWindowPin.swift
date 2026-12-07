import Foundation

/// Per-Space pin of a specific window as primary (0.18). Belongs to the Space, not the window.
public struct MainWindowPin: Codable, Equatable, Sendable {
    public var windowID: UInt32?
    public var bundleId: String?
    public var app: String?
    public var title: String?
    public var pinnedAt: Date?

    public init(
        windowID: UInt32? = nil,
        bundleId: String? = nil,
        app: String? = nil,
        title: String? = nil,
        pinnedAt: Date? = Date()
    ) {
        self.windowID = windowID
        self.bundleId = Self.norm(bundleId)
        self.app = Self.norm(app)
        self.title = title
        self.pinnedAt = pinnedAt
    }

    public static func from(window: WindowInfo, bundleId: String?) -> MainWindowPin {
        MainWindowPin(
            windowID: window.id,
            bundleId: bundleId,
            app: window.ownerName,
            title: window.title,
            pinnedAt: Date()
        )
    }

    public enum Source: String, Codable, Sendable, Equatable {
        case pin
        case app
        case frontmost
        /// No pin / mainApp / usable frontmost — first eligible in discovery order (front→back).
        case zorder
    }

    public struct Resolved: Equatable, Sendable {
        public var window: WindowInfo?
        public var source: Source
        public var spaceID: UInt64?

        public init(window: WindowInfo?, source: Source, spaceID: UInt64? = nil) {
            self.window = window
            self.source = source
            self.spaceID = spaceID
        }
    }

    /// Resolve pin → live window on `spaceID`. Title is last resort among same-app candidates.
    public static func resolve(
        pin: MainWindowPin?,
        mainApp: String?,
        windows: [WindowInfo],
        spaceID: UInt64,
        frontmostPID: Int32?,
        bundleIDForPID: (Int32) -> String?
    ) -> Resolved {
        let eligible = windows.filter {
            $0.eligibility == .eligible
                && ($0.spaceIDs?.contains(spaceID) == true || $0.onCurrentSpace == true)
        }

        if let pin {
            if let id = pin.windowID, let match = eligible.first(where: { $0.id == id }) {
                return Resolved(window: match, source: .pin, spaceID: spaceID)
            }

            let byBundle: [WindowInfo] = {
                guard let bid = Self.norm(pin.bundleId) else { return [] }
                return eligible.filter { bundleIDForPID($0.pid).map { Self.norm($0) == bid } ?? false }
            }()
            let byApp: [WindowInfo] = {
                guard let app = Self.norm(pin.app) else { return [] }
                return eligible.filter { MainWindowOrdering.matches(owner: $0.ownerName, preference: app) }
            }()
            let pool = !byBundle.isEmpty ? byBundle : byApp
            if let picked = pickPreferred(pool, frontmostPID: frontmostPID, titleHint: pin.title) {
                return Resolved(window: picked, source: .pin, spaceID: spaceID)
            }
        }

        if let mainApp = Self.norm(mainApp) {
            let pool = eligible.filter { MainWindowOrdering.matches(owner: $0.ownerName, preference: mainApp) }
            if let picked = pickPreferred(pool, frontmostPID: frontmostPID, titleHint: nil) {
                return Resolved(window: picked, source: .app, spaceID: spaceID)
            }
        }

        if let pid = frontmostPID,
           !FrontmostPIDCapture.isTileKitPID(pid),
           let match = eligible.first(where: { $0.pid == pid })
        {
            return Resolved(window: match, source: .frontmost, spaceID: spaceID)
        }
        // Discovery order is front→back; first eligible is the topmost on-screen window.
        return Resolved(window: eligible.first, source: .zorder, spaceID: spaceID)
    }

    private static func pickPreferred(
        _ pool: [WindowInfo],
        frontmostPID: Int32?,
        titleHint: String?
    ) -> WindowInfo? {
        guard !pool.isEmpty else { return nil }
        if let pid = frontmostPID,
           !FrontmostPIDCapture.isTileKitPID(pid),
           let match = pool.first(where: { $0.pid == pid })
        {
            return match
        }
        if let hint = titleHint?.trimmingCharacters(in: .whitespacesAndNewlines), !hint.isEmpty {
            if let exact = pool.first(where: { ($0.title ?? "") == hint }) {
                return exact
            }
            if let partial = pool.first(where: {
                ($0.title ?? "").localizedCaseInsensitiveContains(hint)
            }) {
                return partial
            }
        }
        return pool.first
    }

    private static func norm(_ value: String?) -> String? {
        guard let value else { return nil }
        let t = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}
