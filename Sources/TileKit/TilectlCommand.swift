public enum TilectlParseError: Error, Equatable, Sendable {
    case missingCommand
    case unknownCommand(String)
    case unexpectedArgument(String)
    case missingLayoutKind
    case unknownLayoutKind(String)
    case invalidOptionValue(String)
    case missingOnceFlag
    case conflictingApplyMode
    case missingProfileName
    case unknownProfileSubcommand(String)
    case unknownServiceSubcommand(String)
}

public struct PreviewOptions: Equatable, Sendable {
    public var kind: LayoutKind
    public var json: Bool
    public var ratio: Double?
    public var gap: Double?
    public var mainApp: String?

    public init(
        kind: LayoutKind,
        json: Bool = false,
        ratio: Double? = nil,
        gap: Double? = nil,
        mainApp: String? = nil
    ) {
        self.kind = kind
        self.json = json
        self.ratio = ratio
        self.gap = gap
        self.mainApp = mainApp
    }

    public var layoutConfig: LayoutConfig {
        LayoutConfig(
            gap: gap ?? 0,
            padding: .zero,
            mainRatio: ratio ?? 0.6
        )
    }
}

public struct ApplyOptions: Equatable, Sendable {
    public var kind: LayoutKind
    public var once: Bool
    public var dynamic: Bool
    public var json: Bool
    public var ratio: Double?
    public var gap: Double?
    public var mainApp: String?

    public init(
        kind: LayoutKind,
        once: Bool,
        dynamic: Bool = false,
        json: Bool = false,
        ratio: Double? = nil,
        gap: Double? = nil,
        mainApp: String? = nil
    ) {
        self.kind = kind
        self.once = once
        self.dynamic = dynamic
        self.json = json
        self.ratio = ratio
        self.gap = gap
        self.mainApp = mainApp
    }

    public var layoutConfig: LayoutConfig {
        LayoutConfig(gap: gap ?? 0, padding: .zero, mainRatio: ratio ?? 0.6)
    }
}

public enum ServiceSubcommand: Equatable, Sendable {
    case start
    case stop
    case status(json: Bool)
    case restart
}

public enum TilectlCommand: Equatable, Sendable {
    case help
    case version(json: Bool)
    case doctor(json: Bool)
    case displays(json: Bool)
    case spaces(json: Bool)
    case windows(json: Bool)
    case status(json: Bool)
    case layouts(json: Bool)
    case preview(PreviewOptions)
    case apply(ApplyOptions)
    case undo(json: Bool, list: Bool, id: String?)
    case profiles(json: Bool)
    case profileShow(name: String, json: Bool)
    case profileApply(name: String, json: Bool)
    /// yabai-compatible domains: query / config / space / rule / signal
    case yabai(YabaiMessage, json: Bool)
    /// Live BSP reorganisation (focus / swap / rotate / …) — prefers daemon IPC.
    case windowOp(WindowOpsAction, json: Bool, apply: Bool, once: Bool, target: WindowTarget)
    case main(json: Bool, clear: Bool)
    case reconcile(json: Bool, apply: Bool)
    case service(ServiceSubcommand)
    case off(json: Bool, all: Bool)

    public static func parse(_ arguments: [String]) throws -> TilectlCommand {
        var args = arguments
        guard let first = args.first else {
            throw TilectlParseError.missingCommand
        }

        if first == "--help" || first == "-h" {
            return .help
        }

        let name = first
        args.removeFirst()

        switch name {
        case "help":
            return .help
        case "preview":
            return try parsePreview(args)
        case "apply":
            return try parseApply(args)
        case "undo":
            return try parseUndo(args)
        case "profiles":
            return try parseProfiles(args)
        case "profile":
            return try parseProfile(args)
        case "window":
            return try parseWindowOp(args)
        case "main":
            return try parseMain(args)
        case "query", "config", "space", "rule", "signal":
            var json = false
            var messageArgs = [name]
            for arg in args {
                if arg == "--json" {
                    json = true
                } else {
                    messageArgs.append(arg)
                }
            }
            return .yabai(try MessageRouter.parse(messageArgs), json: json)
        case "reconcile":
            return try parseReconcile(args)
        case "service":
            return try parseService(args)
        case "off":
            return try parseOff(args)
        default:
            break
        }

        var json = false
        var remaining: [String] = []
        for arg in args {
            switch arg {
            case "--json":
                json = true
            case "--help", "-h":
                return .help
            default:
                remaining.append(arg)
            }
        }

        guard remaining.isEmpty else {
            throw TilectlParseError.unexpectedArgument(remaining[0])
        }

        switch name {
        case "version":
            return .version(json: json)
        case "doctor":
            return .doctor(json: json)
        case "displays":
            return .displays(json: json)
        case "spaces":
            return .spaces(json: json)
        case "windows":
            return .windows(json: json)
        case "status":
            return .status(json: json)
        case "layouts":
            return .layouts(json: json)
        default:
            throw TilectlParseError.unknownCommand(name)
        }
    }

    private static func parseProfiles(_ args: [String]) throws -> TilectlCommand {
        var json = false
        for arg in args {
            switch arg {
            case "--json":
                json = true
            case "--help", "-h":
                return .help
            default:
                throw TilectlParseError.unexpectedArgument(arg)
            }
        }
        return .profiles(json: json)
    }

    private static func parseProfile(_ args: [String]) throws -> TilectlCommand {
        guard let action = args.first else {
            throw TilectlParseError.unknownProfileSubcommand("(missing)")
        }
        var rest = Array(args.dropFirst())
        var json = false
        if let idx = rest.firstIndex(of: "--json") {
            json = true
            rest.remove(at: idx)
        }
        switch action {
        case "list":
            guard rest.isEmpty else { throw TilectlParseError.unexpectedArgument(rest[0]) }
            return .profiles(json: json)
        case "show":
            guard let name = rest.first else { throw TilectlParseError.missingProfileName }
            rest.removeFirst()
            guard rest.isEmpty else { throw TilectlParseError.unexpectedArgument(rest[0]) }
            return .profileShow(name: name, json: json)
        case "apply":
            guard let name = rest.first else { throw TilectlParseError.missingProfileName }
            rest.removeFirst()
            guard rest.isEmpty else { throw TilectlParseError.unexpectedArgument(rest[0]) }
            return .profileApply(name: name, json: json)
        case "--help", "-h":
            return .help
        default:
            throw TilectlParseError.unknownProfileSubcommand(action)
        }
    }

    private static func parsePreview(_ args: [String]) throws -> TilectlCommand {
        let parsed = try parseLayoutInvocation(args, requireOnce: false)
        return .preview(
            PreviewOptions(
                kind: parsed.kind,
                json: parsed.json,
                ratio: parsed.ratio,
                gap: parsed.gap,
                mainApp: parsed.mainApp
            )
        )
    }

    private static func parseApply(_ args: [String]) throws -> TilectlCommand {
        let parsed = try parseLayoutInvocation(args, requireOnce: true)
        return .apply(
            ApplyOptions(
                kind: parsed.kind,
                once: parsed.once,
                dynamic: parsed.dynamic,
                json: parsed.json,
                ratio: parsed.ratio,
                gap: parsed.gap,
                mainApp: parsed.mainApp
            )
        )
    }

    private static func parseUndo(_ args: [String]) throws -> TilectlCommand {
        var json = false
        var list = false
        var id: String?
        var index = 0
        while index < args.count {
            let arg = args[index]
            switch arg {
            case "--json":
                json = true
            case "--list":
                list = true
            case "--id":
                index += 1
                guard index < args.count else {
                    throw TilectlParseError.invalidOptionValue("--id")
                }
                id = args[index]
            case "--help", "-h":
                return .help
            default:
                if arg.hasPrefix("--id=") {
                    id = String(arg.dropFirst("--id=".count))
                } else {
                    throw TilectlParseError.unexpectedArgument(arg)
                }
            }
            index += 1
        }
        return .undo(json: json, list: list, id: id)
    }

    private static func parseReconcile(_ args: [String]) throws -> TilectlCommand {
        var json = false
        var apply = false
        for arg in args {
            switch arg {
            case "--json":
                json = true
            case "--apply":
                apply = true
            case "--help", "-h":
                return .help
            default:
                throw TilectlParseError.unexpectedArgument(arg)
            }
        }
        return .reconcile(json: json, apply: apply)
    }

    private static func parseService(_ args: [String]) throws -> TilectlCommand {
        guard let action = args.first else {
            throw TilectlParseError.unknownServiceSubcommand("(missing)")
        }
        var rest = Array(args.dropFirst())
        var json = false
        if let idx = rest.firstIndex(of: "--json") {
            json = true
            rest.remove(at: idx)
        }
        guard rest.isEmpty || action == "status" else {
            throw TilectlParseError.unexpectedArgument(rest[0])
        }
        switch action {
        case "start":
            return .service(.start)
        case "stop":
            return .service(.stop)
        case "restart":
            return .service(.restart)
        case "status":
            return .service(.status(json: json))
        case "--help", "-h":
            return .help
        default:
            throw TilectlParseError.unknownServiceSubcommand(action)
        }
    }

    private static func parseOff(_ args: [String]) throws -> TilectlCommand {
        var json = false
        var all = false
        for arg in args {
            switch arg {
            case "--json":
                json = true
            case "--all":
                all = true
            case "--help", "-h":
                return .help
            default:
                throw TilectlParseError.unexpectedArgument(arg)
            }
        }
        return .off(json: json, all: all)
    }

    private struct LayoutInvocation {
        var kind: LayoutKind
        var json: Bool
        var once: Bool
        var dynamic: Bool
        var ratio: Double?
        var gap: Double?
        var mainApp: String?
    }

    private static func parseLayoutInvocation(_ args: [String], requireOnce: Bool) throws -> LayoutInvocation {
        var args = args
        guard let kindToken = args.first else {
            throw TilectlParseError.missingLayoutKind
        }
        args.removeFirst()

        guard let kind = LayoutKind(rawValue: kindToken) else {
            throw TilectlParseError.unknownLayoutKind(kindToken)
        }

        var json = false
        var once = false
        var dynamic = false
        var ratio: Double?
        var gap: Double?
        var mainApp: String?
        var index = 0
        while index < args.count {
            let arg = args[index]
            switch arg {
            case "--json":
                json = true
                index += 1
            case "--once":
                once = true
                index += 1
            case "--dynamic":
                dynamic = true
                index += 1
            case "--help", "-h":
                throw TilectlParseError.unexpectedArgument(arg)
            case "--ratio":
                index += 1
                guard index < args.count, let value = Double(args[index]) else {
                    throw TilectlParseError.invalidOptionValue("--ratio")
                }
                ratio = value
                index += 1
            case "--gap":
                index += 1
                guard index < args.count, let value = Double(args[index]), value >= 0 else {
                    throw TilectlParseError.invalidOptionValue("--gap")
                }
                gap = value
                index += 1
            case "--main":
                index += 1
                guard index < args.count else {
                    throw TilectlParseError.invalidOptionValue("--main")
                }
                mainApp = args[index]
                index += 1
            default:
                if arg.hasPrefix("--main=") {
                    mainApp = String(arg.dropFirst("--main=".count))
                    index += 1
                } else {
                    throw TilectlParseError.unexpectedArgument(arg)
                }
            }
        }

        if once && dynamic {
            throw TilectlParseError.conflictingApplyMode
        }

        if requireOnce {
            // apply requires --once or --dynamic
            if !once && !dynamic {
                throw TilectlParseError.missingOnceFlag
            }
        } else if dynamic {
            // preview does not accept --dynamic
            throw TilectlParseError.unexpectedArgument("--dynamic")
        }

        return LayoutInvocation(
            kind: kind,
            json: json,
            once: once,
            dynamic: dynamic,
            ratio: ratio,
            gap: gap,
            mainApp: mainApp
        )
    }

    private static func parseWindowOp(_ args: [String]) throws -> TilectlCommand {
        var json = false
        var apply = true
        var once = false
        var target = WindowTarget()
        var rest: [String] = []
        var index = 0
        let args = args
        while index < args.count {
            let arg = args[index]
            switch arg {
            case "--json":
                json = true
            case "--dry-run":
                apply = false
            case "--once":
                once = true
            case "--strict":
                target.strict = true
            case "--pin-only":
                rest.append(arg)
            case "--id":
                index += 1
                guard index < args.count, let id = UInt32(args[index]) else {
                    throw TilectlParseError.invalidOptionValue("id")
                }
                target.id = id
            case "--app":
                index += 1
                guard index < args.count else { throw TilectlParseError.invalidOptionValue("app") }
                target.app = args[index]
            case "--title":
                index += 1
                guard index < args.count else { throw TilectlParseError.invalidOptionValue("title") }
                target.title = args[index]
            case "--bundle-id", "--bundleId":
                index += 1
                guard index < args.count else { throw TilectlParseError.invalidOptionValue("bundle id") }
                target.bundleId = args[index]
            default:
                if arg.hasPrefix("--id=") {
                    guard let id = UInt32(arg.dropFirst(5)) else {
                        throw TilectlParseError.invalidOptionValue("id")
                    }
                    target.id = id
                } else if arg.hasPrefix("--app=") {
                    target.app = String(arg.dropFirst(6))
                } else {
                    rest.append(arg)
                }
            }
            index += 1
        }
        let action = try WindowOpsService.parseAction(rest)
        return .windowOp(action, json: json, apply: apply, once: once, target: target)
    }

    private static func parseMain(_ args: [String]) throws -> TilectlCommand {
        var json = false
        var clear = false
        for arg in args {
            switch arg {
            case "--json": json = true
            case "clear", "--clear": clear = true
            default: throw TilectlParseError.unexpectedArgument(arg)
            }
        }
        return .main(json: json, clear: clear)
    }
}
