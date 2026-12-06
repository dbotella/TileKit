import Foundation

/// yabai `DIR_*` (degrees) from `misc/macros.h`.
public enum YabaiDirection: Int, Sendable, Equatable, CaseIterable {
    case north = 0
    case east = 90
    case south = 180
    case west = 270

    public var cliName: String {
        switch self {
        case .north: return "north"
        case .east: return "east"
        case .south: return "south"
        case .west: return "west"
        }
    }

    public static func parse(_ token: String) -> YabaiDirection? {
        switch token.lowercased() {
        case "north", "up": return .north
        case "east", "right": return .east
        case "south", "down": return .south
        case "west", "left": return .west
        default: return nil
        }
    }
}
