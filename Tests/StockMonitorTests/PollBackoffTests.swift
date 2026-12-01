import Foundation
import Testing
@testable import StockMonitor

@Suite("Poll backoff after HTTP 429")
struct PollBackoffTests {
    static let now = Date(timeIntervalSince1970: 1_794_929_270)

    static func at(_ seconds: TimeInterval) -> Date { now.addingTimeInterval(seconds) }

    @Test func notCoolingDownAtFirst() {
        let backoff = PollBackoff()
        #expect(!backoff.isCoolingDown(at: Self.now))
        #expect(backoff.retryAt == nil)
    }

    @Test func firstRateLimitPausesForOneMinute() {
        var backoff = PollBackoff()
        backoff.rateLimited(at: Self.now)
        #expect(backoff.retryAt == Self.at(60))
        #expect(backoff.isCoolingDown(at: Self.at(59)))
        #expect(!backoff.isCoolingDown(at: Self.at(60)))
    }

    @Test func cooldownGrowsWithEachRateLimitInARowAndStopsAtFifteenMinutes() throws {
        var backoff = PollBackoff()
        var time = Self.now
        var durations: [TimeInterval] = []
        for _ in 0..<7 {
            backoff.rateLimited(at: time)
            let retryAt = try #require(backoff.retryAt)
            durations.append(retryAt.timeIntervalSince(time))
            time = retryAt
        }
        #expect(durations == [60, 120, 240, 480, 900, 900, 900])
    }

    @Test func rateLimitDuringACooldownCountsAsTheSameOne() {
        var backoff = PollBackoff()
        backoff.rateLimited(at: Self.now)
        // Other polls of the same timer tick fail a moment later.
        backoff.rateLimited(at: Self.at(1))
        backoff.rateLimited(at: Self.at(2))
        #expect(backoff.retryAt == Self.at(60))
        #expect(backoff.strikes == 1)
    }

    @Test func successfulPollSentAfterTheRateLimitClearsIt() {
        var backoff = PollBackoff()
        backoff.rateLimited(at: Self.now)
        backoff.rateLimited(at: Self.at(60))
        backoff.pollSucceeded(startedAt: Self.at(180))
        #expect(backoff == PollBackoff())
        // The next 429 starts over at 1 minute.
        backoff.rateLimited(at: Self.at(300))
        #expect(backoff.retryAt == Self.at(360))
    }

    @Test func successfulPollSentBeforeTheRateLimitDoesNotClearIt() {
        var backoff = PollBackoff()
        backoff.rateLimited(at: Self.now)
        backoff.pollSucceeded(startedAt: Self.at(-1))
        #expect(backoff.isCoolingDown(at: Self.at(1)))
    }

    @Test func refreshNowDuringTheCooldownClearsItWhenItSucceeds() {
        var backoff = PollBackoff()
        backoff.rateLimited(at: Self.now)
        backoff.pollSucceeded(startedAt: Self.at(10))
        #expect(!backoff.isCoolingDown(at: Self.at(11)))
    }
}
