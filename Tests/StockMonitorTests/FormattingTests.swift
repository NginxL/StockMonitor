import Foundation
import Testing
@testable import StockMonitor

@Suite("Formatting")
struct FormattingTests {
    static let us = Locale(identifier: "en_US")

    @Test(arguments: [
        (-0.25999999, "-0.26"),   // float noise from subtracting prices
        (-0.28, "-0.28"),
        (0.125, "+0.13"),         // half rounds away from zero
        (-0.125, "-0.13"),
        (0.004, "+0.00"),
        (-0.004, "+0.00"),        // no "-0.00"
        (0, "+0.00"),
        (1234.5, "+1,234.50"),
        (-105.058594, "-105.06"),
    ])
    func changeRoundsToTwoDecimals(_ value: Double, _ expected: String) {
        #expect(Formatting.change(value, price: 92.16, locale: Self.us) == expected)
    }

    @Test(arguments: [
        (0.003, 0.5, "+0.0030"),                 // was "+0.00" on a price below 1
        (-0.00004, 0.5, "+0.0000"),              // no "-0.0000"
        (-0.012345, 0.05, "-0.0123"),
        (0.00000012, 0.00001234, "+0.00000012"), // same 8 decimals as the price
        (-0.000000016, 0.00001234, "-0.00000002"), // rounds at the 8th decimal
        (0.003, 92.16, "+0.00"),                 // prices of 1 or more keep 2 decimals
        (0.003, 0, "+0.00"),
    ])
    func changeFollowsThePriceDecimals(_ value: Double, _ price: Double, _ expected: String) {
        #expect(Formatting.change(value, price: price, locale: Self.us) == expected)
    }

    @Test(arguments: [
        (92.16, "92.16"),
        (64296.121094, "64,296.12"),
        (0.12346, "0.1235"),      // low-priced assets keep 4 decimals
        (0.5, "0.5000"),
        (0, "0.00"),
        (1, "1.00"),
    ])
    func priceDecimals(_ value: Double, _ expected: String) {
        #expect(Formatting.price(value, locale: Self.us) == expected)
    }

    @Test(arguments: [
        (0.00001234, "0.00001234"),  // was "0.0000"
        (0.0012345, "0.001235"),     // 4 significant digits
        (0.005, "0.005000"),
        (0.0099, "0.009900"),
        (0.01, "0.0100"),            // 0.01 up to 1 keeps 4 decimals
        (0.000000001234, "0.0000000012"), // capped at 10 decimals
        (-0.00001234, "-0.00001234"),
    ])
    func priceBelowOneCentKeepsFourSignificantDigits(_ value: Double, _ expected: String) {
        #expect(Formatting.price(value, locale: Self.us) == expected)
    }

    @Test(arguments: [
        (100.0, 2), (1.0, 2), (0.0, 2), (0.99, 4), (0.01, 4),
        (0.0099, 6), (0.001, 6), (0.00001234, 8), (1e-12, 10),
        (Double.nan, 2), (Double.infinity, 2),
    ])
    func decimalsForPrice(_ price: Double, _ expected: Int) {
        #expect(Formatting.decimals(forPrice: price) == expected)
    }

    @Test(arguments: [
        (-0.2999, "-0.30%"),
        (1.234, "+1.23%"),
        (-0.001, "+0.00%"),
        (0, "+0.00%"),
    ])
    func percentRoundsToTwoDecimals(_ value: Double, _ expected: String) {
        #expect(Formatting.percent(value) == expected)
    }
}
