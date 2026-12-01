# 18. Back off polling after HTTP 429

Date: 2026-12-01

## Status

Accepted. Builds on [0003](0003-yahoo-finance-as-quote-source.md), [0005](0005-websocket-streaming-with-polling-fallback.md) and [0011](0011-mark-stale-quotes.md).

## Context

Every poll timer tick sends one request for each symbol that is due, all at once. When Yahoo answers HTTP 429 (too many requests), the app recorded "HTTP 429" and sent the same requests again on the next tick, which can be 15 seconds later. That keeps the app over Yahoo's limit and works against 0003's goal of keeping requests low (issue #59).

## Decision

- When any poll gets HTTP 429, pause scheduled polls of every symbol for a cool-down. The rate limit applies to the app as a whole, not to one symbol, so the pause does too.
- The cool-down grows with each 429 in a row: 1, 2, 4 and 8 minutes, then 15 minutes from then on. A 429 that arrives while a cool-down is running changes nothing, because the polls of one tick run together and can fail together.
- The cool-down counts from when the failing burst was sent, not from when the 429 arrived, and a tick within 1 second of its end counts as due. So when a scheduled poll got the 429, the timer tick one cool-down later polls again, and that is the time the menu shows.
- A successful poll ends the cool-down and resets the sequence, unless that poll was sent before the 429 arrived. A success from the same burst does not show that Yahoo accepts requests again. "Sent before" is decided by a running poll number, not by the wall clock, so a forced poll's success always ends the cool-down.
- A pause never lasts longer than its cool-down. If the wall clock is set back so that more than the whole cool-down seems left, the pause counts as over. The sequence is kept, so another 429 starts the next, longer cool-down.
- A forced poll (Refresh Now, wake, network recovery) skips the cool-down. It is a single burst the user or the system asked for, and its success ends the cool-down early.
- The rule lives in the pure `PollBackoff` type, used only by `TickerState`, which returns no symbols from `symbolsToPoll(force: false)` during a cool-down. `AppDelegate` keeps its poll loop unchanged and only passes the failure time.
- A 429 is summarized as "rate limited". While the cool-down runs, the failing symbol's menu shows "Last error: rate limited, retrying at <time>".
- Streaming is not affected: ticks keep arriving and updating tickers during a cool-down, and they do not end it.

## Consequences

- After a 429, the app sends no scheduled polls for at least a minute, and for at most 15 minutes at a time while Yahoo keeps refusing.
- Polled (non-streaming) symbols can turn stale during a long cool-down. Only the symbol whose own poll got the 429 says "rate limited" in its menu. The others show "Stale: last update …" without a reason.
- The poll timer keeps ticking during a cool-down, so polls resume at the first tick at or after its end. That is the time shown when the 429 came from a scheduled poll and the cool-down is a whole number of intervals (always true for the 15 second, 30 second and 1 minute intervals). After a 429 from a forced poll, or with the 5 minute interval, polls resume up to one interval after the time shown.
- Setting the wall clock back during a cool-down ends it early. That costs at most one extra burst.
- Baseline history requests (0014) are not paused. They run about once a day per symbol, so they add little load.
- Batching several symbols into one request would cut requests further, but needs a different endpoint and would revisit 0003.
