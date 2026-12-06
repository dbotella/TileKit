import Foundation

public enum LayoutSketchAxis: String, Sendable, Equatable {
    case horizontal
    case vertical
}

/// Binary space partition built by successive cuts (idea 9 — draw the layout).
public struct LayoutSketch: Equatable, Sendable {
    public indirect enum Node: Equatable, Sendable {
        case leaf
        case split(axis: LayoutSketchAxis, ratio: Double, first: Node, second: Node)
    }

    public private(set) var root: Node

    public init(root: Node = .leaf) {
        self.root = root
    }

    public var leafCount: Int {
        countLeaves(root)
    }

    /// Cut `leafIndex` (0-based DFS) along `axis` at `ratio` (first pane share).
    public mutating func cut(
        axis: LayoutSketchAxis,
        ratio: Double = 0.5,
        leafIndex: Int = 0
    ) {
        let r = min(0.85, max(0.15, ratio))
        root = cutNode(root, axis: axis, ratio: r, target: leafIndex, counter: 0).node
    }

    public func frames(in area: LayoutRect, gap: Double = 8) -> [LayoutRect] {
        collectFrames(root, in: area, gap: gap)
    }

    public func nearestIntent() -> LayoutIntent? {
        switch root {
        case .leaf:
            return nil
        case .split(let axis, let ratio, let first, let second):
            if case .leaf = first, case .leaf = second {
                return axis == .vertical
                    ? .equal(axis: .horizontal)
                    : .equal(axis: .vertical)
            }
            return .bsp(ratio: ratio)
        }
    }

    private func countLeaves(_ node: Node) -> Int {
        switch node {
        case .leaf: return 1
        case .split(_, _, let a, let b): return countLeaves(a) + countLeaves(b)
        }
    }

    private func cutNode(
        _ node: Node,
        axis: LayoutSketchAxis,
        ratio: Double,
        target: Int,
        counter: Int
    ) -> (node: Node, counter: Int) {
        switch node {
        case .leaf:
            if counter == target {
                return (.split(axis: axis, ratio: ratio, first: .leaf, second: .leaf), counter + 1)
            }
            return (.leaf, counter + 1)
        case .split(let a, let r, let first, let second):
            let left = cutNode(first, axis: axis, ratio: ratio, target: target, counter: counter)
            let right = cutNode(second, axis: axis, ratio: ratio, target: target, counter: left.counter)
            return (.split(axis: a, ratio: r, first: left.node, second: right.node), right.counter)
        }
    }

    private func collectFrames(_ node: Node, in area: LayoutRect, gap: Double) -> [LayoutRect] {
        switch node {
        case .leaf:
            return [area]
        case .split(let axis, let ratio, let first, let second):
            switch axis {
            case .vertical:
                let w = area.width * ratio
                let left = LayoutRect(x: area.x, y: area.y, width: w, height: area.height)
                let right = LayoutRect(
                    x: area.x + w + gap,
                    y: area.y,
                    width: max(0, area.width - w - gap),
                    height: area.height
                )
                return collectFrames(first, in: left, gap: gap) + collectFrames(second, in: right, gap: gap)
            case .horizontal:
                let h = area.height * ratio
                let top = LayoutRect(
                    x: area.x,
                    y: area.y + area.height - h,
                    width: area.width,
                    height: h
                )
                let bottom = LayoutRect(
                    x: area.x,
                    y: area.y,
                    width: area.width,
                    height: max(0, area.height - h - gap)
                )
                return collectFrames(first, in: top, gap: gap) + collectFrames(second, in: bottom, gap: gap)
            }
        }
    }
}
