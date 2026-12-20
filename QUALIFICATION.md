# JSON 0.1.0 qualification

## Caller-supplied depth candidate

**Ready for architect review · 2026-12-20 UTC.** The additive reader
and writer stack APIs accept an explicit nesting budget bounded by the caller's
integer array. Existing entry points retain the 64-frame limit. Callers must preserve the active external stack contents across operations. Compatibility is source-level: private mode fields change record layout.

The self client exercises a 1,024-frame mixed object/array document, compares
its emitted bytes, parses one byte at a time, checks the 64/65 boundary and
zero budget, and exercises failed calls, retry and independent states. The
original client assertions are retained. The Bosun mutation inventory includes
reader and writer cap regressions alongside the prior implementation faults.
All claims require the gated results and independent review recorded below.

The candidate source revision is
`afe311e25ff912f7e3834872b46dd1e708e7055477ffbffae67bbf135c1c1af8`.
The packed capsule SHA-256 is
`21d9468a9ceba534593ed845e990ff95aa07d2d1412d226a346e0f53e455f7ef`.
The local install and frozen restore passed; comparison of old signatures and
constants passed. Across three compilers, all 114 core gate runs produced their expected outcomes: 81 of 81 product mutations and 9 of 9 wrong expectations were detected, and clean and restored binaries and work trees were identical. Live Jinn replay completed six passing runs with zero live records and six wrong-oracle controls at the intended assertion. Four setup, pack, install and restore records complete the 130 paired records.
See [candidate evidence](evidence/depth/README.md) for input identities,
commands, results and the packed artifact as they are captured.

The compiler identities (SHA-256) were published 1.0.0
`1ad0fb64d32d69ad56d1055f87935aae6462aa99c4d7b04912b751e0f1f65c1f`,
development `3aa349b0659cc8a9b8817384ce71aa049ab5eb01f31b3ee8835b52fa9179e0a5`,
and release candidate `e2d1b3211c5048f73ba2907936ae6e66a2d4dcaf7e8b587de372b989025c73e0`.
Debug, optimized and heap-free are profiles, not separate compilers.

## Pattern disposition

The clients reuse [live prefix](../oberon-ecosystem/patterns/bytes.md#1-live-prefix)
for incremental input and [keep on escape](../oberon-ecosystem/patterns/lifetimes.md#4-keep-on-escape)
for independently retained data. The deep client preserves caller-owned stack
state and exercises one-byte input and output. No new handbook entry is proposed.

## Independent verdict

**Astra · 2026-12-20 UTC · Technically accepted.**

Terra implemented the changes and tests. I reviewed the shared state transitions,
validated the error and retry paths, checked all previous public procedure
signatures and constants and reproduced the candidate from integrated sources.
The new stack API has no library-defined maximum. Keep the same array and
its live entries intact across calls. Recompile clients from source.

The shared [Observer check](evidence/depth/observer.json) passed package,
behaviour, faults and installation against this capsule. The separate
human review is outstanding. This verdict resolves the nesting hold and
does not authorize publication.

## Historical qualification

The previous capsule's acceptance, consumer results, mutation results and Jinn
replay are historical and do not qualify the caller-stack candidate. They are
preserved in the [superseded qualification](../oberon-ecosystem/reviews/stream-superseded/oberon-json/QUALIFICATION.md),
with earlier package evidence retained in [stream](evidence/stream/) and
[Jinn](evidence/jinn/). Publication requires separate authorization.
