import Testing
@testable import ClaudeUsageWidgetCore
import Foundation

@Suite("BlockingNotice")
struct BlockingNoticeTests {
    static let now = Date(timeIntervalSince1970: 1_785_348_000)
    static let snapshot = UsageSnapshot(buckets: ["five_hour": UsageBucket(utilization: 1, resetsAt: nil)])

    @Test("an expired web session asks for a fresh Claude.ai sign-in")
    func coversUnauthorized() {
        let notice = BlockingNotice.make(for: .failed(.unauthorized))
        #expect(notice == BlockingNotice(title: "Session expired", detail: "Sign in to Claude.ai again"))
    }

    @Test("no credentials at all asks for a sign-in")
    func coversNoCredentials() {
        let notice = BlockingNotice.make(for: .failed(.noCredentials))
        #expect(notice == BlockingNotice(title: "Not signed in", detail: "Use the menu to sign in to Claude.ai"))
    }

    @Test("a widget the app has never written to asks for the app to be opened")
    func coversMissingSnapshot() {
        let notice = BlockingNotice.make(for: nil as WidgetSnapshot?)
        #expect(notice == BlockingNotice(title: "No data yet", detail: "Open Claude Usage Widget"))
    }

    @Test("a written snapshot is judged by its usage state")
    func followsSnapshotState() {
        let expired = WidgetSnapshot(state: .failed(.unauthorized), lastSnapshot: nil, retryPausedUntil: nil, serviceStatus: .unknown, modelBucket: nil)
        #expect(BlockingNotice.make(for: expired) == BlockingNotice.make(for: .failed(.unauthorized)))

        let fine = WidgetSnapshot(state: .ok(Self.snapshot, fetchedAt: Self.now), lastSnapshot: nil, retryPausedUntil: nil, serviceStatus: .unknown, modelBucket: nil)
        #expect(BlockingNotice.make(for: fine) == nil)
    }

    @Test("states whose dials still mean something stay uncovered")
    func leavesUsableStatesAlone() {
        #expect(BlockingNotice.make(for: .loading) == nil)
        #expect(BlockingNotice.make(for: .ok(Self.snapshot, fetchedAt: Self.now)) == nil)
        #expect(BlockingNotice.make(for: .failed(.network("HTTP 500"))) == nil)
        #expect(BlockingNotice.make(for: .failed(.malformedResponse)) == nil)
    }

    @Test("the notice and the status line never speak at once")
    func doesNotDoubleUpWithTheStatusLine() {
        let states: [UsageStore.State] = [
            .loading,
            .ok(Self.snapshot, fetchedAt: Self.now),
            .failed(.noCredentials),
            .failed(.unauthorized),
            .failed(.malformedResponse),
            .failed(.network("HTTP 500")),
        ]
        for state in states {
            let notice = BlockingNotice.make(for: state)
            let line = StatusLine.text(for: state, now: Self.now)
            #expect(notice == nil || line == nil, "both spoke for \(state)")
        }
    }
}
