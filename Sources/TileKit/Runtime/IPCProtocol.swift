import Foundation

public enum IPCProtocolVersion {
    public static let current = 1
}

public enum DaemonRequest: Codable, Equatable, Sendable {
    case ping
    case status
    case metrics
    case applyDynamic(kind: String, gap: Double?, ratio: Double?, mainApp: String?, frontmostPID: Int32?)
    case windowOp(WindowOpIPC)
    case off
    case offAll
    case shutdown

    private enum CodingKeys: String, CodingKey {
        case type, kind, gap, ratio, mainApp, frontmostPID, windowOp
    }

    private enum Kind: String, Codable {
        case ping, status, metrics, applyDynamic, windowOp, off, offAll, shutdown
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(Kind.self, forKey: .type)
        switch type {
        case .ping: self = .ping
        case .status: self = .status
        case .metrics: self = .metrics
        case .applyDynamic:
            self = .applyDynamic(
                kind: try container.decode(String.self, forKey: .kind),
                gap: try container.decodeIfPresent(Double.self, forKey: .gap),
                ratio: try container.decodeIfPresent(Double.self, forKey: .ratio),
                mainApp: try container.decodeIfPresent(String.self, forKey: .mainApp),
                frontmostPID: try container.decodeIfPresent(Int32.self, forKey: .frontmostPID)
            )
        case .windowOp:
            self = .windowOp(try container.decode(WindowOpIPC.self, forKey: .windowOp))
        case .off: self = .off
        case .offAll: self = .offAll
        case .shutdown: self = .shutdown
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .ping:
            try container.encode(Kind.ping, forKey: .type)
        case .status:
            try container.encode(Kind.status, forKey: .type)
        case .metrics:
            try container.encode(Kind.metrics, forKey: .type)
        case .applyDynamic(let kind, let gap, let ratio, let mainApp, let frontmostPID):
            try container.encode(Kind.applyDynamic, forKey: .type)
            try container.encode(kind, forKey: .kind)
            try container.encodeIfPresent(gap, forKey: .gap)
            try container.encodeIfPresent(ratio, forKey: .ratio)
            try container.encodeIfPresent(mainApp, forKey: .mainApp)
            try container.encodeIfPresent(frontmostPID, forKey: .frontmostPID)
        case .windowOp(let payload):
            try container.encode(Kind.windowOp, forKey: .type)
            try container.encode(payload, forKey: .windowOp)
        case .off:
            try container.encode(Kind.off, forKey: .type)
        case .offAll:
            try container.encode(Kind.offAll, forKey: .type)
        case .shutdown:
            try container.encode(Kind.shutdown, forKey: .type)
        }
    }
}

public struct DaemonEnvelope: Codable, Equatable, Sendable {
    public var version: Int
    public var id: String
    public var request: DaemonRequest

    public init(version: Int = IPCProtocolVersion.current, id: String = UUID().uuidString, request: DaemonRequest) {
        self.version = version
        self.id = id
        self.request = request
    }
}

public struct DaemonResponse: Codable, Equatable, Sendable {
    public var version: Int
    public var id: String
    public var ok: Bool
    public var message: String
    public var payloadJSON: String?

    public init(
        version: Int = IPCProtocolVersion.current,
        id: String,
        ok: Bool,
        message: String,
        payloadJSON: String? = nil
    ) {
        self.version = version
        self.id = id
        self.ok = ok
        self.message = message
        self.payloadJSON = payloadJSON
    }
}

public struct RuntimeMetrics: Codable, Equatable, Sendable {
    public var observedApplications: Int
    public var observedWindows: Int
    public var managedSpaces: Int
    public var eventsReceived: Int
    public var eventsCoalesced: Int
    public var reconciliationCount: Int
    public var failedTransactions: Int
    public var selfGeneratedSuppressed: Int
    public var lastReconciliationMs: Double
    public var lastError: String?
    public var uptimeSeconds: Double
    public var competingWindowManagers: [String]

    public init(
        observedApplications: Int = 0,
        observedWindows: Int = 0,
        managedSpaces: Int = 0,
        eventsReceived: Int = 0,
        eventsCoalesced: Int = 0,
        reconciliationCount: Int = 0,
        failedTransactions: Int = 0,
        selfGeneratedSuppressed: Int = 0,
        lastReconciliationMs: Double = 0,
        lastError: String? = nil,
        uptimeSeconds: Double = 0,
        competingWindowManagers: [String] = []
    ) {
        self.observedApplications = observedApplications
        self.observedWindows = observedWindows
        self.managedSpaces = managedSpaces
        self.eventsReceived = eventsReceived
        self.eventsCoalesced = eventsCoalesced
        self.reconciliationCount = reconciliationCount
        self.failedTransactions = failedTransactions
        self.selfGeneratedSuppressed = selfGeneratedSuppressed
        self.lastReconciliationMs = lastReconciliationMs
        self.lastError = lastError
        self.uptimeSeconds = uptimeSeconds
        self.competingWindowManagers = competingWindowManagers
    }
}

public struct DaemonStatusReport: Codable, Equatable, Sendable {
    public var running: Bool
    public var pid: Int32?
    public var socketPath: String
    public var protocolVersion: Int
    public var packageVersion: String
    public var managedSpaces: [ManagedSpaceDTO]
    public var metrics: RuntimeMetrics
    public var accessibilityTrusted: Bool
    public var spaceCapability: String

    public init(
        running: Bool,
        pid: Int32?,
        socketPath: String,
        protocolVersion: Int = IPCProtocolVersion.current,
        packageVersion: String = TileKitVersion.string,
        managedSpaces: [ManagedSpaceDTO],
        metrics: RuntimeMetrics,
        accessibilityTrusted: Bool,
        spaceCapability: String
    ) {
        self.running = running
        self.pid = pid
        self.socketPath = socketPath
        self.protocolVersion = protocolVersion
        self.packageVersion = packageVersion
        self.managedSpaces = managedSpaces
        self.metrics = metrics
        self.accessibilityTrusted = accessibilityTrusted
        self.spaceCapability = spaceCapability
    }
}

public struct ManagedSpaceDTO: Codable, Equatable, Sendable {
    public var spaceID: UInt64
    public var layout: String
    public var policy: String
    public var windowCount: Int

    public init(spaceID: UInt64, layout: String, policy: String, windowCount: Int) {
        self.spaceID = spaceID
        self.layout = layout
        self.policy = policy
        self.windowCount = windowCount
    }
}
