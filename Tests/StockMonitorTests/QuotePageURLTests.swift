import Foundation
import Testing
@testable import StockMonitor

/// The "Open in Yahoo Finance" menu item (issue #57).
@Suite("Quote page URL")
struct QuotePageURLTests {
    @Test(arguments: [
        ("AAPL", "https://finance.yahoo.com/quote/AAPL"),
        ("BZ=F", "https://finance.yahoo.com/quote/BZ%3DF"),
        ("^GSPC", "https://finance.yahoo.com/quote/%5EGSPC"),
        ("BTC-USD", "https://finance.yahoo.com/quote/BTC-USD"),
    ])
    func buildsTheQuotePageURL(symbol: String, expected: String) {
        #expect(QuoteService.quotePageURL(symbol).absoluteString == expected)
    }

    @Test(arguments: ["AAPL", "BZ=F", "^GSPC", "BTC-USD"])
    func encodesTheSymbolLikeTheChartURL(symbol: String) {
        let page = QuoteService.quotePageURL(symbol).absoluteString
        let chart = QuoteService.chartURL(symbol, range: "1d").absoluteString
        let encoded = String(page.dropFirst("https://finance.yahoo.com/quote/".count))
        #expect(chart.contains("/chart/\(encoded)?"))
    }

    @Test func keepsASlashInsideTheSymbolSegment() {
        #expect(QuoteService.quotePageURL("A/B").absoluteString == "https://finance.yahoo.com/quote/A%2FB")
    }
}
