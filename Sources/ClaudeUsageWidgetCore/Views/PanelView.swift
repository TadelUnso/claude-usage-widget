import SwiftUI

/// The widget face: a 2x2 grid of dials, with a status line when something
/// needs saying.
///
/// A pure function of the snapshot and the clock, so the WidgetKit extension
/// can render it for any timeline date.
public struct PanelView: View {
    private let snapshot: WidgetSnapshot?
    private let now: Date

    public init(snapshot: WidgetSnapshot?, now: Date) {
        self.snapshot = snapshot
        self.now = now
    }

    public var body: some View {
        GeometryReader { geometry in
            panel(side: min(geometry.size.width, geometry.size.height))
                .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }

    /// Everything scales from the 170 pt design size — the macOS small widget.
    private func panel(side: CGFloat) -> some View {
        let scale = side / 170
        let pad = 12 * scale
        let gap = 10 * scale
        let dialSize = (side - pad * 2 - gap) / 2

        let models = DialModel.all(
            snapshot: snapshot?.usage,
            preferredModelKey: snapshot?.modelBucket,
            now: now
        )
        let dimmed = snapshot?.dimmed ?? true
        let status = snapshot.flatMap {
            StatusLine.text(for: $0.state, now: now, retryUntil: $0.retryPausedUntil)
        }

        return VStack(spacing: gap) {
            HStack(spacing: gap) {
                dial(models[0], dimmed: dimmed, size: dialSize)
                dial(models[1], dimmed: dimmed, size: dialSize)
            }
            HStack(spacing: gap) {
                dial(models[2], dimmed: dimmed, size: dialSize)
                Link(destination: URL(string: "https://status.claude.com")!) {
                    StatusDialView(
                        status: snapshot?.serviceStatus ?? .unknown,
                        size: dialSize,
                        scale: scale,
                        dimmed: false
                    )
                }
            }
        }
        .frame(width: side, height: side)
        .overlay { blockingNotice(BlockingNotice.make(for: snapshot), scale: scale, pad: pad) }
        // The time of the last fetch sits where the four dials meet, so a widget
        // that has stopped updating gives itself away.
        .overlay {
            if let fetchedAt = snapshot?.fetchedAt {
                Text(fetchedAt, style: .time)
                    .font(Theme.caption(scale: scale))
                    .foregroundStyle(Theme.dim)
                    .lineLimit(1)
            }
        }
        .overlay(alignment: .bottom) {
            if let status {
                footer(Text(status), scale: scale)
            }
        }
    }

    private func dial(_ model: DialModel, dimmed: Bool, size: CGFloat) -> some View {
        DialView(
            title: model.title,
            fraction: model.fraction,
            remaining: model.remaining,
            dimmed: dimmed,
            size: size
        )
    }

    /// The line under the dials: only speaks up when something is wrong or stale.
    private func footer(_ text: Text, scale: Double) -> some View {
        text
            .font(Theme.caption(scale: scale))
            .foregroundStyle(Theme.dim)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 8 * scale)
            .padding(.bottom, 2 * scale)
    }

    /// Covers the dials once their figures stop meaning anything, leaving the
    /// instruction and nothing else to read.
    @ViewBuilder
    private func blockingNotice(_ notice: BlockingNotice?, scale: Double, pad: CGFloat) -> some View {
        if let notice {
            VStack(spacing: 5 * scale) {
                Text(notice.title)
                    .font(Theme.value(scale: scale))
                    .foregroundStyle(Theme.text)
                Text(notice.detail)
                    .font(Theme.caption(scale: scale))
                    .foregroundStyle(Theme.dim)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, pad)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // Opaque enough that the dials do not read through: a figure
            // half-visible behind a "this is wrong" notice is worse than none.
            .background(Theme.panel.opacity(0.92))
        }
    }
}
