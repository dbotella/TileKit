import Carbon.HIToolbox
import CoreGraphics
import Foundation
import TileKit

/// Resolves wheel key *labels*.
/// Bindings always use physical ANSI WASD keycodes.
enum WheelKeyboardLayout {
    static func currentChrome(
        disposition: KeyboardDisposition = KeyboardDispositionStore.load(),
        language: TileKitLanguage = AppLanguageStore.resolved()
    ) -> WheelKeyChrome {
        KeyboardDispositionStore.resolvedChrome(
            disposition: disposition,
            language: language,
            liveFromTIS: resolveFromTIS()
        )
    }

    /// Locale default disposition chrome (Settings preview).
    static func disposition(for language: TileKitLanguage) -> WheelKeyChrome {
        language.keyboardChrome
    }

    private static func resolveFromTIS() -> WheelKeyChrome? {
        guard
            let up = glyph(for: CGKeyCode(kVK_ANSI_W)),
            let left = glyph(for: CGKeyCode(kVK_ANSI_A)),
            let down = glyph(for: CGKeyCode(kVK_ANSI_S)),
            let right = glyph(for: CGKeyCode(kVK_ANSI_D))
        else {
            return nil
        }
        return WheelKeyChrome(
            up: up.uppercased(),
            left: left.uppercased(),
            down: down.uppercased(),
            right: right.uppercased(),
            center: "␣"
        )
    }

    private static func glyph(for keyCode: CGKeyCode) -> String? {
        guard
            let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
            let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else {
            return nil
        }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
        return data.withUnsafeBytes { buffer -> String? in
            guard let layoutPtr = buffer.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else {
                return nil
            }
            var deadKeyState: UInt32 = 0
            var chars = [UniChar](repeating: 0, count: 4)
            var length = 0
            let status = UCKeyTranslate(
                layoutPtr,
                keyCode,
                UInt16(kUCKeyActionDisplay),
                0,
                UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysBit),
                &deadKeyState,
                chars.count,
                &length,
                &chars
            )
            guard status == noErr, length > 0 else { return nil }
            let string = String(utf16CodeUnits: chars, count: length)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return string.isEmpty ? nil : string
        }
    }
}
