import Foundation

/// Codex delivery overlay: a setting of the app's, on unless the reader
/// turned it off. The app sends it on every `agentOpen`, `agentPrompt`,
/// `agentRegenerate`, and `agentUpdatePolicy`.
/// The worker is another process and never sees the app's UserDefaults, so
/// a missing value there used to leave the overlay on after the switch was
/// closed. Absent on an open is on, so a caller that never heard of it
/// cannot turn it off. Absent on a prompt or policy update leaves the
/// session as it is.
public enum CodexOverlaySwitch {
    public static func enabled(_ setting: Bool?) -> Bool {
        setting != false
    }
}
