import Darwin
import Foundation
import TileKit

final class DaemonBridge: DaemonIPCHandling, @unchecked Sendable {
    static let shared = DaemonBridge()

    private final class State: @unchecked Sendable {
        var host: TileKitDaemonHost?
        var response: DaemonResponse?
    }

    private let state = State()

    @MainActor
    func attach(_ host: TileKitDaemonHost) {
        state.host = host
    }

    func handle(_ envelope: DaemonEnvelope) -> DaemonResponse {
        let semaphore = DispatchSemaphore(value: 0)
        DispatchQueue.main.async {
            if let host = self.state.host {
                self.state.response = host.handlePublic(envelope)
            } else {
                self.state.response = DaemonResponse(id: envelope.id, ok: false, message: "daemon unavailable")
            }
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + 15)
        return state.response
            ?? DaemonResponse(id: envelope.id, ok: false, message: "timeout")
    }

    func requestStop() {
        DispatchQueue.main.async {
            self.state.host?.stop()
            exit(0)
        }
    }
}

@main
enum TilekitdMain {
    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        let dryRun = args.contains("--dry-run")

        signal(SIGTERM, SIG_IGN)
        signal(SIGINT, SIG_IGN)

        DispatchQueue.main.async {
            let host = TileKitDaemonHost(dryRun: dryRun)
            DaemonBridge.shared.attach(host)
            do {
                try host.start(bridge: DaemonBridge.shared)
                fputs(
                    "tilekitd: listening on \(RuntimePaths.socketPath) pid=\(ProcessInfo.processInfo.processIdentifier)\n",
                    stderr
                )
            } catch {
                fputs("tilekitd: failed to start: \(error)\n", stderr)
                exit(1)
            }

            let sigterm = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
            sigterm.setEventHandler { DaemonBridge.shared.requestStop() }
            sigterm.resume()

            let sigint = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
            sigint.setEventHandler { DaemonBridge.shared.requestStop() }
            sigint.resume()
        }

        RunLoop.main.run()
    }
}
