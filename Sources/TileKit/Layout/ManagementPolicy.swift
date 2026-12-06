import Foundation

/// How a Space is managed. Independent of the layout algorithm.
public enum ManagementPolicy: String, CaseIterable, Sendable, Codable {
    /// Do not rearrange windows on this Space.
    case unmanaged
    /// Apply once, then return to unmanaged for that Space.
    case once
    /// Keep the layout reconciled as windows appear/disappear (daemon).
    case dynamic

    public var displayName: String {
        switch self {
        case .unmanaged: return L10n.t(.policyUnmanaged)
        case .once: return L10n.t(.policyOnce)
        case .dynamic: return L10n.t(.policyDynamic)
        }
    }
}
