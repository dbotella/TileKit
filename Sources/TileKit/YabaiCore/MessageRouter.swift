import Foundation

/// yabai-compatible message surface for in-process / CLI use.
public enum YabaiMessage: Equatable, Sendable {
    case queryWindows
    case querySpaces
    case queryDisplays
    case config(key: String, value: String?)
    case spaceLayout(SpaceLayoutMode)
    case windowFocus(YabaiDirection)
    case windowSwap(YabaiDirection)
    case windowWarp(YabaiDirection)
    case windowRatio(Double)
    case windowZoom
    case ruleAdd(WindowRule)
    case ruleRemove(id: String)
    case signalAdd(YabaiSignal)
    case signalRemove(id: String)
}

public struct YabaiMessageResult: Equatable, Sendable {
    public var ok: Bool
    public var message: String
    public var payloadJSON: String?

    public init(ok: Bool, message: String, payloadJSON: String? = nil) {
        self.ok = ok
        self.message = message
        self.payloadJSON = payloadJSON
    }
}

public enum MessageRouter {
    public static func parse(_ arguments: [String]) throws -> YabaiMessage {
        guard let domain = arguments.first else {
            throw TilectlParseError.missingCommand
        }
        let rest = Array(arguments.dropFirst())

        switch domain {
        case "query":
            return try parseQuery(rest)
        case "config":
            return try parseConfig(rest)
        case "space":
            return try parseSpace(rest)
        case "window":
            return try parseWindow(rest)
        case "rule":
            return try parseRule(rest)
        case "signal":
            return try parseSignal(rest)
        default:
            throw TilectlParseError.unknownCommand(domain)
        }
    }

    @MainActor
    public static func dispatch(_ message: YabaiMessage, runtime: WindowManager) -> YabaiMessageResult {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]

        switch message {
        case .queryWindows:
            let list = Array(runtime.windows.values).sorted { $0.id < $1.id }
            let data = (try? encoder.encode(list)).flatMap { String(data: $0, encoding: .utf8) }
            return YabaiMessageResult(ok: true, message: "windows \(list.count)", payloadJSON: data)

        case .querySpaces:
            let spaces = runtime.spaceManager.allViews().map {
                SpaceQueryDTO(
                    id: $0.spaceID,
                    layout: $0.layout.rawValue,
                    windowCount: $0.session.windowCount,
                    gap: $0.gap
                )
            }
            let data = (try? encoder.encode(spaces)).flatMap { String(data: $0, encoding: .utf8) }
            return YabaiMessageResult(ok: true, message: "spaces \(spaces.count)", payloadJSON: data)

        case .queryDisplays:
            let displays = DisplayDiscovery.discover()
            let data = (try? encoder.encode(displays)).flatMap { String(data: $0, encoding: .utf8) }
            return YabaiMessageResult(ok: true, message: "displays \(displays.count)", payloadJSON: data)

        case .config(let key, let value):
            return applyConfig(key: key, value: value, runtime: runtime)

        case .spaceLayout(let mode):
            for view in runtime.spaceManager.allViews() {
                view.layout = mode
            }
            runtime.spaceManager.defaultLayout = mode
            return YabaiMessageResult(ok: true, message: "layout=\(mode.rawValue)")

        case .windowFocus(let direction):
            if let id = runtime.focus(direction: direction) {
                return YabaiMessageResult(ok: true, message: "focused \(id)")
            }
            return YabaiMessageResult(ok: false, message: "no window in direction \(direction.cliName)")

        case .windowSwap(let direction):
            let ok = runtime.swap(direction: direction)
            return YabaiMessageResult(ok: ok, message: ok ? "swapped \(direction.cliName)" : "swap failed")

        case .windowWarp(let direction):
            // Warp = swap + keep focus on moved window identity (same as swap for leaf lists).
            let ok = runtime.swap(direction: direction)
            return YabaiMessageResult(ok: ok, message: ok ? "warped \(direction.cliName)" : "warp failed")

        case .windowRatio(let ratio):
            guard let focused = runtime.focusedWindowID,
                  let spaceID = runtime.windows[focused]?.spaceID,
                  let view = runtime.spaceManager.view(for: spaceID)
            else {
                return YabaiMessageResult(ok: false, message: "no focused window")
            }
            let delta = ratio - 0.5
            let ok = view.session.adjustFence(windowID: focused, direction: .east, delta: delta)
                || view.session.adjustFence(windowID: focused, direction: .south, delta: delta)
            return YabaiMessageResult(ok: ok, message: ok ? "ratio \(ratio)" : "ratio adjust failed")

        case .windowZoom:
            guard let focused = runtime.focusedWindowID,
                  let spaceID = runtime.windows[focused]?.spaceID,
                  let view = runtime.spaceManager.view(for: spaceID)
            else {
                return YabaiMessageResult(ok: false, message: "no focused window")
            }
            if view.session.zoomedWindowID == focused {
                _ = view.session.zoom(nil)
                return YabaiMessageResult(ok: true, message: "unzoom \(focused)")
            }
            _ = view.session.zoom(focused)
            return YabaiMessageResult(ok: true, message: "zoom \(focused)")

        case .ruleAdd(let rule):
            runtime.rules.add(rule)
            return YabaiMessageResult(ok: true, message: "rule added \(rule.id)")

        case .ruleRemove(let id):
            runtime.rules.remove(id: id)
            return YabaiMessageResult(ok: true, message: "rule removed \(id)")

        case .signalAdd(let signal):
            runtime.signals.add(signal)
            return YabaiMessageResult(ok: true, message: "signal added \(signal.id)")

        case .signalRemove(let id):
            runtime.signals.remove(id: id)
            return YabaiMessageResult(ok: true, message: "signal removed \(id)")
        }
    }

    // MARK: - Parse helpers

    private static func parseQuery(_ args: [String]) throws -> YabaiMessage {
        guard let first = args.first else { throw TilectlParseError.missingCommand }
        switch first {
        case "--windows", "windows": return .queryWindows
        case "--spaces", "spaces": return .querySpaces
        case "--displays", "displays": return .queryDisplays
        default: throw TilectlParseError.unknownCommand("query \(first)")
        }
    }

    private static func parseConfig(_ args: [String]) throws -> YabaiMessage {
        guard let key = args.first else { throw TilectlParseError.invalidOptionValue("config key") }
        let value = args.count > 1 ? args[1] : nil
        return .config(key: key, value: value)
    }

    private static func parseSpace(_ args: [String]) throws -> YabaiMessage {
        var layout: SpaceLayoutMode?
        var i = 0
        while i < args.count {
            let arg = args[i]
            if arg == "--layout" || arg == "layout" {
                i += 1
                guard i < args.count, let mode = SpaceLayoutMode(rawValue: args[i]) else {
                    throw TilectlParseError.invalidOptionValue("layout")
                }
                layout = mode
            } else if let mode = SpaceLayoutMode(rawValue: arg) {
                layout = mode
            } else {
                throw TilectlParseError.unexpectedArgument(arg)
            }
            i += 1
        }
        guard let layout else { throw TilectlParseError.missingLayoutKind }
        return .spaceLayout(layout)
    }

    private static func parseWindow(_ args: [String]) throws -> YabaiMessage {
        guard let action = args.first else { throw TilectlParseError.missingCommand }
        let rest = Array(args.dropFirst())
        switch action {
        case "--focus", "focus":
            guard let token = rest.first, let dir = YabaiDirection.parse(token) else {
                throw TilectlParseError.invalidOptionValue("focus direction")
            }
            return .windowFocus(dir)
        case "--swap", "swap":
            guard let token = rest.first, let dir = YabaiDirection.parse(token) else {
                throw TilectlParseError.invalidOptionValue("swap direction")
            }
            return .windowSwap(dir)
        case "--warp", "warp":
            guard let token = rest.first, let dir = YabaiDirection.parse(token) else {
                throw TilectlParseError.invalidOptionValue("warp direction")
            }
            return .windowWarp(dir)
        case "--ratio", "ratio":
            guard let token = rest.first, let ratio = Double(token) else {
                throw TilectlParseError.invalidOptionValue("ratio")
            }
            return .windowRatio(ratio)
        case "--toggle", "toggle":
            guard rest.first == "zoom" || rest.first == "zoom-fullscreen" else {
                throw TilectlParseError.invalidOptionValue("toggle")
            }
            return .windowZoom
        default:
            throw TilectlParseError.unknownCommand("window \(action)")
        }
    }

    private static func parseRule(_ args: [String]) throws -> YabaiMessage {
        guard let action = args.first else { throw TilectlParseError.missingCommand }
        switch action {
        case "--add", "add":
            var app: String?
            var title: String?
            var manage: Bool?
            var label: String?
            var i = 1
            while i < args.count {
                let token = args[i]
                if token.hasPrefix("app=") {
                    app = String(token.dropFirst(4))
                } else if token.hasPrefix("title=") {
                    title = String(token.dropFirst(6))
                } else if token.hasPrefix("label=") {
                    label = String(token.dropFirst(6))
                } else if token == "manage=on" {
                    manage = true
                } else if token == "manage=off" {
                    manage = false
                } else {
                    throw TilectlParseError.unexpectedArgument(token)
                }
                i += 1
            }
            return .ruleAdd(WindowRule(label: label, appRegex: app, titleRegex: title, manage: manage))
        case "--remove", "remove":
            guard args.count > 1 else { throw TilectlParseError.invalidOptionValue("rule id") }
            return .ruleRemove(id: args[1])
        default:
            throw TilectlParseError.unknownCommand("rule \(action)")
        }
    }

    private static func parseSignal(_ args: [String]) throws -> YabaiMessage {
        guard let action = args.first else { throw TilectlParseError.missingCommand }
        switch action {
        case "--add", "add":
            var label: YabaiSignalLabel?
            var actionCmd: String?
            var i = 1
            while i < args.count {
                let s = args[i]
                if s.hasPrefix("event=") {
                    label = YabaiSignalLabel(rawValue: String(s.dropFirst(6)))
                } else if s.hasPrefix("action=") {
                    actionCmd = String(s.dropFirst(7))
                } else {
                    throw TilectlParseError.unexpectedArgument(s)
                }
                i += 1
            }
            guard let label, let actionCmd else {
                throw TilectlParseError.invalidOptionValue("signal event/action")
            }
            return .signalAdd(YabaiSignal(label: label, action: actionCmd))
        case "--remove", "remove":
            guard args.count > 1 else { throw TilectlParseError.invalidOptionValue("signal id") }
            return .signalRemove(id: args[1])
        default:
            throw TilectlParseError.unknownCommand("signal \(action)")
        }
    }

    private static func applyConfig(key: String, value: String?, runtime: WindowManager) -> YabaiMessageResult {
        let sm = runtime.spaceManager
        switch key {
        case "layout":
            guard let value, let mode = SpaceLayoutMode(rawValue: value) else {
                return YabaiMessageResult(ok: true, message: sm.defaultLayout.rawValue)
            }
            sm.defaultLayout = mode
            sm.applyDefaultsToAll()
            return YabaiMessageResult(ok: true, message: mode.rawValue)
        case "window_gap":
            if let value, let gap = Double(value) {
                sm.defaultGap = gap
                sm.applyDefaultsToAll()
                return YabaiMessageResult(ok: true, message: "\(gap)")
            }
            return YabaiMessageResult(ok: true, message: "\(sm.defaultGap)")
        case "split_ratio":
            if let value, let ratio = Double(value) {
                sm.defaultSplitRatio = min(0.9, max(0.1, ratio))
                sm.applyDefaultsToAll()
                return YabaiMessageResult(ok: true, message: "\(sm.defaultSplitRatio)")
            }
            return YabaiMessageResult(ok: true, message: "\(sm.defaultSplitRatio)")
        case "auto_balance":
            if let value {
                sm.defaultAutoBalance = value == "on" || value == "true" || value == "1"
                sm.applyDefaultsToAll()
            }
            return YabaiMessageResult(ok: true, message: sm.defaultAutoBalance ? "on" : "off")
        case "top_padding", "bottom_padding", "left_padding", "right_padding":
            if let value, let pad = Double(value) {
                switch key {
                case "top_padding": sm.defaultPaddingTop = pad
                case "bottom_padding": sm.defaultPaddingBottom = pad
                case "left_padding": sm.defaultPaddingLeft = pad
                case "right_padding": sm.defaultPaddingRight = pad
                default: break
                }
                sm.applyDefaultsToAll()
                return YabaiMessageResult(ok: true, message: "\(pad)")
            }
            let current: Double = {
                switch key {
                case "top_padding": return sm.defaultPaddingTop
                case "bottom_padding": return sm.defaultPaddingBottom
                case "left_padding": return sm.defaultPaddingLeft
                default: return sm.defaultPaddingRight
                }
            }()
            return YabaiMessageResult(ok: true, message: "\(current)")
        default:
            return YabaiMessageResult(ok: false, message: "unknown config key \(key)")
        }
    }
}

private struct SpaceQueryDTO: Codable, Equatable {
    var id: UInt64
    var layout: String
    var windowCount: Int
    var gap: Double
}
