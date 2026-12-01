import Foundation

/// Pauses scheduled polls after Yahoo answers HTTP 429 (too many requests),
/// so the app stops sending the same burst of requests on every timer tick
/// (issue #59, docs/adr/0018).
///
/// The cool-down grows with each 429 in a row (`steps`) and ends for good with
/// the next successful poll. Every function takes the current time as a
/// parameter, so tests can pass any clock they like. Meant to be used only
/// from `TickerState`.
struct PollBackoff: Equatable {
    /// How long each cool-down lasts: the first 429 pauses for 1 minute, the
    /// next one in a row for 2, then 4 and 8, and 15 minutes from then on.
    static let steps: [TimeInterval] = [60, 120, 240, 480, 900]

    /// How many cool-downs in a row have started since the last successful poll.
    private(set) var strikes = 0
    /// When the current cool-down started, by the local clock.
    private(set) var startedAt: Date?
    /// When the current cool-down ends, by the local clock.
    private(set) var retryAt: Date?

    /// Whether scheduled polls are paused at `now`.
    func isCoolingDown(at now: Date) -> Bool {
        guard let retryAt else { return false }
        return now < retryAt
    }

    /// A poll got HTTP 429 at local time `now`.
    ///
    /// Starts the next, longer cool-down. A 429 that arrives while a cool-down
    /// is already running changes nothing: all polls of one timer tick run at
    /// once, so several of them can fail together, and that counts as one 429.
    mutating func rateLimited(at now: Date) {
        guard !isCoolingDown(at: now) else { return }
        let duration = Self.steps[min(strikes, Self.steps.count - 1)]
        strikes += 1
        startedAt = now
        retryAt = now.addingTimeInterval(duration)
    }

    /// A poll that started at local time `pollStartedAt` succeeded.
    ///
    /// Clears the cool-down, unless the poll started before the latest 429
    /// arrived: such a poll was sent in the same burst, so its success does not
    /// show that Yahoo accepts requests again.
    mutating func pollSucceeded(startedAt pollStartedAt: Date) {
        if let startedAt, pollStartedAt < startedAt { return }
        self = PollBackoff()
    }
}
