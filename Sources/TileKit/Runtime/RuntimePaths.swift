import Foundation

/// User-local paths for tilekitd (no LaunchAgent auto-install).
public enum RuntimePaths {
    public static var supportDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("TileKit", isDirectory: true)
    }

    public static var socketURL: URL {
        supportDirectory.appendingPathComponent("tilekitd.sock")
    }

    public static var socketPath: String { socketURL.path }

    public static var pidURL: URL {
        supportDirectory.appendingPathComponent("tilekitd.pid")
    }

    public static func ensureSupportDirectory() throws {
        try FileManager.default.createDirectory(at: supportDirectory, withIntermediateDirectories: true)
    }
}
