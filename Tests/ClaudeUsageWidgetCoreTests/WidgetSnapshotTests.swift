import Foundation
import Testing
@testable import ClaudeUsageWidgetCore

@Suite("WidgetSnapshot")
struct WidgetSnapshotTests {
    private let usage = UsageSnapshot(
        buckets: [
            "five_hour": UsageBucket(utilization: 9, resetsAt: Date(timeIntervalSince1970: 1_800_000_000)),
            "seven_day": UsageBucket(utilization: 12, resetsAt: nil),
        ],
        sourceUpdatedAt: Date(timeIntervalSince1970: 1_799_999_000)
    )

    private func tempURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("WidgetSnapshotTests-\(UUID().uuidString).json")
    }

    @Test("every usage state survives the trip through the shared file", arguments: [
        UsageStore.State.loading,
        .ok(UsageSnapshot(buckets: ["five_hour": UsageBucket(utilization: 50, resetsAt: nil)]), fetchedAt: Date(timeIntervalSince1970: 1_800_000_100)),
        .failed(.noCredentials),
        .failed(.unauthorized),
        .failed(.malformedResponse),
        .failed(.rateLimited(retryAfterSeconds: 120)),
        .failed(.rateLimited(retryAfterSeconds: nil)),
        .failed(.network("offline")),
    ])
    func roundTrip(state: UsageStore.State) throws {
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let snapshot = WidgetSnapshot(
            state: state,
            lastSnapshot: usage,
            retryPausedUntil: Date(timeIntervalSince1970: 1_800_000_500),
            serviceStatus: .partialOutage,
            modelBucket: "seven_day_opus"
        )

        try WidgetSnapshotStore.save(snapshot, to: url)

        #expect(WidgetSnapshotStore.load(from: url) == snapshot)
    }

    @Test("a missing or unreadable file loads as nothing")
    func loadMissing() throws {
        let url = tempURL()
        #expect(WidgetSnapshotStore.load(from: url) == nil)

        try Data("not json".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(WidgetSnapshotStore.load(from: url) == nil)
    }

    @Test("live figures are drawn bright")
    func liveFigures() {
        let fresh = UsageSnapshot(buckets: ["five_hour": UsageBucket(utilization: 1, resetsAt: nil)])
        let snapshot = WidgetSnapshot(
            state: .ok(fresh, fetchedAt: Date()),
            lastSnapshot: usage,
            retryPausedUntil: nil,
            serviceStatus: .operational,
            modelBucket: nil
        )
        #expect(snapshot.usage == fresh)
        #expect(snapshot.dimmed == false)
    }

    @Test("a failed refresh keeps the last figures, dimmed")
    func failedKeepsLastFigures() {
        let snapshot = WidgetSnapshot(
            state: .failed(.network("offline")),
            lastSnapshot: usage,
            retryPausedUntil: nil,
            serviceStatus: .operational,
            modelBucket: nil
        )
        #expect(snapshot.usage == usage)
        #expect(snapshot.dimmed == true)
    }

    @Test("the fetch time is known only for a fresh fetch")
    func fetchedAt() {
        let at = Date(timeIntervalSince1970: 1_800_000_100)
        let fresh = WidgetSnapshot(state: .ok(usage, fetchedAt: at), lastSnapshot: usage, retryPausedUntil: nil, serviceStatus: .operational, modelBucket: nil)
        #expect(fresh.fetchedAt == at)

        let failed = WidgetSnapshot(state: .failed(.network("offline")), lastSnapshot: usage, retryPausedUntil: nil, serviceStatus: .operational, modelBucket: nil)
        #expect(failed.fetchedAt == nil)
    }

    @Test("startup with nothing fetched yet is not written out")
    func startupNotPublished() {
        let empty = WidgetSnapshot(state: .loading, lastSnapshot: nil, retryPausedUntil: nil, serviceStatus: .unknown, modelBucket: nil)
        #expect(empty.isWorthPublishing == false)

        let refreshing = WidgetSnapshot(state: .loading, lastSnapshot: usage, retryPausedUntil: nil, serviceStatus: .unknown, modelBucket: nil)
        #expect(refreshing.isWorthPublishing == true)

        let failed = WidgetSnapshot(state: .failed(.noCredentials), lastSnapshot: nil, retryPausedUntil: nil, serviceStatus: .unknown, modelBucket: nil)
        #expect(failed.isWorthPublishing == true)
    }
}
