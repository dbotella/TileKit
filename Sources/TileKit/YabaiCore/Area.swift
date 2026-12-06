import Foundation

/// Exact port of yabai `struct area` + directional helpers from `view.c`.
public struct YabaiArea: Equatable, Sendable, Codable {
    public var x: Double
    public var y: Double
    public var w: Double
    public var h: Double

    public init(x: Double, y: Double, w: Double, h: Double) {
        self.x = x
        self.y = y
        self.w = w
        self.h = h
    }

    public init(_ rect: LayoutRect) {
        self.init(x: rect.x, y: rect.y, w: rect.width, h: rect.height)
    }

    public var asLayoutRect: LayoutRect {
        LayoutRect(x: x, y: y, width: w, height: h)
    }

    /// yabai `area_max_point` — inclusive max pixel.
    public var maxPoint: (x: Double, y: Double) {
        (x + w - 1, y + h - 1)
    }

    /// yabai `area_is_in_direction`.
    public func isInDirection(of other: YabaiArea, direction: YabaiDirection) -> Bool {
        let r1 = self
        let r1Max = maxPoint
        let r2 = other
        let r2Max = other.maxPoint

        switch direction {
        case .north where r1Max.y <= r2.y: return false
        case .east where r2Max.x <= r1.x: return false
        case .south where r2Max.y <= r1.y: return false
        case .west where r1Max.x <= r2.x: return false
        default: break
        }

        switch direction {
        case .north, .south:
            return (r2Max.x > r1.x && r2Max.x <= r1Max.x)
                || (r2.x < r1.x && r2Max.x > r1Max.x)
                || (r2.x >= r1.x && r2.x < r1Max.x)
        case .east, .west:
            return (r2Max.y > r1.y && r2Max.y <= r1Max.y)
                || (r2.y < r1.y && r2Max.y > r1Max.y)
                || (r2.y >= r1.y && r2.y < r1Max.y)
        }
    }

    /// yabai `area_distance_in_direction`.
    public func distance(to other: YabaiArea, direction: YabaiDirection) -> Int {
        let r1 = self
        let r1Max = maxPoint
        let r2 = other
        let r2Max = other.maxPoint

        let value: Double
        switch direction {
        case .north:
            value = r2Max.y > r1.y ? r2Max.y - r1.y : r1.y - r2Max.y
        case .east:
            value = r2.x < r1Max.x ? r1Max.x - r2.x : r2.x - r1Max.x
        case .south:
            value = r2.y < r1Max.y ? r1Max.y - r2.y : r2.y - r1Max.y
        case .west:
            value = r2Max.x > r1.x ? r2Max.x - r1.x : r1.x - r2Max.x
        }
        return Int(value.rounded(.towardZero))
    }

    /// yabai `area_make_pair` — SPLIT_Y = vertical divider (left/right).
    public static func makePair(
        split: BSPSplit,
        gap: Double,
        ratio: Double,
        parent: YabaiArea
    ) -> (left: YabaiArea, right: YabaiArea) {
        let ratio = min(0.9, max(0.1, ratio))
        switch split {
        case .vertical:
            let leftWidth = (parent.w - gap) * ratio
            let rightWidth = (parent.w - gap) * (1 - ratio)
            let left = YabaiArea(x: parent.x, y: parent.y, w: Double(Int(leftWidth)), h: parent.h)
            let right = YabaiArea(
                x: parent.x + Double(Int(leftWidth + 0.5)) + gap,
                y: parent.y,
                w: Double(Int(rightWidth)),
                h: parent.h
            )
            return (left, right)
        case .horizontal:
            let topHeight = (parent.h - gap) * ratio
            let bottomHeight = (parent.h - gap) * (1 - ratio)
            let left = YabaiArea(x: parent.x, y: parent.y, w: parent.w, h: Double(Int(topHeight)))
            let right = YabaiArea(
                x: parent.x,
                y: parent.y + Double(Int(topHeight + 0.5)) + gap,
                w: parent.w,
                h: Double(Int(bottomHeight))
            )
            return (left, right)
        case .none:
            return (parent, parent)
        }
    }
}

public enum YabaiAreaNavigation {
    /// Port of yabai tests helper `closest_display_in_direction`.
    public static func closestIndex(
        in areas: [YabaiArea],
        source: Int,
        direction: YabaiDirection
    ) -> Int {
        var bestIndex = -1
        var bestDistance = Int.max
        for index in areas.indices where index != source {
            let sourceArea = areas[source]
            let target = areas[index]
            guard sourceArea.isInDirection(of: target, direction: direction) else { continue }
            let distance = sourceArea.distance(to: target, direction: direction)
            if distance < bestDistance {
                bestIndex = index
                bestDistance = distance
            }
        }
        return bestIndex
    }
}
