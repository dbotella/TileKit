import Foundation

/// One window offered to fill the free half after an edge snap.
public struct SnapAssistCandidate: Equatable, Sendable, Identifiable {
    public var windowID: UInt32
    public var ownerName: String
    public var title: String
    public var pid: Int32

    public var id: UInt32 { windowID }

    public init(windowID: UInt32, ownerName: String, title: String, pid: Int32 = 0) {
        self.windowID = windowID
        self.ownerName = ownerName
        self.title = title
        self.pid = pid
    }
}

public enum SnapAssistEvent: Equatable, Sendable {
    case appear
    case move(Int)
    case highlight(index: Int)
    case digit(Int)
    case confirm
    case cancel
    case pick(windowID: UInt32)
}

public enum SnapAssistAction: Equatable, Sendable {
    case showFillPreview(windowID: UInt32, zone: EdgeSnapZone, screen: LayoutRect)
    case hideFillPreview
    case apply(windowID: UInt32, zone: EdgeSnapZone, screen: LayoutRect)
    case dismiss
}

/// Pure Snap Assist state — keyboard / click selection for the free half.
public struct SnapAssistSession: Equatable, Sendable {
    public private(set) var placedWindowID: UInt32
    public private(set) var placedZone: EdgeSnapZone
    public private(set) var fillZone: EdgeSnapZone
    public private(set) var screen: LayoutRect
    public private(set) var candidates: [SnapAssistCandidate]
    public private(set) var selectedIndex: Int
    public private(set) var isActive: Bool

    public init(
        placedWindowID: UInt32,
        placedZone: EdgeSnapZone,
        screen: LayoutRect,
        candidates: [SnapAssistCandidate]
    ) {
        self.placedWindowID = placedWindowID
        self.placedZone = placedZone
        self.screen = screen
        let capped = Array(candidates.prefix(9))
        self.candidates = capped
        self.selectedIndex = 0
        if let fill = placedZone.snapAssistFillZone, !capped.isEmpty {
            self.fillZone = fill
            self.isActive = true
        } else {
            self.fillZone = .rightHalf
            self.isActive = false
        }
    }

    public var selected: SnapAssistCandidate? {
        guard isActive, candidates.indices.contains(selectedIndex) else { return nil }
        return candidates[selectedIndex]
    }

    @discardableResult
    public mutating func feed(_ event: SnapAssistEvent) -> [SnapAssistAction] {
        guard isActive else { return [] }
        switch event {
        case .appear:
            return previewActions()

        case let .move(delta):
            guard !candidates.isEmpty else { return [] }
            let count = candidates.count
            selectedIndex = ((selectedIndex + delta) % count + count) % count
            return previewActions()

        case let .highlight(index):
            guard candidates.indices.contains(index), selectedIndex != index else { return [] }
            selectedIndex = index
            return previewActions()

        case let .digit(n):
            guard (1...9).contains(n), n <= candidates.count else { return [] }
            selectedIndex = n - 1
            return confirmSelection()

        case .confirm:
            return confirmSelection()

        case .cancel:
            isActive = false
            return [.hideFillPreview, .dismiss]

        case let .pick(windowID):
            guard let idx = candidates.firstIndex(where: { $0.windowID == windowID }) else {
                return []
            }
            selectedIndex = idx
            return confirmSelection()
        }
    }

    // MARK: - Private

    private func previewActions() -> [SnapAssistAction] {
        guard let selected else { return [] }
        return [.showFillPreview(windowID: selected.windowID, zone: fillZone, screen: screen)]
    }

    private mutating func confirmSelection() -> [SnapAssistAction] {
        guard let selected else { return [] }
        let id = selected.windowID
        let zone = fillZone
        let screen = self.screen
        isActive = false
        return [
            .hideFillPreview,
            .apply(windowID: id, zone: zone, screen: screen),
            .dismiss,
        ]
    }
}
