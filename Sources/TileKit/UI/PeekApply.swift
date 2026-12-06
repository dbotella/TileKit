import Foundation

/// Quasimode glance: move windows for a look, restore without touching undo history.
public enum PeekApply {
    /// Snapshot eligible windows on the current Space.
    public static func snapshotFrames() -> [UInt32: (pid: pid_t, frame: LayoutRect)] {
        let report = WindowDiscovery.discover()
        let eligible = report.windows.filter {
            $0.eligibility == .eligible && ($0.onCurrentSpace == true || $0.onCurrentSpace == nil)
        }
        return Dictionary(uniqueKeysWithValues: eligible.map {
            ($0.id, (pid: $0.pid, frame: LayoutRect(
                x: $0.frame.x, y: $0.frame.y, width: $0.frame.width, height: $0.frame.height
            )))
        })
    }

    @discardableResult
    public static func move(
        targets: [UInt32: LayoutRect],
        pids: [UInt32: pid_t]
    ) -> Int {
        var ok = 0
        for (id, frame) in targets {
            guard let pid = pids[id] else { continue }
            if WindowFrameApplicator.apply(windowID: id, pid: pid, frame: frame).success {
                ok += 1
            }
        }
        return ok
    }

    @discardableResult
    public static func restore(
        snapshot: [UInt32: (pid: pid_t, frame: LayoutRect)]
    ) -> Int {
        var ok = 0
        for (id, entry) in snapshot {
            if WindowFrameApplicator.apply(windowID: id, pid: entry.pid, frame: entry.frame).success {
                ok += 1
            }
        }
        return ok
    }

    /// Build proposed frames from a live preview report.
    public static func targets(from report: PreviewReport) -> [UInt32: LayoutRect] {
        Dictionary(uniqueKeysWithValues: report.entries.map { ($0.windowID, $0.proposed) })
    }

    public static func pids(from report: PreviewReport) -> [UInt32: pid_t] {
        let windows = WindowDiscovery.discover().windows
        let byID = Dictionary(uniqueKeysWithValues: windows.map { ($0.id, $0.pid) })
        return Dictionary(uniqueKeysWithValues: report.entries.compactMap { entry in
            guard let pid = byID[entry.windowID] else { return nil }
            return (entry.windowID, pid)
        })
    }
}
