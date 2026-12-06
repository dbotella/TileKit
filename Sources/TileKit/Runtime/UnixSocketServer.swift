import Foundation

/// Accepts length-prefixed JSON requests on a user-owned Unix domain socket.
public final class UnixSocketServer: @unchecked Sendable {
    public typealias Handler = (DaemonEnvelope) -> DaemonResponse

    private let path: String
    private let handler: Handler
    private var listenFD: Int32 = -1
    private var acceptSource: DispatchSourceRead?
    private let queue = DispatchQueue(label: "tilekit.ipc")
    public private(set) var isListening = false

    public init(path: String = RuntimePaths.socketPath, handler: @escaping Handler) {
        self.path = path
        self.handler = handler
    }

    public func start() throws {
        try RuntimePaths.ensureSupportDirectory()
        if FileManager.default.fileExists(atPath: path) {
            try? FileManager.default.removeItem(atPath: path)
        }

        listenFD = socket(AF_UNIX, SOCK_STREAM, 0)
        guard listenFD >= 0 else {
            throw UnixSocketClientError.connectFailed("listen socket() failed")
        }

        var on: Int32 = 1
        setsockopt(listenFD, SOL_SOCKET, SO_REUSEADDR, &on, socklen_t(MemoryLayout<Int32>.size))

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let pathBytes = path.utf8CString
        guard pathBytes.count <= MemoryLayout.size(ofValue: addr.sun_path) else {
            close(listenFD)
            listenFD = -1
            throw UnixSocketClientError.connectFailed("socket path too long")
        }
        withUnsafeMutablePointer(to: &addr.sun_path) { ptr in
            ptr.withMemoryRebound(to: CChar.self, capacity: pathBytes.count) { dest in
                for (index, value) in pathBytes.enumerated() {
                    dest[index] = value
                }
            }
        }

        let bindResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                Darwin.bind(listenFD, sockPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard bindResult == 0 else {
            let err = String(cString: strerror(errno))
            close(listenFD)
            listenFD = -1
            throw UnixSocketClientError.connectFailed("bind failed: \(err)")
        }

        // Owner read/write only.
        chmod(path, S_IRUSR | S_IWUSR)

        guard Darwin.listen(listenFD, 8) == 0 else {
            close(listenFD)
            listenFD = -1
            throw UnixSocketClientError.connectFailed("listen failed")
        }

        let source = DispatchSource.makeReadSource(fileDescriptor: listenFD, queue: queue)
        source.setEventHandler { [weak self] in
            self?.acceptOne()
        }
        source.setCancelHandler { [weak self] in
            guard let self else { return }
            if self.listenFD >= 0 {
                close(self.listenFD)
                self.listenFD = -1
            }
            try? FileManager.default.removeItem(atPath: self.path)
        }
        acceptSource = source
        source.resume()
        isListening = true
    }

    public func stop() {
        acceptSource?.cancel()
        acceptSource = nil
        isListening = false
    }

    private func acceptOne() {
        let client = Darwin.accept(listenFD, nil, nil)
        guard client >= 0 else { return }
        queue.async {
            self.handleClient(client)
        }
    }

    private func handleClient(_ fd: Int32) {
        defer { close(fd) }
        var buffer = Data()
        var chunk = [UInt8](repeating: 0, count: 4096)
        while true {
            let n = Darwin.read(fd, &chunk, chunk.count)
            if n <= 0 { return }
            buffer.append(contentsOf: chunk.prefix(n))
            do {
                if let envelope = try IPCFraming.decode(DaemonEnvelope.self, from: &buffer) {
                    let response: DaemonResponse
                    if envelope.version != IPCProtocolVersion.current {
                        response = DaemonResponse(
                            id: envelope.id,
                            ok: false,
                            message: "protocol mismatch: got \(envelope.version), want \(IPCProtocolVersion.current)"
                        )
                    } else {
                        response = handler(envelope)
                    }
                    let outbound = try IPCFraming.encode(response)
                    _ = outbound.withUnsafeBytes { raw in
                        guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return -1 }
                        return Darwin.write(fd, base, outbound.count)
                    }
                    return
                }
            } catch {
                let response = DaemonResponse(id: "unknown", ok: false, message: "decode error: \(error)")
                if let outbound = try? IPCFraming.encode(response) {
                    _ = outbound.withUnsafeBytes { raw in
                        guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return -1 }
                        return Darwin.write(fd, base, outbound.count)
                    }
                }
                return
            }
        }
    }
}
