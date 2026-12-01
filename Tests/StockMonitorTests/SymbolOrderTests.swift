import Testing
@testable import StockMonitor

@Suite("SymbolOrder")
struct SymbolOrderTests {
    private let symbols = ["AAPL", "BZ=F", "BTC-USD"]

    @Test func moveLeftSwapsWithThePreviousSymbol() {
        #expect(SymbolOrder.moving("BZ=F", .left, in: symbols) == ["BZ=F", "AAPL", "BTC-USD"])
        #expect(SymbolOrder.moving("BTC-USD", .left, in: symbols) == ["AAPL", "BTC-USD", "BZ=F"])
    }

    @Test func moveRightSwapsWithTheNextSymbol() {
        #expect(SymbolOrder.moving("AAPL", .right, in: symbols) == ["BZ=F", "AAPL", "BTC-USD"])
        #expect(SymbolOrder.moving("BZ=F", .right, in: symbols) == ["AAPL", "BTC-USD", "BZ=F"])
    }

    @Test func firstSymbolCannotMoveLeft() {
        #expect(SymbolOrder.moving("AAPL", .left, in: symbols) == nil)
        #expect(!SymbolOrder.canMove("AAPL", .left, in: symbols))
        #expect(SymbolOrder.canMove("AAPL", .right, in: symbols))
    }

    @Test func lastSymbolCannotMoveRight() {
        #expect(SymbolOrder.moving("BTC-USD", .right, in: symbols) == nil)
        #expect(!SymbolOrder.canMove("BTC-USD", .right, in: symbols))
        #expect(SymbolOrder.canMove("BTC-USD", .left, in: symbols))
    }

    @Test func middleSymbolCanMoveBothWays() {
        #expect(SymbolOrder.canMove("BZ=F", .left, in: symbols))
        #expect(SymbolOrder.canMove("BZ=F", .right, in: symbols))
    }

    @Test func singleSymbolCannotMove() {
        #expect(!SymbolOrder.canMove("AAPL", .left, in: ["AAPL"]))
        #expect(!SymbolOrder.canMove("AAPL", .right, in: ["AAPL"]))
    }

    @Test func unknownSymbolCannotMove() {
        #expect(SymbolOrder.moving("MSFT", .left, in: symbols) == nil)
        #expect(SymbolOrder.moving("MSFT", .right, in: symbols) == nil)
        #expect(!SymbolOrder.canMove("MSFT", .right, in: []))
    }

    @Test func movingLeftThenRightRestoresTheOrder() throws {
        let moved = try #require(SymbolOrder.moving("BZ=F", .left, in: symbols))
        #expect(SymbolOrder.moving("BZ=F", .right, in: moved) == symbols)
    }
}
