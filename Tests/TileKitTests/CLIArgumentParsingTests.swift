import Testing
@testable import TileKit

@Suite("CLI argument parsing")
struct CLIArgumentParsingTests {

    @Test("parses version command")
    func parsesVersion() throws {
        let command = try TilectlCommand.parse(["version"])
        #expect(command == .version(json: false))
    }

    @Test("parses version with --json")
    func parsesVersionJSON() throws {
        let command = try TilectlCommand.parse(["version", "--json"])
        #expect(command == .version(json: true))
    }

    @Test("parses doctor")
    func parsesDoctor() throws {
        let command = try TilectlCommand.parse(["doctor"])
        #expect(command == .doctor(json: false))
    }

    @Test("parses displays")
    func parsesDisplays() throws {
        let command = try TilectlCommand.parse(["displays", "--json"])
        #expect(command == .displays(json: true))
    }

    @Test("parses spaces")
    func parsesSpaces() throws {
        let command = try TilectlCommand.parse(["spaces"])
        #expect(command == .spaces(json: false))
    }

    @Test("parses windows")
    func parsesWindows() throws {
        let command = try TilectlCommand.parse(["windows"])
        #expect(command == .windows(json: false))
    }

    @Test("parses status")
    func parsesStatus() throws {
        let command = try TilectlCommand.parse(["status", "--json"])
        #expect(command == .status(json: true))
    }

    @Test("parses layouts")
    func parsesLayouts() throws {
        let command = try TilectlCommand.parse(["layouts"])
        #expect(command == .layouts(json: false))
    }

    @Test("parses preview with ratio")
    func parsesPreview() throws {
        let command = try TilectlCommand.parse(["preview", "main-left", "--ratio", "0.65", "--json"])
        #expect(
            command == .preview(
                PreviewOptions(kind: .mainLeft, json: true, ratio: 0.65, gap: nil, mainApp: nil)
            )
        )
    }

    @Test("parses apply --main for primary app")
    func parsesMainApp() throws {
        let command = try TilectlCommand.parse([
            "apply", "main-left", "--dynamic", "--main", "Cursor", "--ratio", "0.65",
        ])
        #expect(
            command == .apply(
                ApplyOptions(
                    kind: .mainLeft,
                    once: false,
                    dynamic: true,
                    json: false,
                    ratio: 0.65,
                    gap: nil,
                    mainApp: "Cursor"
                )
            )
        )
    }

    @Test("parses preview grid")
    func parsesPreviewGrid() throws {
        let command = try TilectlCommand.parse(["preview", "grid", "--gap", "8"])
        #expect(command == .preview(PreviewOptions(kind: .grid, json: false, ratio: nil, gap: 8)))
    }

    @Test("parses apply grid --once")
    func parsesApplyOnce() throws {
        let command = try TilectlCommand.parse(["apply", "grid", "--once"])
        #expect(command == .apply(ApplyOptions(kind: .grid, once: true, json: false, ratio: nil, gap: nil)))
    }

    @Test("apply without --once fails")
    func applyRequiresOnce() {
        #expect(throws: TilectlParseError.missingOnceFlag) {
            try TilectlCommand.parse(["apply", "bsp"])
        }
    }

    @Test("parses undo")
    func parsesUndo() throws {
        let command = try TilectlCommand.parse(["undo"])
        #expect(command == .undo(json: false, list: false, id: nil))
    }

    @Test("parses undo --list and --id")
    func parsesUndoListAndID() throws {
        #expect(try TilectlCommand.parse(["undo", "--list"]) == .undo(json: false, list: true, id: nil))
        #expect(
            try TilectlCommand.parse(["undo", "--id", "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE"])
                == .undo(json: false, list: false, id: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")
        )
    }

    @Test("parses profiles and profile show")
    func parsesProfiles() throws {
        #expect(try TilectlCommand.parse(["profiles"]) == .profiles(json: false))
        #expect(try TilectlCommand.parse(["profile", "show", "development"]) == .profileShow(name: "development", json: false))
        #expect(try TilectlCommand.parse(["profile", "apply", "research", "--json"]) == .profileApply(name: "research", json: true))
    }

    @Test("parses help")
    func parsesHelp() throws {
        let command = try TilectlCommand.parse(["--help"])
        #expect(command == .help)
    }

    @Test("rejects unknown command")
    func rejectsUnknown() {
        #expect(throws: TilectlParseError.self) {
            try TilectlCommand.parse(["explode"])
        }
    }
}
