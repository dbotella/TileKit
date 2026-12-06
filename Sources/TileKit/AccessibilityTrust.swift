import AppKit
import ApplicationServices
import Foundation

public enum AccessibilityTrust {
    public static func report(prompt: Bool = false) -> AccessibilityReport {
        if prompt {
            let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
        }

        let apiTrusted = AXIsProcessTrusted()
        let probeTrusted = probeCanUseAX()
        let trusted = apiTrusted || probeTrusted

        let detail: String
        if trusted {
            if apiTrusted {
                detail = "Process is trusted for Accessibility."
            } else {
                detail = "Accessibility API responds (AXIsProcessTrusted still false — using live probe)."
            }
        } else {
            detail = "Process is not trusted. Enable TileKit in System Settings → Privacy & Security → Accessibility, then Quit & Relaunch TileKit."
        }
        return AccessibilityReport(trusted: trusted, detail: detail)
    }

    /// Live probe — some rebuild/TCC edge cases leave `AXIsProcessTrusted` sticky-false
    /// while AX calls already work (or the reverse). Prefer “can we talk to AX?”.
    public static func probeCanUseAX() -> Bool {
        let systemWide = AXUIElementCreateSystemWide()
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(
            systemWide,
            kAXFocusedApplicationAttribute as CFString,
            &value
        )
        // Success / no-value / invalid UI element ⇒ API is enabled.
        // API disabled is the definitive denial.
        return error != .apiDisabled
    }

    /// Opens the Accessibility privacy pane (best-effort across macOS versions).
    @discardableResult
    public static func openSystemSettings() -> Bool {
        let candidates = [
            "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility",
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility",
        ]
        for string in candidates {
            if let url = URL(string: string), NSWorkspace.shared.open(url) {
                return true
            }
        }
        return false
    }
}
