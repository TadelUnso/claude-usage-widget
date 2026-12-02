import ClaudeUsageWidgetCore
import SwiftUI
import WidgetKit

/// The extension never talks to the network: it renders the last snapshot the
/// app wrote to the App Group container.
struct Entry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, snapshot: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(Entry(date: .now, snapshot: WidgetSnapshotStore.load()))
    }

    /// One entry a minute for the next hour, so the reset countdowns and the
    /// "updated N ago" line keep moving between the app's reloads — and after
    /// the app has quit.
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let now = Date()
        let snapshot = WidgetSnapshotStore.load()
        let entries = (0..<60).map { minute in
            Entry(date: now.addingTimeInterval(Double(minute) * 60), snapshot: snapshot)
        }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(3600))))
    }
}

@main
struct ClaudeUsageWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshotStore.widgetKind, provider: Provider()) { entry in
            PanelView(snapshot: entry.snapshot, now: entry.date)
                // The palette is dark-only, so the panel is too, whatever the
                // system appearance.
                .containerBackground(Theme.panel, for: .widget)
                .environment(\.colorScheme, .dark)
        }
        .configurationDisplayName("Claude Usage")
        .description("Claude Code subscription limits and Claude's service status.")
        .supportedFamilies([.systemSmall])
        // The panel lays out its own 12 pt inset, drawn for the full tile.
        .contentMarginsDisabled()
    }
}
