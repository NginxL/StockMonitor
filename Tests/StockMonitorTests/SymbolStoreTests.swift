import Foundation
import Testing
@testable import StockMonitor

@Suite("SymbolStore")
struct SymbolStoreTests {
    private static func defaults() -> UserDefaults {
        UserDefaults(suiteName: "SymbolStoreTests-\(UUID().uuidString)")!
    }

    private let saved = ["AAPL", "MSFT"]
    private let launch = ["BZ=F", "BTC-USD", "ETH-USD"]

    @Test func withoutLaunchArgumentChangesAreSaved() {
        let defaults = Self.defaults()
        defaults.set(saved, forKey: SymbolStore.key)
        var store = SymbolStore(defaults: defaults, argumentDomain: [:])
        #expect(!store.isSessionOnly)
        #expect(store.symbols == saved)

        store.symbols = ["MSFT", "AAPL"]
        #expect(defaults.stringArray(forKey: SymbolStore.key) == ["MSFT", "AAPL"])
        // A relaunch reads the saved order.
        #expect(SymbolStore(defaults: defaults, argumentDomain: [:]).symbols == ["MSFT", "AAPL"])
    }

    @Test func launchArgumentListIsUsedForTheRun() {
        let defaults = Self.defaults()
        defaults.set(saved, forKey: SymbolStore.key)
        let store = SymbolStore(defaults: defaults, argumentDomain: [SymbolStore.key: launch])
        #expect(store.isSessionOnly)
        #expect(store.symbols == launch)
    }

    @Test func moveUnderLaunchArgumentShowsButIsNotSaved() throws {
        let defaults = Self.defaults()
        defaults.set(saved, forKey: SymbolStore.key)
        var store = SymbolStore(defaults: defaults, argumentDomain: [SymbolStore.key: launch])

        store.symbols = try #require(SymbolOrder.moving("BTC-USD", .left, in: store.symbols))
        #expect(store.symbols == ["BTC-USD", "BZ=F", "ETH-USD"])
        #expect(defaults.stringArray(forKey: SymbolStore.key) == saved)
    }

    @Test func addAndRemoveUnderLaunchArgumentAreNotSaved() {
        let defaults = Self.defaults()
        defaults.set(saved, forKey: SymbolStore.key)
        var store = SymbolStore(defaults: defaults, argumentDomain: [SymbolStore.key: launch])

        store.symbols.append("GC=F")
        #expect(store.symbols == launch + ["GC=F"])
        store.symbols.removeAll { $0 == "BZ=F" }
        #expect(store.symbols == ["BTC-USD", "ETH-USD", "GC=F"])
        #expect(defaults.stringArray(forKey: SymbolStore.key) == saved)
    }

    @Test func launchArgumentWithNothingSavedLeavesNothingSaved() {
        let defaults = Self.defaults()
        var store = SymbolStore(defaults: defaults, argumentDomain: [SymbolStore.key: launch])
        store.symbols = ["ETH-USD"]
        #expect(defaults.object(forKey: SymbolStore.key) == nil)
    }

    @Test func emptyListFallsBackToDefaultSymbol() {
        let defaults = Self.defaults()
        #expect(SymbolStore(defaults: defaults, argumentDomain: [:]).symbols == SymbolStore.fallback)

        var session = SymbolStore(defaults: defaults, argumentDomain: [SymbolStore.key: launch])
        session.symbols = []
        #expect(session.symbols == SymbolStore.fallback)
    }

    @Test func otherLaunchArgumentsDoNotMakeTheListSessionOnly() {
        let store = SymbolStore(defaults: Self.defaults(), argumentDomain: ["showPercent": true])
        #expect(!store.isSessionOnly)
        #expect(SymbolStore.launchOverride(in: ["showPercent": true]) == nil)
        #expect(SymbolStore.launchOverride(in: [SymbolStore.key: launch]) == launch)
    }
}
