import Foundation

/// Pauses scheduled polls after Yahoo answers HTTP 429 (too many requests),
/// so the app stops sending the same burst of requests on every timer tick
/// (issue #59, docs/adr/0018).
///
/// The cool-down grows with each 429 in a row (`steps`) and ends for good with
/// the next successful poll sent after the 429. Every function takes the
/// current time as a parameter, so tests can pass any clock they like. Meant
/// to be used only from `TickerState`.
struct PollBackoff: Equatable {
    /// How long each cool-down lasts: the first 429 pauses for 1 minute, the
    /// next one in a row for 2, then 4 and 8, and 15 minutes from then on.
    static let steps: [TimeInterval] = [60, 120, 240, 480, 900]

    /// A poll due this close to `retryAt` counts as due. Timer ticks one
    /// cool-down after the failing burst can fire a few milliseconds early,
    /// and must not miss the end of the pause by a whole interval.
    static let dueTolerance: TimeInterval = 1

    /// How many cool-downs in a row have started since the last successful poll.
    private(set) var strikes = 0
    /// How long the current cool-down lasts.
    private(set) var duration: TimeInterval?
    /// When the current cool-down ends, by the local clock.
    private(set) var retryAt: Date?
    /// The number of the last poll sent when the current cool-down started.
    /// Polls with this number or lower were sent before the 429 arrived.
    private(set) var lastPollBefore: Int?

    /// Whether scheduled polls are paused at `now`.
    ///
    /// The pause never lasts longer than its cool-down: when more than the
    /// whole cool-down is left, the wall clock was set back after the 429,
    /// and the pause counts as over. Polls within `dueTolerance` of
    /// `retryAt` are due.
    func isCoolingDown(at now: Date) -> Bool {
        guard let retryAt, let duration else { return false }
        let remaining = retryAt.timeIntervalSince(now)
        return remaining > Self.dueTolerance && remaining <= duration
    }

    /// A poll got HTTP 429 at local time `now`.
    ///
    /// - Parameters:
    ///   - sentAt: when the failing poll was sent. The cool-down counts from
    ///     then, so it ends at the timer tick one cool-down after that burst.
    ///   - lastPollSent: the number of the latest poll sent so far, from
    ///     any burst.
    ///
    /// Starts the next, longer cool-down. A 429 that arrives while a cool-down
    /// is already running changes nothing: all polls of one timer tick run at
    /// once, so several of them can fail together, and that counts as one 429.
    mutating func rateLimited(sentAt: Date, at now: Date, lastPollSent: Int) {
        guard !isCoolingDown(at: now) else { return }
        let duration = Self.steps[min(strikes, Self.steps.count - 1)]
        strikes += 1
        self.duration = duration
        // `min` keeps the pause within its cool-down if the clock moved back
        // while the request was in flight.
        retryAt = min(sentAt, now).addingTimeInterval(duration)
        lastPollBefore = lastPollSent
    }

    /// The poll with number `pollNumber` succeeded.
    ///
    /// Clears the cool-down, unless the poll was sent before the latest 429
    /// arrived: such a poll was sent in the same burst, so its success does not
    /// show that Yahoo accepts requests again. Poll numbers only grow, so this
    /// holds even when the wall clock moves.
    mutating func pollSucceeded(pollNumber: Int) {
        if let lastPollBefore, pollNumber <= lastPollBefore { return }
        self = PollBackoff()
    }
}
