import AppKit

/// A purr you feel rather than hear, on trackpads with haptic feedback. The
/// finger that does the petting is already on the trackpad.
struct Purr {
    private var next = 0.0

    /// Call on every frame while the cat is being petted.
    mutating func hum(at time: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        guard time >= next else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
        // Breathes: a hum, then a short gap.
        next = time + (time.truncatingRemainder(dividingBy: 1.5) < 1.1 ? 0.055 : 0.3)
    }
}
