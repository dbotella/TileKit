import Foundation

public enum OperationPhase: String, Codable, Sendable, Equatable {
    case idle
    case connecting
    case applying
    case verifying
    case succeeded
    case failed
    case cancelled
}

public struct OperationState: Sendable, Equatable {
    public var phase: OperationPhase
    public var label: String?
    public var detail: String?
    public var operationID: UUID?

    public init(
        phase: OperationPhase = .idle,
        label: String? = nil,
        detail: String? = nil,
        operationID: UUID? = nil
    ) {
        self.phase = phase
        self.label = label
        self.detail = detail
        self.operationID = operationID
    }

    public var isBusy: Bool {
        switch phase {
        case .connecting, .applying, .verifying: return true
        case .idle, .succeeded, .failed, .cancelled: return false
        }
    }
}

public enum OperationCoordinatorError: Error, Equatable, Sendable {
    case alreadyInFlight
    case timedOut
    case cancelled
}

/// Serializes exclusive long-running work with explicit phase tracking and timeouts.
public actor OperationCoordinator {
    public private(set) var state = OperationState()
    private var inFlight = false
    private let timeoutSeconds: TimeInterval
    private var phaseObserver: (@Sendable (OperationPhase) -> Void)?

    public init(timeoutSeconds: TimeInterval = 8) {
        self.timeoutSeconds = timeoutSeconds
    }

    public func setPhaseObserver(_ observer: (@Sendable (OperationPhase) -> Void)?) {
        phaseObserver = observer
    }

    public func mark(_ phase: OperationPhase, detail: String? = nil) {
        state.phase = phase
        if let detail {
            state.detail = detail
        }
        phaseObserver?(phase)
    }

    /// Begins an exclusive operation. Pair with `finish` / `fail` / `cancel`.
    public func begin(label: String) throws {
        guard !inFlight else { throw OperationCoordinatorError.alreadyInFlight }
        inFlight = true
        state = OperationState(phase: .connecting, label: label, detail: nil, operationID: UUID())
        phaseObserver?(.connecting)
    }

    public func finishSucceeded() {
        state.phase = .succeeded
        phaseObserver?(.succeeded)
        inFlight = false
    }

    public func finishFailed(detail: String?) {
        state.phase = .failed
        state.detail = detail
        phaseObserver?(.failed)
        inFlight = false
    }

    public func finishCancelled() {
        state.phase = .cancelled
        state.detail = "cancelled"
        phaseObserver?(.cancelled)
        inFlight = false
    }

    public var timeout: TimeInterval { timeoutSeconds }

    /// Runs a Sendable body with a timeout race. Caller must have already succeeded `begin`.
    public func awaitTimed<T: Sendable>(
        _ work: @Sendable @escaping () async throws -> T
    ) async throws -> T {
        let timeout = timeoutSeconds
        return try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask {
                try await work()
            }
            group.addTask {
                let ns = UInt64(max(0.001, timeout) * 1_000_000_000)
                try await Task.sleep(nanoseconds: ns)
                throw OperationCoordinatorError.timedOut
            }
            guard let first = try await group.next() else {
                throw OperationCoordinatorError.timedOut
            }
            group.cancelAll()
            return first
        }
    }

    /// Convenience: begin → timed body → finish. Body must be Sendable.
    public func runExclusive<T: Sendable>(
        label: String,
        body: @Sendable @escaping () async throws -> T
    ) async throws -> T {
        try begin(label: label)
        do {
            let value = try await awaitTimed(body)
            if Task.isCancelled {
                finishCancelled()
                throw OperationCoordinatorError.cancelled
            }
            finishSucceeded()
            return value
        } catch is CancellationError {
            finishCancelled()
            throw OperationCoordinatorError.cancelled
        } catch let error as OperationCoordinatorError {
            switch error {
            case .timedOut:
                finishFailed(detail: "timed out")
            case .cancelled:
                finishCancelled()
            case .alreadyInFlight:
                finishFailed(detail: "already in flight")
            }
            throw error
        } catch {
            finishFailed(detail: String(describing: error))
            throw error
        }
    }
}

public enum AsyncIPC {
    /// Runs a blocking Unix socket request off the cooperative pool.
    public static func request(
        _ request: DaemonRequest,
        socketPath: String = RuntimePaths.socketPath,
        timeoutSeconds: TimeInterval = 5
    ) async throws -> DaemonResponse {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let response = try UnixSocketClient.request(
                        request,
                        socketPath: socketPath,
                        timeoutSeconds: timeoutSeconds
                    )
                    continuation.resume(returning: response)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}
