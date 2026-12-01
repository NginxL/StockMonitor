import Foundation

/// Number formatting for prices and changes (see docs/adr/0006).
enum Formatting {
    /// Significant digits kept for prices below 0.01.
    static let smallPriceSignificantDigits = 4
    /// The most decimals any price or change shows.
    static let maxDecimals = 10

    /// Decimals for a price, from its size:
    /// - 1 or more (and 0): 2 decimals, such as 92.16.
    /// - 0.01 up to 1: 4 decimals, such as 0.1235.
    /// - below 0.01: 4 significant digits, such as 0.00001234, at most `maxDecimals`.
    static func decimals(forPrice price: Double) -> Int {
        let size = abs(price)
        guard size.isFinite, size > 0, size < 1 else { return 2 }
        guard size < 0.01 else { return 4 }
        let leadingZeros = -Int(log10(size).rounded(.down)) - 1 // 0.00001234 -> 4
        return min(leadingZeros + smallPriceSignificantDigits, maxDecimals)
    }

    /// Price with as many decimals as its size needs (see `decimals(forPrice:)`).
    static func price(_ value: Double, locale: Locale = .current) -> String {
        number(value, decimals: decimals(forPrice: value), locale: locale)
    }

    /// Point change with explicit sign (e.g. +0.26, -1.05), rounded to the
    /// decimals of the symbol's `price`: 2 for prices of 1 or more, more for
    /// low-priced assets, so a small move does not read as "+0.00".
    static func change(_ value: Double, price: Double, locale: Locale = .current) -> String {
        let decimals = decimals(forPrice: price)
        let scale = pow(10, Double(decimals))
        var rounded = (value * scale).rounded() / scale
        if rounded == 0 { rounded = 0 } // avoid "-0.00"
        return (rounded >= 0 ? "+" : "") + number(rounded, decimals: decimals, locale: locale)
    }

    /// Percent change with 2 decimals and explicit sign (e.g. -0.30%).
    static func percent(_ value: Double) -> String {
        var rounded = (value * 100).rounded() / 100
        if rounded == 0 { rounded = 0 }
        return String(format: "%+.2f%%", rounded)
    }

    static func number(_ value: Double, decimals: Int, locale: Locale = .current) -> String {
        let f = NumberFormatter()
        f.locale = locale
        f.numberStyle = .decimal
        f.roundingMode = .halfUp // half away from zero, matching `change` (NumberFormatter defaults to half-even)
        f.minimumFractionDigits = decimals
        f.maximumFractionDigits = decimals
        return f.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}
