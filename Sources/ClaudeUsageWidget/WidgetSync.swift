import ClaudeUsageWidgetCore
import Foundation
import Observation
import WidgetKit

/// Hands the stores' state to the WidgetKit extension: writes the shared
/// snapshot and asks WidgetKit to redraw whenever something the widget shows
/// has changed.
@MainActor
final class WidgetSync {
    private let store: UsageStore
    private let statusStore: StatusStore
    private var lastWritten: WidgetSnapshot?
    private var defaultsObserver: NSObjectProtocol?

    init(store: UsageStore, statusStore: StatusStore) {
        self.store = store
        self.statusStore = statusStore
    }

    func start() {
        track()
        // The model-limit choice lives in UserDefaults, outside observation.
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.publish() }
        }
    }

    /// Observation fires once per registration, so each change re-arms it.
    private func track() {
        withObservationTracking {
            publish()
        } onChange: { [weak self] in
            Task { @MainActor in self?.track() }
        }
    }

    private func publish() {
        let snapshot = WidgetSnapshot(
            state: store.state,
            lastSnapshot: store.lastSnapshot,
            retryPausedUntil: store.retryPausedUntil,
            serviceStatus: statusStore.status,
            modelBucket: WidgetSettings.modelBucket(in: .standard)
        )
        // Unrelated defaults writes land here too; only a real change is worth
        // spending one of WidgetKit's reloads on.
        guard snapshot.isWorthPublishing, snapshot != lastWritten else { return }
        do {
            try WidgetSnapshotStore.save(snapshot)
            lastWritten = snapshot
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshotStore.widgetKind)
        } catch {
            NSLog("Claude Usage Widget: could not write the widget snapshot: \(error)")
        }
    }
}
