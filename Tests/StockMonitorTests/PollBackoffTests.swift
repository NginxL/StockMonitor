import Foundation
import Testing
@testable import StockMonitor

@Suite("Poll backoff after HTTP 429")
struct PollBackoffTests {
    static let now = Date(timeIntervalSince1970: 1_794_929_270)

    static func at(_ seconds: TimeInterval) -> Date { now.addingTimeInterval(seconds) }

    /// A 429 that arrives at `seconds`, for a poll sent at the same time.
    static func rateLimited(_ backoff: inout PollBackoff, at seconds: TimeInterval, lastPollSent: Int = 1) {
        backoff.rateLimited(sentAt: at(seconds), at: at(seconds), lastPollSent: lastPollSent)
    }

    @Test func notCoolingDownAtFirst() {
        let backoff = PollBackoff()
        #expect(!backoff.isCoolingDown(at: Self.now))
        #expect(backoff.retryAt == nil)
    }

    @Test func firstRateLimitPausesForOneMinute() {
        var backoff = PollBackoff()
        Self.rateLimited(&backoff, at: 0)
        #expect(backoff.retryAt == Self.at(60))
        #expect(backoff.isCoolingDown(at: Self.now))
        #expect(backoff.isCoolingDown(at: Self.at(58.9)))
        #expect(!backoff.isCoolingDown(at: Self.at(60)))
    }

    @Test func cooldownCountsFromWhenTheFailingPollWasSent() {
        var backoff = PollBackoff()
        // Sent at 0, the 429 arrives 0.4 s later.
        backoff.rateLimited(sentAt: Self.now, at: Self.at(0.4), lastPollSent: 1)
        #expect(backoff.retryAt == Self.at(60))
    }

    @Test func tickSlightlyBeforeRetryAtIsDue() {
        var backoff = PollBackoff()
        Self.rateLimited(&backoff, at: 0)
        // The timer tick one cool-down later fires a few milliseconds early.
        #expect(!backoff.isCoolingDown(at: Self.at(59.995)))
        #expect(!backoff.isCoolingDown(at: Self.at(59)))
        #expect(backoff.isCoolingDown(at: Self.at(58.9)))
    }

    @Test func cooldownGrowsWithEachRateLimitInARowAndStopsAtFifteenMinutes() throws {
        var backoff = PollBackoff()
        var time = Self.now
        var durations: [TimeInterval] = []
        for _ in 0..<7 {
            backoff.rateLimited(sentAt: time, at: time, lastPollSent: 1)
            let retryAt = try #require(backoff.retryAt)
            durations.append(retryAt.timeIntervalSince(time))
            time = retryAt
        }
        #expect(durations == [60, 120, 240, 480, 900, 900, 900])
    }

    @Test func rateLimitDuringACooldownCountsAsTheSameOne() {
        var backoff = PollBackoff()
        Self.rateLimited(&backoff, at: 0)
        // Other polls of the same timer tick fail a moment later.
        backoff.rateLimited(sentAt: Self.now, at: Self.at(1), lastPollSent: 3)
        backoff.rateLimited(sentAt: Self.now, at: Self.at(2), lastPollSent: 3)
        #expect(backoff.retryAt == Self.at(60))
        #expect(backoff.strikes == 1)
    }

    @Test func successfulPollSentAfterTheRateLimitClearsIt() {
        var backoff = PollBackoff()
        Self.rateLimited(&backoff, at: 0, lastPollSent: 1)
        Self.rateLimited(&backoff, at: 60, lastPollSent: 2)
        backoff.pollSucceeded(pollNumber: 3)
        #expect(backoff == PollBackoff())
        // The next 429 starts over at 1 minute.
        Self.rateLimited(&backoff, at: 300, lastPollSent: 4)
        #expect(backoff.retryAt == Self.at(360))
    }

    @Test func successfulPollSentBeforeTheRateLimitDoesNotClearIt() {
        var backoff = PollBackoff()
        Self.rateLimited(&backoff, at: 0, lastPollSent: 2)
        backoff.pollSucceeded(pollNumber: 2)
        backoff.pollSucceeded(pollNumber: 1)
        #expect(backoff.isCoolingDown(at: Self.at(1)))
    }

    @Test func refreshNowDuringTheCooldownClearsItWhenItSucceeds() {
        var backoff = PollBackoff()
        Self.rateLimited(&backoff, at: 0, lastPollSent: 1)
        backoff.pollSucceeded(pollNumber: 2)
        #expect(!backoff.isCoolingDown(at: Self.at(11)))
    }

    @Test func clockSetBackAfterTheRateLimitEndsThePause() {
        var backoff = PollBackoff()
        Self.rateLimited(&backoff, at: 0)
        // 70 s later, but the clock now reads an hour earlier.
        #expect(!backoff.isCoolingDown(at: Self.at(70 - 3600)))
        // A clock that moved back while the request was in flight still pauses
        // for exactly the cool-down from the 429.
        var inFlight = PollBackoff()
        inFlight.rateLimited(sentAt: Self.now, at: Self.at(-3600), lastPollSent: 1)
        #expect(inFlight.retryAt == Self.at(-3600 + 60))
        #expect(inFlight.isCoolingDown(at: Self.at(-3600 + 30)))
    }

    @Test func clockSetBackKeepsTheStrikeCount() throws {
        var backoff = PollBackoff()
        Self.rateLimited(&backoff, at: 0)
        // The clock steps back an hour and the next scheduled poll gets 429 too.
        Self.rateLimited(&backoff, at: 70 - 3600, lastPollSent: 2)
        let retryAt = try #require(backoff.retryAt)
        #expect(retryAt.timeIntervalSince(Self.at(70 - 3600)) == 120)
    }
}
