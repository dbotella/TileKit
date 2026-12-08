import Foundation

/// User-chosen apps that TileKit must never tile or place (Rectangle-style Ignore).
/// Matched on CGWindow `ownerName` (display name), not bundle ID.
///
/// Production storage is Application Support (`ignored-apps.json`) so the menu-bar
/// app and `tilekitd` share the same list despite separate UserDefaults domains.
public enum IgnoredAppsStore {
    public static let defaultsKey = "tiling.ignoredOwnerNames"

    public static var sharedFileURL: URL {
        RuntimePaths.supportDirectory.appendingPathComponent("ignored-apps.json")
    }

    public static func ignoredOwnerNames(
        defaults: UserDefaults = .standard,
        fileURL: URL? = nil
    ) -> Set<String> {
        if isIsolatedDefaults(defaults) {
            return namesFromDefaults(defaults)
        }
        return loadShared(migratingFrom: defaults, fileURL: fileURL ?? sharedFileURL)
    }

    public static func isIgnored(
        _ ownerName: String,
        defaults: UserDefaults = .standard,
        fileURL: URL? = nil
    ) -> Bool {
        let trimmed = ownerName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        return ignoredOwnerNames(defaults: defaults, fileURL: fileURL).contains(trimmed)
    }

    public static func setIgnored(
        _ ownerName: String,
        ignored: Bool,
        defaults: UserDefaults = .standard,
        fileURL: URL? = nil
    ) {
        let trimmed = ownerName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let resolvedFile = fileURL ?? sharedFileURL
        var names = ignoredOwnerNames(defaults: defaults, fileURL: fileURL)
        if ignored {
            names.insert(trimmed)
        } else {
            names.remove(trimmed)
        }
        persist(names, defaults: defaults, fileURL: resolvedFile, syncDefaults: fileURL == nil)
    }

    /// Returns the new ignored state after toggling.
    @discardableResult
    public static func toggle(
        _ ownerName: String,
        defaults: UserDefaults = .standard,
        fileURL: URL? = nil
    ) -> Bool {
        let trimmed = ownerName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let next = !isIgnored(trimmed, defaults: defaults, fileURL: fileURL)
        setIgnored(trimmed, ignored: next, defaults: defaults, fileURL: fileURL)
        return next
    }

    // MARK: - Persistence

    private static func isIsolatedDefaults(_ defaults: UserDefaults) -> Bool {
        defaults !== UserDefaults.standard
    }

    private static func namesFromDefaults(_ defaults: UserDefaults) -> Set<String> {
        let raw = defaults.stringArray(forKey: defaultsKey) ?? []
        return Set(raw.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty })
    }

    private static func loadShared(migratingFrom defaults: UserDefaults, fileURL: URL) -> Set<String> {
        if let fromFile = readFile(at: fileURL) {
            return fromFile
        }
        // Only migrate UserDefaults into the real Application Support path.
        guard fileURL.standardizedFileURL == sharedFileURL.standardizedFileURL else {
            return []
        }
        let migrated = namesFromDefaults(defaults)
        if !migrated.isEmpty {
            writeFile(migrated, to: fileURL)
        }
        return migrated
    }

    private static func persist(
        _ names: Set<String>,
        defaults: UserDefaults,
        fileURL: URL,
        syncDefaults: Bool
    ) {
        let sorted = Array(names).sorted()
        if isIsolatedDefaults(defaults) {
            defaults.set(sorted, forKey: defaultsKey)
            return
        }
        writeFile(names, to: fileURL)
        // Keep defaults in sync for older readers / diagnostics.
        if syncDefaults {
            defaults.set(sorted, forKey: defaultsKey)
        }
    }

    private static func readFile(at url: URL) -> Set<String>? {
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let raw = try? JSONDecoder().decode([String].self, from: data)
        else { return nil }
        return Set(raw.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty })
    }

    private static func writeFile(_ names: Set<String>, to url: URL) {
        try? RuntimePaths.ensureSupportDirectory()
        let sorted = Array(names).sorted()
        guard let data = try? JSONEncoder().encode(sorted) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
