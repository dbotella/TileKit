import Foundation
import Testing
@testable import TileKit

@Suite("Window ops CLI parsing")
struct WindowOpsParsingTests {
    @Test("parses directional focus and cycle")
    func focus() throws {
        #expect(try WindowOpsService.parseAction(["focus", "east"]) == .focus(.east))
        #expect(try WindowOpsService.parseAction(["focus", "next"]) == .focusNext)
        #expect(try WindowOpsService.parseAction(["focus", "prev"]) == .focusPrev)
        #expect(
            try TilectlCommand.parse(["window", "focus", "west"])
                == .windowOp(.focus(.west), json: false, apply: true, once: false, target: WindowTarget())
        )
    }

    @Test("parses mutate ops")
    func mutate() throws {
        #expect(try WindowOpsService.parseAction(["swap", "north"]) == .swap(.north))
        #expect(try WindowOpsService.parseAction(["warp", "east"]) == .warp(.east))
        #expect(try WindowOpsService.parseAction(["rotate", "90"]) == .rotate(degrees: 90))
        #expect(try WindowOpsService.parseAction(["balance"]) == .balance)
        #expect(try WindowOpsService.parseAction(["equalize"]) == .equalize)
        #expect(try WindowOpsService.parseAction(["mirror", "vertical"]) == .mirrorVertical)
        #expect(try WindowOpsService.parseAction(["zoom"]) == .zoom)
        #expect(try WindowOpsService.parseAction(["ratio", "0.65"]) == .ratio(0.65))
        #expect(try WindowOpsService.parseAction(["main"]) == .main(pinOnly: false))
        #expect(try WindowOpsService.parseAction(["main", "--pin-only"]) == .main(pinOnly: true))
        #expect(try WindowOpsService.parseAction(["promote"]) == .main(pinOnly: false))
    }

    @Test("dry-run once and targeting flags")
    func flags() throws {
        let dry = try TilectlCommand.parse(["window", "swap", "east", "--dry-run", "--json"])
        #expect(dry == .windowOp(.swap(.east), json: true, apply: false, once: false, target: WindowTarget()))
        let once = try TilectlCommand.parse(["window", "warp", "west", "--once"])
        #expect(once == .windowOp(.warp(.west), json: false, apply: true, once: true, target: WindowTarget()))
        let targeted = try TilectlCommand.parse(["window", "--app", "Ghostty", "--title", "x", "main"])
        guard case .windowOp(let action, _, _, _, let target) = targeted else {
            Issue.record("expected windowOp")
            return
        }
        #expect(action == .main(pinOnly: false))
        #expect(target.app == "Ghostty")
        #expect(target.title == "x")
    }

    @Test("parses tilectl main")
    func mainCommand() throws {
        #expect(try TilectlCommand.parse(["main"]) == .main(json: false, clear: false))
        #expect(try TilectlCommand.parse(["main", "clear", "--json"]) == .main(json: true, clear: true))
    }

    @Test("WindowOpIPC round-trips actions")
    func ipcPayload() throws {
        let actions: [WindowOpsAction] = [
            .focus(.east), .focusNext, .swap(.north), .warp(.west),
            .rotate(degrees: 90), .balance, .mirrorVertical, .ratio(0.65),
            .main(pinOnly: true), .mainClear,
        ]
        for action in actions {
            let payload = WindowOpIPC(action: action)
            #expect(try payload.toAction() == action)
        }
    }
}
