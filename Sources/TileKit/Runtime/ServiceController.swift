import Foundation

public enum ServiceControllerError: Error, Equatable, Sendable {
    case alreadyRunning(pid: Int32)
    case notRunning
    case spawnFailed(String)
    case staleSocket
    case daemonUnreachable(String)
}

public enum ServiceController {
    public static func readPID() -> Int32? {
        guard let text = try? String(contentsOf: RuntimePaths.pidURL, encoding: .utf8) else { return nil }
        return Int32(text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    public static func isProcessAlive(_ pid: Int32) -> Bool {
        guard pid > 0 else { return false }
        return kill(pid, 0) == 0
    }

    /// True when `ps` command text refers to the tilekitd executable (not a grep/editor hit).
    public static func isTilekitdProcessCommand(_ command: String) -> Bool {
        let trimmed = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        // Ignore introspection lines and shell greps.
        if trimmed.contains("pid=,command=") { return false }
        if trimmed.contains("grep") && trimmed.contains("tilekitd") { return false }
        guard let first = trimmed.split(whereSeparator: \.isWhitespace).first else { return false }
        let base = URL(fileURLWithPath: String(first)).lastPathComponent
        return base == "tilekitd"
    }

    /// Best-effort discovery of tilekitd processes owned by this user.
    public static func discoverDaemonPIDs() -> [Int32] {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/ps")
        task.arguments = ["-axo", "pid=,command="]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice
        do {
            try task.run()
        } catch {
            return []
        }
        // Read before/while waiting — waiting first deadlocks when ps fills the pipe.
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        guard let text = String(data: data, encoding: .utf8) else { return [] }
        var pids: [Int32] = []
        for line in text.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard let space = trimmed.firstIndex(of: " ") else { continue }
            let pidString = trimmed[..<space]
            let command = String(trimmed[trimmed.index(after: space)...])
            guard isTilekitdProcessCommand(command) else { continue }
            if let pid = Int32(pidString) {
                pids.append(pid)
            }
        }
        return pids
    }

    public static func status() -> DaemonStatusReport {
        let pid = readPID()
        let alive = pid.map(isProcessAlive) ?? false
        if alive, let response = try? UnixSocketClient.request(.status), let payload = response.payloadJSON,
           let data = payload.data(using: .utf8),
           let report = try? JSONDecoder().decode(DaemonStatusReport.self, from: data)
        {
            return report
        }
        return DaemonStatusReport(
            running: alive,
            pid: alive ? pid : nil,
            socketPath: RuntimePaths.socketPath,
            managedSpaces: [],
            metrics: RuntimeMetrics(),
            accessibilityTrusted: false,
            spaceCapability: "unknown"
        )
    }

    public static func start(daemonURL: URL) throws -> Int32 {
        try RuntimePaths.ensureSupportDirectory()

        // Always clear abandoned sockets first — connect(2) on a dead UNIX socket can block.
        if let pid = readPID(), isProcessAlive(pid) {
            if (try? UnixSocketClient.request(.ping, timeoutSeconds: 0.4)) != nil {
                throw ServiceControllerError.alreadyRunning(pid: pid)
            }
        }

        // Reap orphans from previous incomplete stops before binding the socket.
        reapDaemons(force: true)

        if FileManager.default.fileExists(atPath: RuntimePaths.socketPath) {
            try? FileManager.default.removeItem(atPath: RuntimePaths.socketPath)
        }
        try? FileManager.default.removeItem(at: RuntimePaths.pidURL)

        let process = Process()
        process.executableURL = daemonURL
        process.arguments = ["--foreground"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            throw ServiceControllerError.spawnFailed(error.localizedDescription)
        }

        let deadline = Date().addingTimeInterval(5)
        while Date() < deadline {
            if let response = try? UnixSocketClient.request(.ping), response.ok {
                return readPID() ?? process.processIdentifier
            }
            Thread.sleep(forTimeInterval: 0.05)
        }
        throw ServiceControllerError.daemonUnreachable("timed out waiting for tilekitd socket")
    }

    public static func stop() throws {
        let hadPID = readPID().map(isProcessAlive) ?? false
        let hadDaemons = !discoverDaemonPIDs().isEmpty
        guard hadPID || hadDaemons || FileManager.default.fileExists(atPath: RuntimePaths.socketPath) else {
            throw ServiceControllerError.notRunning
        }

        // Prefer a cooperative shutdown, but never block the CLI on a wedged daemon.
        _ = try? UnixSocketClient.request(.shutdown, timeoutSeconds: 1.5)
        Thread.sleep(forTimeInterval: 0.2)

        if let pid = readPID(), isProcessAlive(pid) {
            kill(pid, SIGTERM)
            Thread.sleep(forTimeInterval: 0.2)
            if isProcessAlive(pid) {
                kill(pid, SIGKILL)
            }
        }

        // Live acceptance found multiple orphan tilekitd processes after partial stops.
        reapDaemons(force: true)

        try? FileManager.default.removeItem(at: RuntimePaths.pidURL)
        try? FileManager.default.removeItem(atPath: RuntimePaths.socketPath)

        if !discoverDaemonPIDs().isEmpty {
            throw ServiceControllerError.daemonUnreachable("tilekitd processes still alive after stop")
        }
    }

    public static func restart(daemonURL: URL) throws -> Int32 {
        try? stop()
        return try start(daemonURL: daemonURL)
    }

    public static func resolveDaemonURL(relativeTo executablePath: String = CommandLine.arguments[0]) -> URL {
        let url = URL(fileURLWithPath: executablePath).resolvingSymlinksInPath()
        let dir = url.deletingLastPathComponent()
        let candidate = dir.appendingPathComponent("tilekitd")
        if FileManager.default.isExecutableFile(atPath: candidate.path) {
            return candidate
        }
        return dir.appendingPathComponent("tilekitd")
    }

    private static func reapDaemons(force: Bool) {
        for pid in discoverDaemonPIDs() {
            kill(pid, force ? SIGKILL : SIGTERM)
        }
        if force {
            Thread.sleep(forTimeInterval: 0.15)
            for pid in discoverDaemonPIDs() {
                kill(pid, SIGKILL)
            }
        }
        try? FileManager.default.removeItem(at: RuntimePaths.pidURL)
        try? FileManager.default.removeItem(atPath: RuntimePaths.socketPath)
    }
}
