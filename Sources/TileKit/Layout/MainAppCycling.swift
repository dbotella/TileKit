import Foundation

/// Cycles the preferred primary-pane application.
/// `nil` means “frontmost / let the tool choose”.
public enum MainAppCycling {
    /// Next preference in the ring: frontmost → each eligible name → frontmost.
    public static func next(
        current: String?,
        among names: [String],
        forward: Bool = true
    ) -> String? {
        let ring: [String?] = [nil] + names.map { Optional($0) }
        guard ring.count > 1 else { return nil }

        let index: Int
        if let current,
           let match = names.firstIndex(where: {
               $0.localizedCaseInsensitiveCompare(current) == .orderedSame
           })
        {
            index = match + 1 // offset past the leading `nil`
        } else if current == nil {
            index = 0
        } else {
            // Unknown name: snap to start of the ring, then step once.
            index = 0
        }

        let stepped: Int
        if forward {
            stepped = (index + 1) % ring.count
        } else {
            stepped = (index - 1 + ring.count) % ring.count
        }
        return ring[stepped]
    }
}
