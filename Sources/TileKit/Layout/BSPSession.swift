import Foundation

/// Split axis matching yabai's `window_node_split`:
/// - `vertical` = SPLIT_Y (left/right panes)
/// - `horizontal` = SPLIT_X (top/bottom panes)
public enum BSPSplit: String, Sendable, Equatable {
    case none
    case vertical
    case horizontal
}

/// Where the newly inserted window lands relative to the split leaf (yabai `window_node_child`).
public enum BSPChildPlacement: String, Sendable, Equatable {
    /// New window becomes the first (left/top) child.
    case first
    /// New window becomes the second (right/bottom) child.
    case second
}

/// Persistent BSP topology for one managed Space session.
///
/// Functional reference: yabai `view.c` / `window_node` — insert splits a leaf,
/// remove promotes the sibling, balance redistributes ratios by leaf counts.
/// This type owns layout *state*; AX application lives elsewhere.
public final class BSPSession: @unchecked Sendable {
    private final class Node {
        weak var parent: Node?
        var left: Node?
        var right: Node?
        var windowIDs: [UInt32] = []
        var area: LayoutRect = .init(x: 0, y: 0, width: 0, height: 0)
        var split: BSPSplit = .none
        var ratio: Double = 0.5

        var isLeaf: Bool { left == nil && right == nil }
        var isOccupied: Bool { !windowIDs.isEmpty }
    }

    private var root: Node
    public private(set) var workArea: LayoutRect
    public var gap: Double
    public var splitRatio: Double
    public var autoBalance: Bool
    public var childPlacement: BSPChildPlacement
    /// When set, `insert` never splits this window's leaf (0.18 primary protection).
    public var primaryWindowID: UInt32?

    public init(
        workArea: LayoutRect,
        gap: Double = 0,
        splitRatio: Double = 0.5,
        autoBalance: Bool = true,
        childPlacement: BSPChildPlacement = .second
    ) {
        self.workArea = workArea
        self.gap = max(0, gap)
        self.splitRatio = min(0.9, max(0.1, splitRatio))
        self.autoBalance = autoBalance
        self.childPlacement = childPlacement
        self.root = Node()
        self.root.area = workArea
    }

    public var windowCount: Int {
        orderedWindowIDs().count
    }

    public func setWorkArea(_ area: LayoutRect) {
        workArea = area
        updateAreas()
    }

    /// Insert a window by splitting the shallowest leaf (yabai min-depth default).
    /// Never splits the leaf that owns `primaryWindowID` when a secondary leaf exists.
    @discardableResult
    public func insert(_ windowID: UInt32) -> Bool {
        if contains(windowID) { return false }

        if !root.isOccupied && root.isLeaf {
            root.windowIDs = [windowID]
            root.area = workArea
            return true
        }

        updateAreas()
        let leaf: Node?
        if let primary = primaryWindowID, contains(primary) {
            leaf = minDepthLeaf(from: root, excludingWindowID: primary)
                ?? minDepthLeaf(from: root)
        } else {
            leaf = minDepthLeaf(from: root)
        }
        guard let leaf else { return false }
        // First split of a lone primary: keep primary on the main-ratio side (.second placement → left keeps old).
        split(leaf, inserting: windowID)

        if autoBalance {
            balance()
        } else {
            updateAreas()
        }
        return true
    }

    /// Largest leaf by area, then top-left (CG: higher y, then lower x).
    public func largestLeafWindowID() -> UInt32? {
        updateAreas()
        let leaves = allLeaves().filter { !$0.windowIDs.isEmpty }
        guard !leaves.isEmpty else { return nil }
        let sorted = leaves.sorted { a, b in
            let areaA = a.area.width * a.area.height
            let areaB = b.area.width * b.area.height
            if abs(areaA - areaB) > 1 { return areaA > areaB }
            if abs(a.area.y - b.area.y) > 1 { return a.area.y > b.area.y }
            return a.area.x < b.area.x
        }
        return sorted.first?.windowIDs.first
    }

    /// Place `windowID` into the largest leaf (swap with occupant). Topology preserved.
    @discardableResult
    public func promoteToLargestLeaf(_ windowID: UInt32) -> Bool {
        guard contains(windowID) else { return false }
        guard let largest = largestLeafWindowID() else { return false }
        if largest == windowID { return true }
        return swap(windowA: windowID, windowB: largest)
    }

    /// Insert by splitting the leaf that currently owns `targetID` (warp reinsert).
    @discardableResult
    public func insert(_ windowID: UInt32, splittingLeafContaining targetID: UInt32) -> Bool {
        if contains(windowID) { return false }
        guard let leaf = findLeaf(containing: targetID, from: root) else { return false }
        split(leaf, inserting: windowID)
        if autoBalance {
            balance()
        } else {
            updateAreas()
        }
        return true
    }

    /// yabai-style warp: remove from current leaf and reinsert beside neighbor in `direction`.
    /// Unlike `swap`, this changes tree topology.
    @discardableResult
    public func warp(_ windowID: UInt32, toward direction: YabaiDirection) -> Bool {
        guard let target = findWindow(inDirection: direction, from: windowID),
              target != windowID
        else { return false }
        guard remove(windowID) else { return false }
        return insert(windowID, splittingLeafContaining: target)
    }

    @discardableResult
    public func remove(_ windowID: UInt32) -> Bool {
        guard let node = findLeaf(containing: windowID, from: root) else { return false }

        if node.windowIDs.count > 1 {
            node.windowIDs.removeAll { $0 == windowID }
            return true
        }

        if node === root {
            root = Node()
            root.area = workArea
            return true
        }

        guard let parent = node.parent else { return false }
        let sibling = (parent.left === node) ? parent.right : parent.left
        guard let sibling else { return false }

        if sibling.isLeaf {
            parent.windowIDs = sibling.windowIDs
            parent.left = nil
            parent.right = nil
            parent.split = .none
            parent.ratio = splitRatio
        } else {
            parent.left = sibling.left
            parent.right = sibling.right
            parent.left?.parent = parent
            parent.right?.parent = parent
            parent.windowIDs = []
            parent.split = sibling.split
            parent.ratio = sibling.ratio
        }

        if autoBalance {
            balance()
        } else {
            updateAreas()
        }
        return true
    }

    /// Dynamic membership reconciliation: remove missing, insert new (stable order).
    public func reconcile(with windowIDs: [UInt32]) {
        let desired = Set(windowIDs)
        for existing in orderedWindowIDs() where !desired.contains(existing) {
            _ = remove(existing)
        }
        for id in windowIDs where !contains(id) {
            _ = insert(id)
        }
    }

    public func frames() -> [UInt32: LayoutRect] {
        updateAreas()
        var result: [UInt32: LayoutRect] = [:]
        collectFrames(from: root, into: &result)
        if let zoomed = zoomedWindowID, contains(zoomed) {
            result[zoomed] = workArea
        }
        return result
    }

    public func orderedWindowIDs() -> [UInt32] {
        var ids: [UInt32] = []
        collectWindowIDs(from: root, into: &ids)
        return ids
    }

    public func balance() {
        _ = balanceNode(root)
        updateAreas()
    }

    /// yabai `window_node_equalize` — reset ratios on matching axes to `splitRatio`.
    public func equalize(vertical: Bool = true, horizontal: Bool = true) {
        equalizeNode(root, vertical: vertical, horizontal: horizontal)
        updateAreas()
    }

    /// yabai `window_node_rotate` — degrees in {90, 180, 270}.
    public func rotate(degrees: Int) {
        let normalized = ((degrees % 360) + 360) % 360
        guard normalized == 90 || normalized == 180 || normalized == 270 else { return }
        rotateNode(root, degrees: normalized)
        updateAreas()
    }

    /// yabai `window_node_mirror` — flip children along matching split axis.
    public func mirror(axis: BSPSplit) {
        guard axis == .vertical || axis == .horizontal else { return }
        _ = mirrorNode(root, axis: axis)
        updateAreas()
    }

    /// Swap window lists between two leaf nodes (yabai `window_node_swap_window_list`).
    @discardableResult
    public func swap(windowA: UInt32, windowB: UInt32) -> Bool {
        guard windowA != windowB,
              let a = findLeaf(containing: windowA, from: root),
              let b = findLeaf(containing: windowB, from: root),
              a !== b
        else { return false }
        let tmp = a.windowIDs
        a.windowIDs = b.windowIDs
        b.windowIDs = tmp
        return true
    }

    /// Stack `windowID` onto the leaf that owns `targetID` (yabai multi-window leaf).
    @discardableResult
    public func stack(_ windowID: UInt32, onto targetID: UInt32) -> Bool {
        guard windowID != targetID,
              let source = findLeaf(containing: windowID, from: root),
              let target = findLeaf(containing: targetID, from: root),
              source !== target
        else { return false }

        if source.windowIDs.count > 1 {
            source.windowIDs.removeAll { $0 == windowID }
            if !target.windowIDs.contains(windowID) {
                target.windowIDs.append(windowID)
            }
            updateAreas()
            return true
        }

        guard remove(windowID) else { return false }
        guard let refreshedTarget = findLeaf(containing: targetID, from: root) else {
            _ = insert(windowID)
            return false
        }
        if !refreshedTarget.windowIDs.contains(windowID) {
            refreshedTarget.windowIDs.append(windowID)
        }
        if autoBalance {
            balance()
        } else {
            updateAreas()
        }
        return true
    }

    /// Focus zoom: leaf fills work area; others keep topology but share no space until unzoom.
    public private(set) var zoomedWindowID: UInt32?

    @discardableResult
    public func zoom(_ windowID: UInt32?) -> Bool {
        if let windowID {
            guard contains(windowID) else { return false }
            zoomedWindowID = windowID
        } else {
            zoomedWindowID = nil
        }
        return true
    }

    /// yabai `window_node_fence` — nearest parent split that can grow in `direction`.
    public func fence(windowID: UInt32, direction: YabaiDirection) -> LayoutRect? {
        updateAreas()
        guard let node = findLeaf(containing: windowID, from: root) else { return nil }
        return fenceNode(node, direction: direction)?.area
    }

    /// Grow/shrink the fence ratio in `direction` by `delta` (clamped 0.1…0.9).
    @discardableResult
    public func adjustFence(windowID: UInt32, direction: YabaiDirection, delta: Double) -> Bool {
        updateAreas()
        guard let node = findLeaf(containing: windowID, from: root),
              let parent = fenceNode(node, direction: direction)
        else { return false }
        parent.ratio = min(0.9, max(0.1, parent.ratio + delta))
        updateAreas()
        return true
    }

    /// Find nearest leaf window in a cardinal direction (yabai `view_find_window_node_in_direction`).
    public func findWindow(inDirection direction: YabaiDirection, from windowID: UInt32) -> UInt32? {
        updateAreas()
        guard let source = findLeaf(containing: windowID, from: root) else { return nil }
        let sourceArea = YabaiArea(source.area)
        var bestID: UInt32?
        var bestDistance = Int.max

        for leaf in allLeaves() where leaf !== source {
            let targetArea = YabaiArea(leaf.area)
            guard sourceArea.isInDirection(of: targetArea, direction: direction) else { continue }
            let distance = sourceArea.distance(to: targetArea, direction: direction)
            if distance < bestDistance, let id = leaf.windowIDs.first {
                bestDistance = distance
                bestID = id
            }
        }
        return bestID
    }

    public func firstLeafWindowID() -> UInt32? {
        firstLeaf(from: root)?.windowIDs.first
    }

    public func lastLeafWindowID() -> UInt32? {
        lastLeaf(from: root)?.windowIDs.first
    }

    public func nextLeafWindowID(after windowID: UInt32) -> UInt32? {
        guard let node = findLeaf(containing: windowID, from: root) else { return nil }
        return nextLeaf(from: node)?.windowIDs.first
    }

    public func previousLeafWindowID(before windowID: UInt32) -> UInt32? {
        guard let node = findLeaf(containing: windowID, from: root) else { return nil }
        return previousLeaf(from: node)?.windowIDs.first
    }

    public func contains(_ windowID: UInt32) -> Bool {
        findLeaf(containing: windowID, from: root) != nil
    }

    public func area(of windowID: UInt32) -> LayoutRect? {
        if let zoomed = zoomedWindowID, zoomed == windowID {
            return workArea
        }
        updateAreas()
        return findLeaf(containing: windowID, from: root)?.area
    }

    // MARK: - Internals

    private func split(_ leaf: Node, inserting windowID: UInt32) {
        let left = Node()
        let right = Node()
        left.parent = leaf
        right.parent = leaf

        switch childPlacement {
        case .second:
            left.windowIDs = leaf.windowIDs
            right.windowIDs = [windowID]
        case .first:
            right.windowIDs = leaf.windowIDs
            left.windowIDs = [windowID]
        }

        leaf.windowIDs = []
        leaf.left = left
        leaf.right = right
        leaf.split = autoSplit(for: leaf.area)
        leaf.ratio = splitRatio
        assignPairAreas(for: leaf)
    }

    private func autoSplit(for area: LayoutRect) -> BSPSplit {
        // yabai: w >= h → SPLIT_Y (vertical divider), else SPLIT_X
        area.width >= area.height ? .vertical : .horizontal
    }

    private func assignPairAreas(for node: Node) {
        guard let left = node.left, let right = node.right else { return }
        let ratio = min(0.9, max(0.1, node.ratio == 0 ? splitRatio : node.ratio))
        node.ratio = ratio
        let split = node.split == .none ? autoSplit(for: node.area) : node.split
        node.split = split

        switch split {
        case .vertical:
            let leftWidth = (node.area.width - gap) * ratio
            let rightWidth = (node.area.width - gap) * (1 - ratio)
            left.area = LayoutRect(x: node.area.x, y: node.area.y, width: leftWidth, height: node.area.height)
            right.area = LayoutRect(
                x: node.area.x + leftWidth + gap,
                y: node.area.y,
                width: rightWidth,
                height: node.area.height
            )
        case .horizontal:
            let topHeight = (node.area.height - gap) * ratio
            let bottomHeight = (node.area.height - gap) * (1 - ratio)
            left.area = LayoutRect(x: node.area.x, y: node.area.y, width: node.area.width, height: topHeight)
            right.area = LayoutRect(
                x: node.area.x,
                y: node.area.y + topHeight + gap,
                width: node.area.width,
                height: bottomHeight
            )
        case .none:
            break
        }
    }

    private func updateAreas() {
        root.area = workArea
        updateAreas(from: root)
    }

    private func updateAreas(from node: Node) {
        if node.isLeaf { return }
        assignPairAreas(for: node)
        if let left = node.left { updateAreas(from: left) }
        if let right = node.right { updateAreas(from: right) }
    }

    private struct BalanceCounts {
        var vertical: Int
        var horizontal: Int
    }

    @discardableResult
    private func balanceNode(_ node: Node) -> BalanceCounts {
        if node.isLeaf {
            guard let parent = node.parent else {
                return BalanceCounts(vertical: 0, horizontal: 0)
            }
            return BalanceCounts(
                vertical: parent.split == .vertical ? 1 : 0,
                horizontal: parent.split == .horizontal ? 1 : 0
            )
        }

        let leftCounts = balanceNode(node.left!)
        let rightCounts = balanceNode(node.right!)
        var total = BalanceCounts(
            vertical: leftCounts.vertical + rightCounts.vertical,
            horizontal: leftCounts.horizontal + rightCounts.horizontal
        )

        if node.split == .vertical, total.vertical > 0 {
            node.ratio = Double(leftCounts.vertical) / Double(total.vertical)
            total.vertical -= 1
        }
        if node.split == .horizontal, total.horizontal > 0 {
            node.ratio = Double(leftCounts.horizontal) / Double(total.horizontal)
            total.horizontal -= 1
        }

        if let parent = node.parent {
            if parent.split == .vertical { total.vertical += 1 }
            if parent.split == .horizontal { total.horizontal += 1 }
        }
        return total
    }

    private func minDepthLeaf(from node: Node, excludingWindowID: UInt32? = nil) -> Node? {
        var queue: [Node] = [node]
        var index = 0
        while index < queue.count {
            let current = queue[index]
            index += 1
            if current.isLeaf {
                if let excludingWindowID, current.windowIDs.contains(excludingWindowID) {
                    continue
                }
                return current
            }
            if let left = current.left { queue.append(left) }
            if let right = current.right { queue.append(right) }
        }
        return nil
    }

    private func findLeaf(containing windowID: UInt32, from node: Node) -> Node? {
        if node.isLeaf {
            return node.windowIDs.contains(windowID) ? node : nil
        }
        if let left = node.left, let found = findLeaf(containing: windowID, from: left) {
            return found
        }
        if let right = node.right {
            return findLeaf(containing: windowID, from: right)
        }
        return nil
    }

    private func collectFrames(from node: Node, into result: inout [UInt32: LayoutRect]) {
        if node.isLeaf {
            for id in node.windowIDs {
                result[id] = node.area
            }
            return
        }
        if let left = node.left { collectFrames(from: left, into: &result) }
        if let right = node.right { collectFrames(from: right, into: &result) }
    }

    private func collectWindowIDs(from node: Node, into ids: inout [UInt32]) {
        if node.isLeaf {
            ids.append(contentsOf: node.windowIDs)
            return
        }
        if let left = node.left { collectWindowIDs(from: left, into: &ids) }
        if let right = node.right { collectWindowIDs(from: right, into: &ids) }
    }

    private func equalizeNode(_ node: Node, vertical: Bool, horizontal: Bool) {
        if let left = node.left { equalizeNode(left, vertical: vertical, horizontal: horizontal) }
        if let right = node.right { equalizeNode(right, vertical: vertical, horizontal: horizontal) }
        if vertical, node.split == .vertical {
            node.ratio = splitRatio
        }
        if horizontal, node.split == .horizontal {
            node.ratio = splitRatio
        }
    }

    private func rotateNode(_ node: Node, degrees: Int) {
        if (degrees == 90 && node.split == .vertical)
            || (degrees == 270 && node.split == .horizontal)
            || degrees == 180
        {
            let temp = node.left
            node.left = node.right
            node.right = temp
            node.ratio = 1 - node.ratio
        }

        if degrees != 180 {
            switch node.split {
            case .horizontal: node.split = .vertical
            case .vertical: node.split = .horizontal
            case .none: break
            }
        }

        if !node.isLeaf {
            if let left = node.left { rotateNode(left, degrees: degrees) }
            if let right = node.right { rotateNode(right, degrees: degrees) }
        }
    }

    @discardableResult
    private func mirrorNode(_ node: Node, axis: BSPSplit) -> Node {
        if !node.isLeaf, let left = node.left, let right = node.right {
            let mirroredLeft = mirrorNode(left, axis: axis)
            let mirroredRight = mirrorNode(right, axis: axis)
            if node.split == axis {
                node.left = mirroredRight
                node.right = mirroredLeft
                node.left?.parent = node
                node.right?.parent = node
            }
        }
        return node
    }

    private func fenceNode(_ node: Node, direction: YabaiDirection) -> Node? {
        var current: Node? = node.parent
        while let parent = current {
            let matches: Bool
            switch direction {
            case .north:
                matches = parent.split == .horizontal && parent.area.y < node.area.y
            case .west:
                matches = parent.split == .vertical && parent.area.x < node.area.x
            case .south:
                matches = parent.split == .horizontal
                    && (parent.area.y + parent.area.height) > (node.area.y + node.area.height)
            case .east:
                matches = parent.split == .vertical
                    && (parent.area.x + parent.area.width) > (node.area.x + node.area.width)
            }
            if matches { return parent }
            current = parent.parent
        }
        return nil
    }

    private func allLeaves() -> [Node] {
        var leaves: [Node] = []
        collectLeaves(from: root, into: &leaves)
        return leaves
    }

    private func collectLeaves(from node: Node, into leaves: inout [Node]) {
        if node.isLeaf {
            leaves.append(node)
            return
        }
        if let left = node.left { collectLeaves(from: left, into: &leaves) }
        if let right = node.right { collectLeaves(from: right, into: &leaves) }
    }

    private func firstLeaf(from node: Node) -> Node? {
        var current = node
        while !current.isLeaf {
            guard let left = current.left else { return nil }
            current = left
        }
        return current
    }

    private func lastLeaf(from node: Node) -> Node? {
        var current = node
        while !current.isLeaf {
            guard let right = current.right else { return nil }
            current = right
        }
        return current
    }

    private func previousLeaf(from node: Node) -> Node? {
        guard let parent = node.parent else { return nil }
        if parent.left === node {
            return previousLeaf(from: parent)
        }
        guard let left = parent.left else { return nil }
        if left.isLeaf { return left }
        guard let rightOfLeft = left.right else { return lastLeaf(from: left) }
        return lastLeaf(from: rightOfLeft)
    }

    private func nextLeaf(from node: Node) -> Node? {
        guard let parent = node.parent else { return nil }
        if parent.right === node {
            return nextLeaf(from: parent)
        }
        guard let right = parent.right else { return nil }
        if right.isLeaf { return right }
        guard let leftOfRight = right.left else { return firstLeaf(from: right) }
        return firstLeaf(from: leftOfRight)
    }
}
