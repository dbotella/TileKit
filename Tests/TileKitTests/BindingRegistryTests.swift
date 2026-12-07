import Foundation
import Testing
@testable import TileKit

@Suite("BindingRegistry (ADR 029)")
struct BindingRegistryTests {
    @Test("snapshot match requires exact modifier set")
    func snapshotMatch() {
        let snap = BindingSnapshot(chords: [
            CarbonChord(keyCode: 17, control: true, option: true, shift: false, command: false),
            CarbonChord(keyCode: 123, control: true, option: true, shift: false, command: false),
        ])
        #expect(snap.containsCarbonExact(keyCode: 17, control: true, option: true, shift: false, command: false))
        #expect(!snap.containsCarbonExact(keyCode: 17, control: true, option: true, shift: true, command: false))
        #expect(!snap.containsCarbonExact(keyCode: 17, control: false, option: true, shift: false, command: false))
        #expect(snap.containsCarbonExact(keyCode: 123, control: true, option: true, shift: false, command: false))
    }

    @Test("replace publishes a frozen copy readable immediately")
    func atomicReplace() {
        let registry = BindingRegistry()
        #expect(registry.snapshot().chords.isEmpty)

        let first = BindingSnapshot(chords: [
            CarbonChord(keyCode: 17, control: true, option: true, shift: false, command: false),
        ])
        registry.replace(first)
        #expect(registry.snapshot().chords.count == 1)
        #expect(registry.snapshot().containsCarbonExact(
            keyCode: 17, control: true, option: true, shift: false, command: false
        ))

        let second = BindingSnapshot(chords: [
            CarbonChord(keyCode: 123, control: true, option: true, shift: false, command: false),
        ])
        registry.replace(second)
        let read = registry.snapshot()
        #expect(read.chords.count == 1)
        #expect(read.containsCarbonExact(keyCode: 123, control: true, option: true, shift: false, command: false))
        #expect(!read.containsCarbonExact(keyCode: 17, control: true, option: true, shift: false, command: false))
    }

    @Test("publishRegistered keeps only successful outcomes in one replace")
    func publishRegisteredFiltersFailures() {
        let registry = BindingRegistry()
        let t = CarbonChord(keyCode: 17, control: true, option: true)
        let left = CarbonChord(keyCode: 123, control: true, option: true)
        let snap = registry.publishRegistered([
            CarbonRegistrationOutcome(chord: t, status: noErr),
            CarbonRegistrationOutcome(chord: left, status: carbonHotKeyExistsStatus),
        ])
        #expect(snap.chords.count == 1)
        #expect(snap.containsCarbonExact(keyCode: 17, control: true, option: true, shift: false, command: false))
        #expect(!snap.containsCarbonExact(keyCode: 123, control: true, option: true, shift: false, command: false))
        #expect(carbonHotKeyExistsStatus == -9878)
    }
}
