import Foundation

/// UserDefaults keys shared by the app shell and the views.
public enum WidgetSettings {
    /// The per-model bucket the third dial is pinned to. Empty or absent means
    /// "let ModelBuckets choose".
    public static let modelBucketKey = "modelBucket"

    public static func modelBucket(in defaults: UserDefaults) -> String? {
        let stored = defaults.string(forKey: modelBucketKey)
        return (stored?.isEmpty ?? true) ? nil : stored
    }
}
