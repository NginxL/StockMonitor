import Foundation
import Testing
@testable import StockMonitor

@Suite("StreamPolicy")
struct StreamPolicyTests {
    /// Fails the current connection `count` times, letting each reconnect run.
    private func delays(_ count: Int, on policy: inout StreamPolicy) -> [TimeInterval?] {
        (0..<count).map { _ in
            let delay = policy.reconnectDelay(failedIsCurrent: true)
            policy.reconnectCleared()
            return delay
        }
    }

    // MARK: Backoff

    @Test func backoffDoublesUpToSixtySecondsAndStaysThere() {
        var policy = StreamPolicy()
        #expect(delays(9, on: &policy) == [1, 2, 4, 8, 16, 32, 60, 60, 60])
    }

    @Test func messageResetsBackoff() {
        var policy = StreamPolicy()
        _ = delays(4, on: &policy)
        policy.resetBackoff() // a message arrived
        #expect(delays(2, on: &policy) == [1, 2])
    }

    @Test func wakeResetsBackoffFromTheLimit() {
        var policy = StreamPolicy()
        _ = delays(10, on: &policy)
        #expect(policy.backoff == 60)
        policy.resetBackoff() // the Mac woke
        #expect(delays(1, on: &policy) == [1])
    }

    @Test func backoffNeverExceedsSixtyAfterManyFailures() {
        var policy = StreamPolicy()
        _ = delays(200, on: &policy)
        #expect(policy.reconnectDelay(failedIsCurrent: true) == 60)
    }

    @Test func resetWhileReconnectIsPendingKeepsItPendingAndRestartsAtOne() {
        var policy = StreamPolicy()
        _ = delays(1, on: &policy)
        #expect(policy.reconnectDelay(failedIsCurrent: true) == 2)
        policy.resetBackoff() // for example, the Mac woke during the wait
        #expect(policy.isReconnectPending)
        #expect(policy.reconnectDelay(failedIsCurrent: true) == nil)
        policy.reconnectCleared()
        #expect(policy.reconnectDelay(failedIsCurrent: true) == 1)
    }

    // MARK: Reconnect now (wake, network back)

    @Test func networkBackAfterLongOutageReconnectsAtOnceWithInitialBackoff() {
        var policy = StreamPolicy()
        _ = policy.setSymbols(["BTC-USD"])
        _ = delays(10, on: &policy) // offline for over two minutes
        #expect(policy.backoff == 60)
        let reconnect = policy.reconnectNow()
        #expect(reconnect)
        #expect(policy.backoff == 1)
        // If the network is not quite ready yet, the next retry is quick too.
        #expect(delays(2, on: &policy) == [1, 2])
    }

    @Test func reconnectNowWithNoSymbolsDoesNotConnect() {
        var policy = StreamPolicy()
        _ = delays(3, on: &policy)
        let reconnect = policy.reconnectNow()
        #expect(!reconnect)
        #expect(policy.backoff == 1)
    }

    @Test func reconnectNowWhileReconnectIsPendingLeavesItToTheNewConnection() {
        var policy = StreamPolicy()
        _ = policy.setSymbols(["BTC-USD"])
        _ = delays(5, on: &policy)
        #expect(policy.reconnectDelay(failedIsCurrent: true) == 32)
        let reconnect = policy.reconnectNow()
        #expect(reconnect)
        // Connecting cancels the pending 32 s reconnect.
        policy.reconnectCleared()
        #expect(!policy.isReconnectPending)
        // The replaced connection failing afterwards changes nothing.
        #expect(policy.reconnectDelay(failedIsCurrent: false) == nil)
        #expect(policy.reconnectDelay(failedIsCurrent: true) == 1)
    }

    @Test func wakeAndNetworkBackInQuickSuccessionStillStartAtOne() {
        var policy = StreamPolicy()
        _ = policy.setSymbols(["BTC-USD"])
        _ = delays(8, on: &policy)
        let afterWake = policy.reconnectNow() // the Mac woke
        #expect(afterWake)
        policy.reconnectCleared()
        let afterNetwork = policy.reconnectNow() // then Wi-Fi joined
        #expect(afterNetwork)
        policy.reconnectCleared()
        #expect(delays(1, on: &policy) == [1])
    }

    // MARK: Which failures reconnect

    @Test func failureOfAnOlderConnectionIsIgnored() {
        var policy = StreamPolicy()
        #expect(policy.reconnectDelay(failedIsCurrent: false) == nil)
        #expect(!policy.isReconnectPending)
        // The ignored failure does not advance the backoff.
        #expect(policy.reconnectDelay(failedIsCurrent: true) == 1)
    }

    @Test func secondFailureWhileReconnectIsPendingIsIgnored() {
        var policy = StreamPolicy()
        #expect(policy.reconnectDelay(failedIsCurrent: true) == 1)
        #expect(policy.isReconnectPending)
        // For example, a failed ping right after a failed receive.
        #expect(policy.reconnectDelay(failedIsCurrent: true) == nil)
        policy.reconnectCleared()
        #expect(policy.reconnectDelay(failedIsCurrent: true) == 2)
    }

    @Test func olderConnectionFailureWhileReconnectIsPendingChangesNothing() {
        var policy = StreamPolicy()
        #expect(policy.reconnectDelay(failedIsCurrent: true) == 1)
        #expect(policy.reconnectDelay(failedIsCurrent: false) == nil)
        #expect(policy.isReconnectPending)
        #expect(policy.backoff == 2)
    }

    // MARK: Subscriptions

    @Test func firstSymbolsAreAllSubscribed() {
        var policy = StreamPolicy()
        #expect(!policy.shouldConnect)
        let change = policy.setSymbols(["BTC-USD", "AAPL"])
        #expect(change == .init(subscribe: ["BTC-USD", "AAPL"], unsubscribe: []))
        #expect(policy.symbols == ["BTC-USD", "AAPL"])
        #expect(policy.shouldConnect)
    }

    @Test func changingSymbolsSubscribesAddedAndUnsubscribesRemoved() {
        var policy = StreamPolicy()
        _ = policy.setSymbols(["BTC-USD", "AAPL", "BZ=F"])
        let change = policy.setSymbols(["AAPL", "ETH-USD", "MSFT"])
        #expect(change.subscribe == ["ETH-USD", "MSFT"])
        #expect(change.unsubscribe == ["BTC-USD", "BZ=F"])
        #expect(policy.symbols == ["AAPL", "ETH-USD", "MSFT"])
    }

    @Test func reorderingSymbolsChangesNoSubscriptions() {
        var policy = StreamPolicy()
        _ = policy.setSymbols(["BTC-USD", "AAPL"])
        let change = policy.setSymbols(["AAPL", "BTC-USD"])
        #expect(change.isEmpty)
        #expect(policy.symbols == ["AAPL", "BTC-USD"])
    }

    @Test func removingEverySymbolUnsubscribesAllAndStopsConnecting() {
        var policy = StreamPolicy()
        _ = policy.setSymbols(["BTC-USD", "AAPL"])
        let change = policy.setSymbols([])
        #expect(change == .init(subscribe: [], unsubscribe: ["BTC-USD", "AAPL"]))
        #expect(!policy.shouldConnect)
    }

    @Test func duplicateSymbolsAreSentOnce() {
        var policy = StreamPolicy()
        let change = policy.setSymbols(["AAPL", "AAPL"])
        #expect(change.subscribe == ["AAPL"])
    }

    @Test func sameSymbolsAgainChangeNoSubscriptions() {
        var policy = StreamPolicy()
        _ = policy.setSymbols(["BTC-USD", "ES=F"])
        #expect(policy.setSymbols(["BTC-USD", "ES=F"]).isEmpty)
    }

    @Test func removedThenReAddedSymbolIsSubscribedAgain() {
        var policy = StreamPolicy()
        _ = policy.setSymbols(["BTC-USD", "ETH-USD"])
        #expect(policy.setSymbols(["BTC-USD"]) == .init(subscribe: [], unsubscribe: ["ETH-USD"]))
        #expect(policy.setSymbols(["BTC-USD", "ETH-USD"]) == .init(subscribe: ["ETH-USD"], unsubscribe: []))
    }

    @Test func duplicateInPreviousSymbolsIsUnsubscribedOnce() {
        var policy = StreamPolicy()
        _ = policy.setSymbols(["AAPL", "AAPL", "BZ=F"])
        #expect(policy.setSymbols(["BZ=F"]).unsubscribe == ["AAPL"])
    }
}
