import Foundation
import Testing
@testable import TileKit

@Suite("Menu presentation")
struct MenuPresentationTests {
    private let area = LayoutRect(x: 0, y: 0, width: 1440, height: 900)

    private func window(
        id: UInt32 = 7,
        owner: String = "Claude",
        title: String? = "Revue TileKit",
        frame: LayoutRect
    ) -> WindowInfo {
        WindowInfo(
            id: id,
            pid: 42,
            ownerName: owner,
            title: title,
            layer: 0,
            isOnscreen: true,
            frame: RectDTO(x: frame.x, y: frame.y, width: frame.width, height: frame.height),
            spaceIDs: [1],
            onCurrentSpace: true,
            eligibility: .eligible,
            exclusionReason: nil
        )
    }

    @Test("builds desk, current window, paving current then suggestions")
    func pavingStructure() {
        let current = window(frame: RectangleSnap.frame(for: .leftHalf, in: area))
        let presentation = MenuPresentation.build(
            deskTitle: "Bureau 4",
            deskState: .managed(kind: .bsp),
            windowCount: 3,
            currentWindow: current,
            currentSource: .frontmost,
            candidates: [current],
            activeKind: .bsp,
            pavingSuggestions: [.bsp, .mainLeft, .quarters, .centerMain],
            pavingLabels: [
                .bsp: "BSP · Claude principale",
                .mainLeft: "Claude à gauche · 60 %",
                .quarters: "Quarts",
                .centerMain: "Claude au centre",
            ],
            workArea: area,
            deskManaged: true,
            showPlacement: true,
            language: .french
        )

        #expect(presentation.desk.title.contains("Bureau 4"))
        #expect(presentation.desk.isManaged)
        #expect(presentation.currentWindow?.ownerName == "Claude")
        #expect(presentation.currentWindow?.source == .frontmost)
        #expect(presentation.paving.current?.kind == .bsp)
        #expect(presentation.paving.current?.label == "BSP · Claude principale")
        #expect(presentation.paving.suggestions.map(\.kind) == [.mainLeft, .quarters, .centerMain])
        #expect(presentation.paving.suggestions.map(\.rank) == [1, 2, 3])
        #expect(!presentation.paving.suggestions.contains(where: { $0.kind == .bsp }))
    }

    @Test("unmanaged desk keeps Non pavé in tiling and window count in the headline")
    func unmanagedPaving() {
        let current = window(frame: area)
        let presentation = MenuPresentation.build(
            deskTitle: "Bureau 1",
            deskState: .untiled,
            windowCount: 2,
            currentWindow: current,
            currentSource: .zorder,
            candidates: [current],
            activeKind: nil,
            pavingSuggestions: [.mainLeft, .columns],
            pavingLabels: [
                .mainLeft: "Claude à gauche · 60 %",
                .columns: "Colonnes",
            ],
            workArea: area,
            deskManaged: false,
            showPlacement: true,
            language: .french
        )

        #expect(presentation.desk.headline == "Bureau 1 · 2 fenêtres")
        #expect(!presentation.desk.headline.localizedCaseInsensitiveContains("pavé"))
        #expect(!presentation.desk.headline.localizedCaseInsensitiveContains("untiled"))
        #expect(presentation.paving.current == nil)
        #expect(presentation.paving.untiledLabel == "Non pavé")
        #expect(presentation.paving.suggestions.count == 2)
        #expect(presentation.placement.currentAction == .maximize)
        #expect(presentation.placement.sectionTitle.contains("Placement"))
    }

    @Test("placement excludes current and names the window")
    func placementSuggestions() {
        let current = window(frame: RectangleSnap.frame(for: .leftHalf, in: area))
        let presentation = MenuPresentation.build(
            deskTitle: "Bureau 2",
            deskState: .untiled,
            windowCount: 1,
            currentWindow: current,
            currentSource: .frontmost,
            candidates: [current],
            activeKind: nil,
            pavingSuggestions: [.mainLeft],
            pavingLabels: [.mainLeft: "Claude à gauche · 60 %"],
            workArea: area,
            deskManaged: false,
            showPlacement: true,
            language: .french
        )

        #expect(presentation.placement.currentAction == .leftHalf)
        #expect(presentation.placement.currentLabel == "Moitié gauche · actuelle")
        #expect(!presentation.placement.currentLabel.contains("("))
        #expect(!presentation.placement.suggestions.map(\.action).contains(.leftHalf))
        #expect(presentation.placement.suggestions.first?.action == .rightHalf)
        #expect(presentation.placement.suggestions.first?.label == "Moitié droite")
        #expect(!presentation.placement.suggestions.contains(where: { $0.label.contains("½") }))
        #expect(presentation.placement.windowOwnerName == "Claude")
    }

    @Test("English untiled headline uses window count, not untiled")
    func englishUntiledHeadline() {
        let presentation = MenuPresentation.build(
            deskTitle: "Desktop 5",
            deskState: .untiled,
            windowCount: 3,
            currentWindow: nil,
            currentSource: .zorder,
            candidates: [],
            activeKind: nil,
            pavingSuggestions: [],
            pavingLabels: [:],
            workArea: area,
            deskManaged: false,
            showPlacement: false,
            language: .english
        )
        #expect(presentation.desk.headline == "Desktop 5 · 3 windows")
        #expect(presentation.paving.untiledLabel == "Not tiled")
    }

    @Test("managed placement section uses detach wording")
    func managedPlacementTitle() {
        let current = window(frame: RectangleSnap.frame(for: .rightHalf, in: area))
        let presentation = MenuPresentation.build(
            deskTitle: "Bureau 3",
            deskState: .managed(kind: .columns),
            windowCount: 2,
            currentWindow: current,
            currentSource: .pin,
            candidates: [current],
            activeKind: .columns,
            pavingSuggestions: [.rows],
            pavingLabels: [
                .columns: "Colonnes",
                .rows: "Rangées",
            ],
            workArea: area,
            deskManaged: true,
            showPlacement: true,
            language: .french
        )

        #expect(presentation.placement.sectionTitle.lowercased().contains("détacher"))
        #expect(presentation.placement.suggestions.allSatisfy { suggestion in
            PlacementSuggestionRanker.isManagedCompatible(suggestion.action)
        })
    }

    @Test("missing window still builds paving and hides placement actions")
    func noWindow() {
        let presentation = MenuPresentation.build(
            deskTitle: "Bureau 9",
            deskState: .untiled,
            windowCount: 0,
            currentWindow: nil,
            currentSource: .zorder,
            candidates: [],
            activeKind: nil,
            pavingSuggestions: [],
            pavingLabels: [:],
            workArea: area,
            deskManaged: false,
            showPlacement: true,
            language: .french
        )

        #expect(presentation.currentWindow == nil)
        #expect(presentation.placement.available == false)
        #expect(presentation.placement.suggestions.isEmpty)
    }
}
