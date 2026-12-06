import Foundation

public enum UnixSocketClientError: Error, Equatable, Sendable {
    case connectFailed(String)
    case writeFailed
    case readFailed
    case decodeFailed
    case protocolMismatch(Int)
    case daemonError(String)
}

public enum UnixSocketClient {
    public static func request(
        _ request: DaemonRequest,
        socketPath: String = RuntimePaths.socketPath,
        timeoutSeconds: TimeInterval = 5
    ) throws -> DaemonResponse {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else {
            throw UnixSocketClientError.connectFailed("socket() failed")
        }
        defer { close(fd) }

        // Non-blocking connect so abandoned sockets cannot wedge the CLI.
        let flags = fcntl(fd, F_GETFL, 0)
        _ = fcntl(fd, F_SETFL, flags | O_NONBLOCK)

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let pathBytes = socketPath.utf8CString
        guard pathBytes.count <= MemoryLayout.size(ofValue: addr.sun_path) else {
            throw UnixSocketClientError.connectFailed("socket path too long")
        }
        withUnsafeMutablePointer(to: &addr.sun_path) { ptr in
            ptr.withMemoryRebound(to: CChar.self, capacity: pathBytes.count) { dest in
                for (index, value) in pathBytes.enumerated() {
                    dest[index] = value
                }
            }
        }

        let connectResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                Darwin.connect(fd, sockPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        if connectResult != 0 {
            if errno != EINPROGRESS && errno != EALREADY {
                throw UnixSocketClientError.connectFailed(String(cString: strerror(errno)))
            }
            var pfd = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
            let millis = Int32(max(1, timeoutSeconds * 1000))
            let ready = poll(&pfd, 1, millis)
            guard ready > 0 else {
                throw UnixSocketClientError.connectFailed("connect timed out")
            }
            var soError: Int32 = 0
            var len = socklen_t(MemoryLayout<Int32>.size)
            getsockopt(fd, SOL_SOCKET, SO_ERROR, &soError, &len)
            guard soError == 0 else {
                throw UnixSocketClientError.connectFailed(String(cString: strerror(soError)))
            }
        }

        _ = fcntl(fd, F_SETFL, flags)
        var tv = timeval(
            tv_sec: __darwin_time_t(timeoutSeconds),
            tv_usec: __darwin_suseconds_t((timeoutSeconds - Double(Int(timeoutSeconds))) * 1_000_000)
        )
        _ = setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        _ = setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

        let envelope = DaemonEnvelope(request: request)
        let outbound = try IPCFraming.encode(envelope)
        let written = outbound.withUnsafeBytes { raw in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return -1 }
            return Darwin.write(fd, base, outbound.count)
        }
        guard written == outbound.count else { throw UnixSocketClientError.writeFailed }

        var buffer = Data()
        var chunk = [UInt8](repeating: 0, count: 4096)
        while true {
            let n = Darwin.read(fd, &chunk, chunk.count)
            if n < 0 {
                throw UnixSocketClientError.readFailed
            }
            if n == 0 { break }
            buffer.append(contentsOf: chunk.prefix(n))
            if let response = try IPCFraming.decode(DaemonResponse.self, from: &buffer) {
                if response.version != IPCProtocolVersion.current {
                    throw UnixSocketClientError.protocolMismatch(response.version)
                }
                return response
            }
        }
        throw UnixSocketClientError.decodeFailed
    }
}
