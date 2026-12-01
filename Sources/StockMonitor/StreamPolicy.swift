import Foundation

/// The stream's reconnect and subscription rules, kept free of sockets and
/// timers so they can be tested (see docs/adr/0005).
///
/// `QuoteStream` owns the `URLSessionWebSocketTask` and the timers, and asks
/// this policy what to do: how long to wait before reconnecting, whether a
/// failure should cause a reconnect at all, and which symbols to subscribe to
/// or unsubscribe from when the list changes.
struct StreamPolicy {
    /// Which symbols to subscribe to and unsubscribe from on a live connection.
    struct SubscriptionChange: Equatable {
        var subscribe: [String] = []
        var unsubscribe: [String] = []

        var isEmpty: Bool { subscribe.isEmpty && unsubscribe.isEmpty }
    }

    static let initialBackoff: TimeInterval = 1
    static let maxBackoff: TimeInterval = 60

    /// The full list of symbols the stream should carry.
    private(set) var symbols: [String] = []
    /// The delay the next reconnect will wait.
    private(set) var backoff: TimeInterval = StreamPolicy.initialBackoff
    /// Whether a reconnect is already scheduled.
    private(set) var isReconnectPending = false

    /// Replaces the symbol list and returns what changed, in list order.
    ///
    /// On a live connection the caller sends the change. Otherwise it
    /// connects, which subscribes to all of `symbols`.
    mutating func setSymbols(_ newSymbols: [String]) -> SubscriptionChange {
        let previous = symbols
        let old = Set(previous)
        let new = Set(newSymbols)
        symbols = newSymbols
        return SubscriptionChange(
            subscribe: Self.unique(newSymbols.filter { !old.contains($0) }),
            unsubscribe: Self.unique(previous.filter { !new.contains($0) })
        )
    }

    /// Whether there is anything to connect for.
    var shouldConnect: Bool { !symbols.isEmpty }

    /// Called when a connection fails. Returns the delay to wait before
    /// reconnecting, or nil if no reconnect should be scheduled: the failure
    /// came from an older connection, or a reconnect is already pending.
    /// Each scheduled reconnect doubles the next delay, up to `maxBackoff`.
    mutating func reconnectDelay(failedIsCurrent: Bool) -> TimeInterval? {
        guard failedIsCurrent, !isReconnectPending else { return nil }
        isReconnectPending = true
        let delay = backoff
        backoff = min(backoff * 2, Self.maxBackoff)
        return delay
    }

    /// Called when a pending reconnect runs or is cancelled.
    mutating func reconnectCleared() {
        isReconnectPending = false
    }

    /// Called when a message arrives, and by `reconnectNow()`: the next failure
    /// waits the initial delay again.
    mutating func resetBackoff() {
        backoff = Self.initialBackoff
    }

    /// Called when the Mac wakes or the network comes back. Any wait from
    /// failures while offline is dropped, so the caller should reconnect now
    /// instead of waiting out a backoff of up to `maxBackoff`. Returns whether
    /// to reconnect: only if there are symbols to stream.
    mutating func reconnectNow() -> Bool {
        resetBackoff()
        return shouldConnect
    }

    private static func unique(_ list: [String]) -> [String] {
        var seen = Set<String>()
        return list.filter { seen.insert($0).inserted }
    }
}
