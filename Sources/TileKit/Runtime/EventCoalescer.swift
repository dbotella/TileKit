import Foundation

/// Debounces redundant lifecycle events into a single reconcile signal.
public final class EventCoalescer: @unchecked Sendable {
    public private(set) var received: Int = 0
    public private(set) var coalesced: Int = 0
    public private(set) var flushed: Int = 0

    private var pending = false
    private var workItem: DispatchWorkItem?
    private let queue: DispatchQueue
    private let delay: TimeInterval
    private let onFlush: () -> Void

    public init(
        delay: TimeInterval = 0.05,
        queue: DispatchQueue = DispatchQueue(label: "tilekit.coalescer"),
        onFlush: @escaping () -> Void
    ) {
        self.delay = delay
        self.queue = queue
        self.onFlush = onFlush
    }

    public func note(_ kind: YabaiEventKind? = nil) {
        queue.async { [self] in
            received += 1
            if pending {
                coalesced += 1
            }
            pending = true
            workItem?.cancel()
            let item = DispatchWorkItem { [self] in
                guard pending else { return }
                pending = false
                flushed += 1
                onFlush()
            }
            workItem = item
            queue.asyncAfter(deadline: .now() + delay, execute: item)
        }
    }

    public func cancel() {
        queue.async {
            self.workItem?.cancel()
            self.workItem = nil
            self.pending = false
        }
    }

    /// Test helper: flush immediately on the coalescer queue.
    public func flushNowForTests() {
        queue.sync {
            workItem?.cancel()
            workItem = nil
            if pending {
                pending = false
                flushed += 1
                onFlush()
            }
        }
    }
}
