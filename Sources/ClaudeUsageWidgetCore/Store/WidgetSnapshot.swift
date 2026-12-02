import Foundation

/// Everything the WidgetKit extension needs to draw the panel.
///
/// The extension never touches the network or the Claude.ai session: the app
/// fetches, writes one of these to the shared App Group container, and asks
/// WidgetKit to reload. The raw store state travels rather than pre-rendered
/// text, so the widget derives its countdowns and "updated N ago" line from its
/// own timeline dates and they keep moving while the app is idle.
public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public let state: UsageStore.State
    public let lastSnapshot: UsageSnapshot?
    public let retryPausedUntil: Date?
    public let serviceStatus: ServiceStatus
    /// The menu's model-limit choice; nil lets `ModelBuckets` pick.
    public let modelBucket: String?

    public init(
        state: UsageStore.State,
        lastSnapshot: UsageSnapshot?,
        retryPausedUntil: Date?,
        serviceStatus: ServiceStatus,
        modelBucket: String?
    ) {
        self.state = state
        self.lastSnapshot = lastSnapshot
        self.retryPausedUntil = retryPausedUntil
        self.serviceStatus = serviceStatus
        self.modelBucket = modelBucket
    }

    /// The figures to draw: the live ones, or the last good ones.
    public var usage: UsageSnapshot? {
        if case let .ok(snapshot, _) = state { return snapshot }
        return lastSnapshot
    }

    /// When the figures on screen were fetched. Shown in the footer so a
    /// widget that stopped updating gives itself away.
    public var fetchedAt: Date? {
        if case let .ok(_, fetchedAt) = state { return fetchedAt }
        return nil
    }

    /// Anything but a fresh fetch dims the dials.
    public var dimmed: Bool {
        if case .ok = state { return false }
        return true
    }

    /// A launching app knows nothing yet. Writing that out would blank a widget
    /// that still holds the previous run's figures, labelled with their age.
    public var isWorthPublishing: Bool {
        !(state == .loading && lastSnapshot == nil)
    }
}

/// The snapshot file in the App Group container both bundles can reach.
public enum WidgetSnapshotStore {
    /// Team-prefixed, which is what lets a Developer ID app use an App Group
    /// without a provisioning profile.
    public static let appGroup = "857G9GD9Z3.com.sbezbabnykh.claude-usage-widget"
    public static let widgetKind = "ClaudeUsageWidget"

    public static var defaultURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appendingPathComponent("snapshot.json")
    }

    public static func save(_ snapshot: WidgetSnapshot, to url: URL? = defaultURL) throws {
        guard let url else { throw CocoaError(.fileNoSuchFile) }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        try encoder.encode(snapshot).write(to: url, options: .atomic)
    }

    public static func load(from url: URL? = defaultURL) -> WidgetSnapshot? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }
}
