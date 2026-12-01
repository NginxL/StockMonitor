# 6. Change baseline and rounding

Date: 2026-11-17

## Status

Accepted. Extended by [0014](0014-configurable-comparison-period-per-symbol.md), which lets each symbol measure its change against the close one week to one year ago. The previous close below remains the 1D baseline.

Amended on 2026-12-01 ([#56](https://github.com/orlandofua/StockMonitor/issues/56)): prices below 0.01 keep 4 significant digits (at most 12 decimals), and the point change and the other prices in the menu use the same decimals as its symbol's current price.

## Context

The badge shows how much the price has moved. That needs a baseline and a display format. Early builds showed values such as `-0.2600`, because the formatter used 4 decimals for any number below 1 (a rule meant for low-priced assets). Subtracting floating-point prices also produces noise such as `-0.25999999`.

## Decision

- The change is measured against the **previous close**, as in the Stocks app: `change = price - previousClose`, `changePercent = change / previousClose * 100`.
- The point change is rounded to the **same number of decimals as its symbol's price** (standard rounding, half away from zero) and shown with an explicit sign, for example `+0.26` or `-1.05` for a price of 1 or more, and `+0.0030` for a price of 0.50.
- The percent change is shown to 2 decimals with a sign, for example `-0.30%`. The menu toggles the badge between point and percent change.
- The number of decimals comes from the size of the price:
  - 1 or more (and 0): 2 decimals, for example `92.16`.
  - 0.01 up to 1: 4 decimals, for example `0.1235`.
  - Below 0.01: 4 significant digits, for example `0.00001234` or `0.001235`, with at most 12 decimals. A cap of 12 keeps 4 significant digits down to about 1e-9, where some crypto tokens trade.
  - The size is taken after rounding to 4 significant digits, so a price that rounds up across a power of ten keeps 4 significant digits: `0.0099999` shows as `0.0100` and `0.00099999` as `0.001000`.
- Other prices in a symbol's menu (the previous close and the period's close) use the decimals of the symbol's **current price**, so the menu never mixes precisions.
- A zero result never shows a minus sign (`0.00`, not `-0.00`). A value that is not a finite number (NaN or infinity) shows as `—`.
- The badge is green when the change is zero or more, and red when it is below zero.

## Consequences

- Changes read consistently regardless of size.
- Small moves on low-priced assets stay visible: a change of 0.003 on a price of 0.50 shows as `+0.0030`, not `+0.00`. A move smaller than the price's last shown decimal still shows as zero.
- Prices and changes for assets below 0.01 can be up to 14 characters long, so their tickers are wider.
- Prices below about 5e-13 show as zero.
- Prices of 1 or more, and their changes, look exactly as before.
- If the stream reports a different baseline than the poll, the poll's previous close wins, so the badge does not jump between sources.
