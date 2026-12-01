import Foundation

/// Number formatting for prices and changes (see docs/adr/0006).
enum Formatting {
    /// Significant digits kept for prices below 0.01.
    static let smallPriceSignificantDigits = 4
    /// The most decimals any price or change shows. 12 keeps 4 significant
    /// digits down to about 1e-9.
    static let maxDecimals = 12
    /// Shown instead of a value that is not a finite number (NaN or infinity).
    static let missing = "—"

    /// Decimals for a price, from its size:
    /// - 1 or more (and 0): 2 decimals, such as 92.16.
    /// - 0.01 up to 1: 4 decimals, such as 0.1235.
    /// - below 0.01: 4 significant digits, such as 0.00001234, at most `maxDecimals`.
    ///
    /// Below 0.01 the size is taken after rounding to 4 significant digits,
    /// so 0.0099999 counts as 0.0100 (4 decimals), not as 0.0099999.
    static func decimals(forPrice price: Double) -> Int {
        let size = abs(price)
        guard size.isFinite, size > 0, size < 1 else { return 2 }
        guard size < 0.01 else { return 4 }
        let leadingZeros = -Int(log10(size).rounded(.down)) - 1 // 0.00001234 -> 4
        let decimals = leadingZeros + smallPriceSignificantDigits
        // The 4 significant digits as a whole number, such as 1234. Reaching
        // 10000 means rounding carried into the next power of ten, which needs
        // one decimal less (0.00099999 -> 0.001000). This also corrects `log10`
        // landing just below an exact power of ten.
        let digits = (size * pow(10, Double(decimals))).rounded()
        let carried = digits >= pow(10, Double(smallPriceSignificantDigits))
        if carried && leadingZeros <= 2 { return 4 } // rounds to 0.0100: the 0.01 to 1 band
        return min(carried ? decimals - 1 : decimals, maxDecimals)
    }

    /// Price with as many decimals as its size needs (see `decimals(forPrice:)`).
    static func price(_ value: Double, locale: Locale = .current) -> String {
        price(value, decimalsOf: value, locale: locale)
    }

    /// Price shown with the decimals of `reference`, so values listed next to
    /// a symbol's current price (such as its previous close) use the same
    /// precision as that price.
    static func price(_ value: Double, decimalsOf reference: Double, locale: Locale = .current) -> String {
        guard value.isFinite else { return missing }
        let decimals = decimals(forPrice: reference)
        return number(roundedWithoutNegativeZero(value, decimals: decimals), decimals: decimals, locale: locale)
    }

    /// Point change with explicit sign (e.g. +0.26, -1.05), rounded to the
    /// decimals of the symbol's `price`: 2 for prices of 1 or more, more for
    /// low-priced assets, so a small move does not read as "+0.00".
    static func change(_ value: Double, price: Double, locale: Locale = .current) -> String {
        guard value.isFinite else { return missing }
        let decimals = decimals(forPrice: price)
        let rounded = roundedWithoutNegativeZero(value, decimals: decimals)
        return (rounded >= 0 ? "+" : "") + number(rounded, decimals: decimals, locale: locale)
    }

    /// Percent change with 2 decimals and explicit sign (e.g. -0.30%).
    static func percent(_ value: Double) -> String {
        guard value.isFinite else { return missing }
        return String(format: "%+.2f%%", roundedWithoutNegativeZero(value, decimals: 2))
    }

    /// `value` rounded half away from zero. A result of zero is always
    /// positive zero, so nothing reads as "-0.00".
    static func roundedWithoutNegativeZero(_ value: Double, decimals: Int) -> Double {
        let scale = pow(10, Double(decimals))
        let rounded = (value * scale).rounded() / scale
        return rounded == 0 ? 0 : rounded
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
