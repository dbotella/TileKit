import Foundation

/// Subset of yabai `struct rule` — match + manage/float/layer effects.
public struct WindowRule: Equatable, Sendable, Codable, Identifiable {
    public var id: String
    public var label: String?
    public var appRegex: String?
    public var titleRegex: String?
    public var role: String?
    public var subrole: String?
    public var manage: Bool?
    public var sticky: Bool?
    public var layer: Int?
    public var opacity: Double?
    public var spaceIndex: Int?
    public var displayIndex: Int?
    public var enabled: Bool

    public init(
        id: String = UUID().uuidString,
        label: String? = nil,
        appRegex: String? = nil,
        titleRegex: String? = nil,
        role: String? = nil,
        subrole: String? = nil,
        manage: Bool? = nil,
        sticky: Bool? = nil,
        layer: Int? = nil,
        opacity: Double? = nil,
        spaceIndex: Int? = nil,
        displayIndex: Int? = nil,
        enabled: Bool = true
    ) {
        self.id = id
        self.label = label
        self.appRegex = appRegex
        self.titleRegex = titleRegex
        self.role = role
        self.subrole = subrole
        self.manage = manage
        self.sticky = sticky
        self.layer = layer
        self.opacity = opacity
        self.spaceIndex = spaceIndex
        self.displayIndex = displayIndex
        self.enabled = enabled
    }
}

public struct RuleMatchContext: Equatable, Sendable {
    public var appName: String
    public var windowTitle: String
    public var role: String?
    public var subrole: String?

    public init(appName: String, windowTitle: String, role: String? = nil, subrole: String? = nil) {
        self.appName = appName
        self.windowTitle = windowTitle
        self.role = role
        self.subrole = subrole
    }
}

public final class RuleEngine: @unchecked Sendable {
    public private(set) var rules: [WindowRule] = []

    public init(rules: [WindowRule] = []) {
        self.rules = rules
    }

    public func add(_ rule: WindowRule) {
        rules.append(rule)
    }

    public func remove(id: String) {
        rules.removeAll { $0.id == id }
    }

    public func matchingRules(for context: RuleMatchContext) -> [WindowRule] {
        rules.filter { rule in
            guard rule.enabled else { return false }
            if let app = rule.appRegex, !Self.matches(app, against: context.appName) { return false }
            if let title = rule.titleRegex, !Self.matches(title, against: context.windowTitle) { return false }
            if let role = rule.role, role != context.role { return false }
            if let subrole = rule.subrole, subrole != context.subrole { return false }
            return true
        }
    }

    /// First matching rule that sets `manage` wins for manageability.
    public func shouldManage(context: RuleMatchContext, defaultManage: Bool = true) -> Bool {
        for rule in matchingRules(for: context) {
            if let manage = rule.manage { return manage }
        }
        return defaultManage
    }

    private static func matches(_ pattern: String, against value: String) -> Bool {
        if pattern.hasPrefix("^") || pattern.contains(".*") || pattern.contains("[") {
            return value.range(of: pattern, options: .regularExpression) != nil
        }
        return value.localizedCaseInsensitiveContains(pattern)
    }
}
