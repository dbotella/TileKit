import Darwin
import Foundation

public enum TilectlExitCode {
    public static let success: Int32 = 0
    public static let failure: Int32 = 1
    public static let usage: Int32 = 2
    public static let target: Int32 = 5
}

public enum TilectlRunner {
    @MainActor
    public static func run(
        arguments: [String],
        stdout: (String) -> Void = { print($0) },
        stderr writeError: (String) -> Void = { message in
            fputs(message + "\n", Darwin.stderr)
        }
    ) -> Int32 {
        let command: TilectlCommand
        do {
            if arguments.isEmpty {
                command = .help
            } else {
                command = try TilectlCommand.parse(arguments)
            }
        } catch let error as TilectlParseError {
            writeError(parseErrorMessage(error))
            writeError("")
            stdout(helpText)
            return TilectlExitCode.usage
        } catch {
            writeError("error: \(error)")
            return TilectlExitCode.failure
        }

        do {
            switch command {
            case .help:
                stdout(helpText)
                return TilectlExitCode.success

            case .version(let json):
                let report = VersionReport()
                if json {
                    stdout(try OutputEncoding.jsonString(report))
                } else {
                    stdout("\(report.name) \(report.version)")
                }
                return TilectlExitCode.success

            case .doctor(let json):
                let report = SystemDiscovery.doctor()
                stdout(try renderDoctor(report, json: json))
                return TilectlExitCode.success

            case .displays(let json):
                let displays = DisplayDiscovery.discover()
                if json {
                    stdout(try OutputEncoding.jsonString(displays))
                } else {
                    stdout(renderDisplays(displays))
                }
                return TilectlExitCode.success

            case .spaces(let json):
                let report = SpaceDiscovery.discover()
                if json {
                    stdout(try OutputEncoding.jsonString(report))
                } else {
                    stdout(renderSpaces(report))
                }
                return TilectlExitCode.success

            case .windows(let json):
                let report = WindowDiscovery.discover()
                if json {
                    stdout(try OutputEncoding.jsonString(report))
                } else {
                    stdout(renderWindows(report))
                }
                return TilectlExitCode.success

            case .status(let json):
                let report = SystemDiscovery.status()
                let daemon = ServiceController.status()
                if json {
                    struct Combined: Codable {
                        var discovery: StatusReport
                        var daemon: DaemonStatusReport
                    }
                    stdout(try OutputEncoding.jsonString(Combined(discovery: report, daemon: daemon)))
                } else {
                    stdout(renderStatus(report))
                    if daemon.running {
                        stdout(
                            "daemon: running pid=\(daemon.pid.map(String.init) ?? "?") managedSpaces=\(daemon.managedSpaces.count) events=\(daemon.metrics.eventsReceived) coalesced=\(daemon.metrics.eventsCoalesced) reconciles=\(daemon.metrics.reconciliationCount) suppressed=\(daemon.metrics.selfGeneratedSuppressed)"
                        )
                    } else {
                        stdout("daemon: not running")
                    }
                }
                return TilectlExitCode.success

            case .layouts(let json):
                let report = LayoutRegistry.report()
                if json {
                    stdout(try OutputEncoding.jsonString(report))
                } else {
                    stdout(renderLayouts(report))
                }
                return TilectlExitCode.success

            case .profiles(let json):
                try ProfileStore.seedExamplesIfNeeded()
                let profiles = try ProfileStore.list()
                if json {
                    stdout(try OutputEncoding.jsonString(profiles))
                } else {
                    stdout(renderProfiles(profiles))
                }
                return TilectlExitCode.success

            case .profileShow(let name, let json):
                try ProfileStore.seedExamplesIfNeeded()
                guard let profile = try ProfileStore.load(name: name) else {
                    writeError("error: profile '\(name)' not found")
                    return TilectlExitCode.failure
                }
                if json {
                    stdout(try OutputEncoding.jsonString(profile))
                } else {
                    stdout(renderProfile(profile))
                }
                return TilectlExitCode.success

            case .profileApply(let name, let json):
                do {
                    try ProfileStore.seedExamplesIfNeeded()
                    guard let profile = try ProfileStore.load(name: name) else {
                        writeError("error: profile '\(name)' not found")
                        return TilectlExitCode.failure
                    }
                    guard let kind = profile.layoutKind else {
                        writeError("error: profile '\(name)' references unknown layout '\(profile.layout)'")
                        return TilectlExitCode.failure
                    }
                    switch profile.mode {
                    case .unmanaged:
                        stdout("profile \(name): unmanaged — no window changes")
                        return TilectlExitCode.success
                    case .dynamic:
                        writeError("error: profile '\(name)' requests dynamic mode (daemon not implemented yet)")
                        return TilectlExitCode.failure
                    case .once:
                        let mainFromProfile = profile.assignments
                            .first(where: { $0.zone.localizedCaseInsensitiveCompare("main") == .orderedSame })?
                            .app
                        let report = try ApplyService.apply(
                            options: ApplyService.Options(
                                kind: kind,
                                once: true,
                                config: profile.layoutConfig,
                                preference: MainWindowPreference.resolve(explicitMainApp: mainFromProfile)
                            )
                        )
                        if json {
                            stdout(try OutputEncoding.jsonString(report))
                        } else {
                            stdout("profile \(name) → apply \(kind.rawValue) --once")
                            stdout(renderApply(report))
                        }
                        return report.rolledBack ? TilectlExitCode.failure : TilectlExitCode.success
                    }
                } catch let error as ApplyError {
                    writeError(applyErrorMessage(error))
                    return TilectlExitCode.failure
                }

            case .preview(let options):
                let report = PreviewService.preview(options: options)
                if options.json {
                    stdout(try OutputEncoding.jsonString(report))
                } else {
                    stdout(renderPreview(report))
                }
                return TilectlExitCode.success

            case .apply(let options):
                if options.dynamic {
                    return runDynamicApply(options: options, stdout: stdout, writeError: writeError)
                }
                do {
                    let report = try ApplyService.apply(
                        options: ApplyService.Options(
                            kind: options.kind,
                            once: options.once,
                            config: options.layoutConfig,
                            preference: MainWindowPreference.resolve(explicitMainApp: options.mainApp)
                        )
                    )
                    if options.json {
                        stdout(try OutputEncoding.jsonString(report))
                    } else {
                        stdout(renderApply(report))
                    }
                    return report.rolledBack ? TilectlExitCode.failure : TilectlExitCode.success
                } catch let error as ApplyError {
                    writeError(applyErrorMessage(error))
                    return TilectlExitCode.failure
                }

            case .undo(let json, let list, let id):
                if list {
                    let history = SpaceUndoHistory.loadOrEmpty()
                    let rows = history.listAll()
                    if json {
                        stdout(try OutputEncoding.jsonString(rows))
                    } else if rows.isEmpty {
                        stdout("No undo transactions.")
                    } else {
                        for tx in rows {
                            let spaces = tx.spaceIDs.map(String.init).joined(separator: ",")
                            stdout("\(tx.id.uuidString)  spaces=\(spaces)  \(tx.displayName)  \(tx.outcome.rawValue)")
                        }
                    }
                    return TilectlExitCode.success
                }
                do {
                    let transactionID = try id.map { raw -> UUID in
                        guard let uuid = UUID(uuidString: raw) else {
                            throw TilectlParseError.invalidOptionValue("--id")
                        }
                        return uuid
                    }
                    let currentSpace = SpaceDiscovery.currentSpaceIDs(from: SpaceDiscovery.discover()).first
                    let report = try ApplyService.undo(spaceID: currentSpace, transactionID: transactionID)
                    if json {
                        stdout(try OutputEncoding.jsonString(report))
                    } else {
                        stdout(renderApply(report))
                    }
                    return TilectlExitCode.success
                } catch let error as ApplyError {
                    writeError(applyErrorMessage(error))
                    return TilectlExitCode.failure
                } catch let error as TilectlParseError {
                    writeError("error: \(error)")
                    return TilectlExitCode.usage
                }

            case .windowOp(let action, let json, let apply, let once, let target):
                let report = WindowOpsService.perform(
                    action,
                    apply: apply,
                    allowOnce: once,
                    target: target.isEmpty ? nil : target
                )
                if json {
                    struct Envelope: Codable {
                        var ok: Bool
                        var message: String
                        var focusedWindowID: UInt32?
                        var applied: Int?
                        var failed: Int?
                        var viaDaemon: Bool
                        var error: String?
                    }
                    stdout(try OutputEncoding.jsonString(Envelope(
                        ok: report.ok,
                        message: report.message,
                        focusedWindowID: report.focusedWindowID,
                        applied: report.flush?.applied,
                        failed: report.flush?.failed,
                        viaDaemon: report.viaDaemon,
                        error: report.errorCode
                    )))
                } else {
                    var line = report.message
                    if let flush = report.flush {
                        line += " · applied=\(flush.applied) failed=\(flush.failed)"
                    }
                    stdout(line)
                }
                return report.exitCode

            case .main(let json, let clear):
                if clear {
                    // Always drop persisted pin + preferred app on the current Space.
                    // Daemon window-op only works when the Space is managed; otherwise
                    // it used to print "not managed" and leave mainApp intact.
                    if let sid = SpaceDiscovery.currentSpaceIDs(from: SpaceDiscovery.discover()).first {
                        var store = SpaceConfigStore.loadOrEmpty()
                        store.update(spaceID: sid, clearMainApp: true, clearMainPin: true)
                        try? store.save()
                    }
                    if ServiceController.status().running {
                        let report = WindowOpsService.perform(.mainClear, apply: true)
                        if !json {
                            if report.ok {
                                stdout(report.message)
                            } else if report.message.contains("not managed") {
                                stdout("main cleared")
                            } else {
                                stdout(report.message)
                            }
                        }
                    } else if !json {
                        stdout("main cleared")
                    }
                    let resolved = MainWindowService.resolve()
                    if json {
                        stdout(try OutputEncoding.jsonString(MainWindowReport(resolved: resolved)))
                    }
                    return TilectlExitCode.success
                }
                let resolved = MainWindowService.resolve()
                if json {
                    stdout(try OutputEncoding.jsonString(MainWindowReport(resolved: resolved)))
                } else {
                    stdout(MainWindowService.humanLine(resolved))
                }
                return TilectlExitCode.success

            case .yabai(let message, let json):
                _ = RuntimeStore.refreshFromSystem(apply: false)
                let result = MessageRouter.dispatch(message, runtime: RuntimeStore.shared)
                if json {
                    struct Envelope: Codable {
                        var ok: Bool
                        var message: String
                        var payload: String?
                    }
                    stdout(try OutputEncoding.jsonString(Envelope(ok: result.ok, message: result.message, payload: result.payloadJSON)))
                } else if let payload = result.payloadJSON {
                    stdout(payload)
                } else {
                    stdout(result.message)
                }
                return result.ok ? TilectlExitCode.success : TilectlExitCode.failure

            case .reconcile(let json, let apply):
                let flush = RuntimeStore.refreshFromSystem(apply: apply)
                if json {
                    struct Report: Codable {
                        var planned: Int
                        var applied: Int
                        var failed: Int
                        var skipped: Int
                        var managedWindows: Int
                        var spaces: Int
                    }
                    let report = Report(
                        planned: flush.planned,
                        applied: flush.applied,
                        failed: flush.failed,
                        skipped: flush.skipped,
                        managedWindows: RuntimeStore.shared.windows.count,
                        spaces: RuntimeStore.shared.spaceManager.allViews().count
                    )
                    stdout(try OutputEncoding.jsonString(report))
                } else {
                    stdout(
                        "reconcile planned=\(flush.planned) applied=\(flush.applied) failed=\(flush.failed) skipped=\(flush.skipped) windows=\(RuntimeStore.shared.windows.count) spaces=\(RuntimeStore.shared.spaceManager.allViews().count)"
                    )
                }
                return flush.failed == 0 ? TilectlExitCode.success : TilectlExitCode.failure

            case .service(let sub):
                return runService(sub, stdout: stdout, writeError: writeError)

            case .off(let json, let all):
                do {
                    let response = try UnixSocketClient.request(all ? .offAll : .off)
                    if json {
                        stdout(try OutputEncoding.jsonString(response))
                    } else {
                        stdout(response.message)
                    }
                    return response.ok ? TilectlExitCode.success : TilectlExitCode.failure
                } catch {
                    writeError("error: daemon unreachable — run `tilectl service start` (\(error))")
                    return TilectlExitCode.failure
                }
            }
        } catch {
            writeError("error: \(error)")
            return TilectlExitCode.failure
        }
    }

    @MainActor
    private static func runDynamicApply(
        options: ApplyOptions,
        stdout: (String) -> Void,
        writeError: (String) -> Void
    ) -> Int32 {
        let descriptor = LayoutRegistry.descriptor(for: options.kind)
        guard descriptor.supportedPolicies.contains(.dynamic) else {
            writeError("error: layout '\(options.kind.rawValue)' does not support --dynamic")
            return TilectlExitCode.failure
        }
        do {
            let response = try UnixSocketClient.request(
                .applyDynamic(
                    kind: options.kind.rawValue,
                    gap: options.gap,
                    ratio: options.ratio,
                    mainApp: options.mainApp,
                    frontmostPID: MainWindowPreference.resolve(explicitMainApp: options.mainApp).frontmostPID
                )
            )
            if options.json {
                if let payload = response.payloadJSON {
                    stdout(payload)
                } else {
                    stdout(try OutputEncoding.jsonString(response))
                }
            } else {
                stdout(response.message)
            }
            return response.ok ? TilectlExitCode.success : TilectlExitCode.failure
        } catch {
            writeError("error: daemon unreachable — run `tilectl service start` first (\(error))")
            return TilectlExitCode.failure
        }
    }

    private static func runService(
        _ sub: ServiceSubcommand,
        stdout: (String) -> Void,
        writeError: (String) -> Void
    ) -> Int32 {
        let daemonURL = ServiceController.resolveDaemonURL()
        do {
            switch sub {
            case .start:
                let pid = try ServiceController.start(daemonURL: daemonURL)
                stdout("tilekitd started pid=\(pid) socket=\(RuntimePaths.socketPath)")
                return TilectlExitCode.success
            case .stop:
                try ServiceController.stop()
                stdout("tilekitd stopped")
                return TilectlExitCode.success
            case .restart:
                let pid = try ServiceController.restart(daemonURL: daemonURL)
                stdout("tilekitd restarted pid=\(pid)")
                return TilectlExitCode.success
            case .status(let json):
                let report = ServiceController.status()
                if json {
                    stdout(try OutputEncoding.jsonString(report))
                } else if report.running {
                    stdout(
                        "tilekitd running pid=\(report.pid.map(String.init) ?? "?") spaces=\(report.managedSpaces.count) events=\(report.metrics.eventsReceived) reconcilations=\(report.metrics.reconciliationCount)"
                    )
                } else {
                    stdout("tilekitd not running")
                }
                return TilectlExitCode.success
            }
        } catch let error as ServiceControllerError {
            switch error {
            case .alreadyRunning(let pid):
                stdout("tilekitd already running pid=\(pid)")
                return TilectlExitCode.success
            case .notRunning:
                writeError("error: tilekitd is not running")
                return TilectlExitCode.failure
            case .spawnFailed(let detail):
                writeError("error: failed to spawn tilekitd: \(detail)")
                return TilectlExitCode.failure
            case .staleSocket:
                writeError("error: stale socket")
                return TilectlExitCode.failure
            case .daemonUnreachable(let detail):
                writeError("error: \(detail)")
                return TilectlExitCode.failure
            }
        } catch {
            writeError("error: \(error)")
            return TilectlExitCode.failure
        }
    }

    public static let helpText = """
    tilectl — TileKit CLI

    Usage:
      tilectl <command> [--json]
      tilectl preview <layout> [--ratio <0.1-0.9>] [--gap <pts>] [--json]
      tilectl apply <layout> --once [--ratio] [--gap] [--json]
      tilectl undo [--json]
      tilectl undo --list [--json]
      tilectl undo --id <transaction-id> [--json]

    Commands:
      version     Print tilectl version
      doctor      Diagnose permissions, SkyLight, displays, spaces, WMs
      displays    List displays
      spaces      List Spaces (SkyLight when available)
      windows     List on-screen windows (current Space when available)
      status      Compact discovery summary
      layouts     List registry layouts (shared by CLI / daemon / future UI)
      profiles    List named JSON profiles
      profile     show|apply <name>
      preview     Propose frames (never moves windows)
      apply       Apply layout (--once or --dynamic)
      undo        Restore frames for the current Space (or --id); --list shows history
      off         Disable dynamic management on the current Space
      service     start|stop|status|restart tilekitd
      reconcile   Discover windows → BSP Space views [--apply]
      query       yabai-style query (--windows|--spaces|--displays)
      config      yabai-style config <key> [value]
      space       yabai-style space --layout bsp|stack|float
      window      reorg via daemon when Space is managed:
                  focus|swap|warp|rotate|balance|equalize|mirror|zoom|ratio|main|promote
                  [--app|--id|--title|--strict] [--pin-only] [--dry-run] [--json] [--once]
      main        show primary window · main clear · main --json
      rule        yabai-style rule --add|--remove
      signal      yabai-style signal --add|--remove
      help        Show this help

    Layouts (registry):
      bsp, grid, columns, rows, thirds, two-thirds-left/right, quarters,
      main-left/right/top/bottom, center-main, sidebar-left/right, top-banner,
      center-main, stack, monocle, float, unmanaged

    Options:
      --json      Machine-readable JSON output
      --once      One-shot apply (Spaces stay unmanaged afterwards)
      --apply     Flush reconciled BSP frames via Accessibility
      --ratio     Split / main-pane ratio
      --gap       Inner gap between tiles (points)
      --main      Preferred primary app (owner name), e.g. Cursor or Ghostty
      -h, --help  Show this help
    """

    private static func parseErrorMessage(_ error: TilectlParseError) -> String {
        switch error {
        case .missingCommand:
            return "error: missing command"
        case .unknownCommand(let name):
            return "error: unknown command '\(name)'"
        case .unexpectedArgument(let arg):
            return "error: unexpected argument '\(arg)'"
        case .missingLayoutKind:
            return "error: layout kind required (see tilectl layouts)"
        case .unknownLayoutKind(let name):
            return "error: unknown layout '\(name)'"
        case .invalidOptionValue(let name):
            return "error: invalid value for \(name)"
        case .missingOnceFlag:
            return "error: apply requires --once or --dynamic"
        case .conflictingApplyMode:
            return "error: use either --once or --dynamic, not both"
        case .missingProfileName:
            return "error: profile name required"
        case .unknownProfileSubcommand(let name):
            return "error: unknown profile subcommand '\(name)' (use list|show|apply)"
        case .unknownServiceSubcommand(let name):
            return "error: unknown service subcommand '\(name)' (use start|stop|status|restart)"
        }
    }

    private static func applyErrorMessage(_ error: ApplyError) -> String {
        switch error {
        case .spaceMembershipUnsupported(let detail):
            return "error: aborting — Space membership unreliable (\(detail))"
        case .accessibilityNotTrusted:
            return "error: Accessibility permission required"
        case .noEligibleWindows:
            return "error: no eligible windows on the current Space"
        case .nothingToUndo:
            return "error: nothing to undo"
        }
    }

    private static func renderDoctor(_ report: DoctorReport, json: Bool) throws -> String {
        if json {
            return try OutputEncoding.jsonString(report)
        }
        var lines: [String] = []
        lines.append("tilectl doctor")
        lines.append("  version: \(report.version)")
        lines.append("  macOS: \(report.macOSVersion)")
        lines.append("  accessibility: \(report.accessibility.trusted ? "trusted" : "NOT trusted")")
        lines.append("    \(report.accessibility.detail)")
        lines.append(
            "  secureKeyboardEntry: \(report.secureKeyboardEntry ? "ON (tap muted; Carbon snaps may still fire)" : "off")"
        )
        lines.append("  skyLight: \(report.skyLight.available ? "available" : "unavailable")")
        if !report.skyLight.missingSymbols.isEmpty {
            lines.append("    missing: \(report.skyLight.missingSymbols.joined(separator: ", "))")
        }
        lines.append("  displays: \(report.displays.count)")
        for display in report.displays {
            lines.append(
                "    [\(display.id)] \(display.name) \(formatRect(display.visibleFrame))"
                    + (display.isMain ? " (main)" : "")
            )
        }
        lines.append("  spaces: \(report.spaces.capability.rawValue)")
        if let detail = report.spaces.detail {
            lines.append("    \(detail)")
        }
        for space in report.spaces.spaces {
            let marker = space.isCurrent ? "*" : " "
            let index = space.missionControlIndex.map(String.init) ?? "?"
            lines.append("   \(marker) #\(index) id=\(space.id) type=\(space.type) display=\(space.displayID.map(String.init) ?? "?")")
        }
        lines.append("  window managers:")
        for wm in report.windowManagers {
            lines.append("    \(wm.name): \(wm.running ? "running" : "not running")")
        }
        return lines.joined(separator: "\n")
    }

    private static func renderDisplays(_ displays: [DisplayInfo]) -> String {
        if displays.isEmpty {
            return "No displays discovered."
        }
        var lines: [String] = ["displays (\(displays.count)):"]
        for display in displays {
            lines.append(
                "  [\(display.id)] \(display.name)"
                    + (display.isMain ? " main" : "")
                    + " scale=\(display.backingScaleFactor)"
            )
            lines.append("    frame:   \(formatRect(display.frame))")
            lines.append("    visible: \(formatRect(display.visibleFrame))")
            if let uuid = display.uuid {
                lines.append("    uuid:    \(uuid)")
            }
        }
        return lines.joined(separator: "\n")
    }

    private static func renderSpaces(_ report: SpacesReport) -> String {
        var lines: [String] = ["spaces: \(report.capability.rawValue)"]
        if let detail = report.detail {
            lines.append("  \(detail)")
        }
        if report.spaces.isEmpty {
            lines.append("  (none)")
            return lines.joined(separator: "\n")
        }
        for space in report.spaces {
            let marker = space.isCurrent ? "*" : " "
            let index = space.missionControlIndex.map(String.init) ?? "?"
            lines.append(
                " \(marker) #\(index) id=\(space.id) type=\(space.type)"
                    + " current=\(space.isCurrent)"
                    + " displayID=\(space.displayID.map(String.init) ?? "?")"
            )
        }
        return lines.joined(separator: "\n")
    }

    private static func renderWindows(_ report: WindowsReport) -> String {
        var lines: [String] = []
        lines.append("windows: space=\(report.spaceCapability.rawValue)")
        if let detail = report.spaceDetail {
            lines.append("  \(detail)")
        }
        lines.append("  currentSpaceIDs: \(report.currentSpaceIDs.map(String.init).joined(separator: ", "))")

        let eligible = report.windows.filter { $0.eligibility == .eligible }
        let excluded = report.windows.filter { $0.eligibility == .excluded }
        lines.append("  eligible (\(eligible.count)):")
        for window in eligible {
            lines.append(formatWindow(window))
        }
        lines.append("  excluded (\(excluded.count)):")
        for window in excluded {
            lines.append(formatWindow(window))
        }
        return lines.joined(separator: "\n")
    }

    private static func formatWindow(_ window: WindowInfo) -> String {
        let title = window.title.map { " \"\($0)\"" } ?? ""
        let reason = window.exclusionReason.map { " reason=\($0)" } ?? ""
        let space = window.onCurrentSpace.map { " onCurrent=\($0)" } ?? " onCurrent=?"
        return "    [\(window.id)] \(window.ownerName)\(title) layer=\(window.layer)\(space) \(formatRect(window.frame))\(reason)"
    }

    private static func renderStatus(_ report: StatusReport) -> String {
        """
        tilectl status
          version: \(report.version)
          accessibility: \(report.accessibilityTrusted ? "trusted" : "NOT trusted")
          skyLight: \(report.skyLightAvailable ? "available" : "unavailable")
          displays: \(report.displayCount)
          spaces: \(report.spaceCapability.rawValue)
          currentSpaceIDs: \(report.currentSpaceIDs.map(String.init).joined(separator: ", "))
          eligibleWindows: \(report.eligibleWindowCount)
          excludedWindows: \(report.excludedWindowCount)
          runningWMs: \(report.runningWindowManagers.isEmpty ? "(none)" : report.runningWindowManagers.joined(separator: ", "))
        """
    }

    private static func renderLayouts(_ report: LayoutRegistryReport) -> String {
        var lines = ["layouts (\(report.layouts.count)) — unified registry:"]
        for layout in report.layouts {
            let params = layout.parameters.map(\.rawValue).joined(separator: ",")
            let policies = layout.supportedPolicies.map(\.rawValue).joined(separator: ",")
            let dyn = layout.supportsDynamicTopology ? "topology" : "rebuild"
            lines.append("  \(layout.id)")
            lines.append("    \(layout.displayName) — \(layout.summary)")
            lines.append("    params=[\(params)] policies=[\(policies)] insert=\(dyn) mutate=\(layout.mutatesWindows)")
            lines.append("    cli: \(LayoutRegistry.cliCommand(kind: layout.kind, policy: .once, gap: 8, ratio: 0.65))")
        }
        return lines.joined(separator: "\n")
    }

    private static func renderProfiles(_ profiles: [LayoutProfile]) -> String {
        if profiles.isEmpty {
            return "profiles: (none)"
        }
        var lines = ["profiles (\(profiles.count)):"]
        for profile in profiles {
            lines.append(
                "  \(profile.name)  layout=\(profile.layout) mode=\(profile.mode.rawValue)"
                    + " gap=\(profile.gap.map { String(format: "%.0f", $0) } ?? "-")"
                    + " ratio=\(profile.ratio.map { String(format: "%.2f", $0) } ?? "-")"
                    + " assignments=\(profile.assignments.count)"
            )
        }
        return lines.joined(separator: "\n")
    }

    private static func renderProfile(_ profile: LayoutProfile) -> String {
        var lines = [
            "profile \(profile.name)",
            "  layout: \(profile.layout)",
            "  mode: \(profile.mode.rawValue)",
            "  ratio: \(profile.ratio.map { String($0) } ?? "(default)")",
            "  gap: \(profile.gap.map { String($0) } ?? "(default)")",
            "  padding: \(profile.padding.map { String($0) } ?? "(default)")",
            "  assignments:",
        ]
        if profile.assignments.isEmpty {
            lines.append("    (none)")
        } else {
            for assignment in profile.assignments {
                lines.append("    \(assignment.app) → \(assignment.zone)")
            }
        }
        if let kind = profile.layoutKind {
            lines.append(
                "  cli: \(LayoutRegistry.cliCommand(kind: kind, policy: profile.mode, gap: profile.gap, ratio: profile.ratio))"
            )
        }
        return lines.joined(separator: "\n")
    }

    private static func renderPreview(_ report: PreviewReport) -> String {
        var lines: [String] = []
        lines.append("preview \(report.kind) (movedWindows=\(report.movedWindows))")
        lines.append("  spaces: \(report.spaceCapability.rawValue) current=\(report.currentSpaceIDs.map(String.init).joined(separator: ", "))")
        lines.append("  workArea: \(formatLayoutRect(report.workArea))")
        lines.append("  gap=\(report.config.gap) mainRatio=\(report.config.mainRatio)")
        if let detail = report.detail {
            lines.append("  \(detail)")
        }
        if report.entries.isEmpty {
            lines.append("  (no entries)")
            return lines.joined(separator: "\n")
        }
        for entry in report.entries {
            let title = entry.title.map { " \"\($0)\"" } ?? ""
            lines.append("  [\(entry.windowID)] \(entry.ownerName)\(title)")
            lines.append("    current:  \(formatLayoutRect(entry.current))")
            lines.append("    proposed: \(formatLayoutRect(entry.proposed))")
        }
        if !report.unmatched.isEmpty {
            lines.append("  unmatched: \(report.unmatched.map(String.init).joined(separator: ", "))")
        }
        return lines.joined(separator: "\n")
    }

    private static func formatLayoutRect(_ rect: LayoutRect) -> String {
        String(format: "(%.0f, %.0f) %.0fx%.0f", rect.x, rect.y, rect.width, rect.height)
    }

    private static func formatRect(_ rect: RectDTO) -> String {
        String(format: "(%.0f, %.0f) %.0fx%.0f", rect.x, rect.y, rect.width, rect.height)
    }

    private static func renderApply(_ report: ApplyReport) -> String {
        var lines: [String] = []
        lines.append("apply \(report.kind) mode=\(report.mode) rolledBack=\(report.rolledBack)")
        lines.append("  spaces: \(report.spaceCapability.rawValue) current=\(report.currentSpaceIDs.map(String.init).joined(separator: ", "))")
        if report.workArea.width > 0 {
            lines.append("  workArea: \(formatLayoutRect(report.workArea))")
        }
        if let detail = report.detail {
            lines.append("  \(detail)")
        }
        for result in report.applied {
            let mark = result.success ? "ok" : "FAIL"
            let achieved = result.achieved.map(formatLayoutRect) ?? "(none)"
            lines.append("  [\(result.windowID)] \(mark) requested=\(formatLayoutRect(result.requested)) achieved=\(achieved)")
            if let detail = result.detail {
                lines.append("    \(detail)")
            }
        }
        return lines.joined(separator: "\n")
    }
}
