# @oberon/json

What is planned and not done. What the library does belongs in its README.

- Schemas, comments, canonical output, a document tree and conversion of
  numbers stay out of this package: they belong in layers on top of it.
- `MaxDepth`, the 64 frames a reader and writer hold inside themselves for
  `Reset` and `Init`, is kept for the 0.1.0 interface. Every reader and writer
  carries them, also one given a stack. Whether a later version keeps the
  inline frames is the owner's decision; see LIMITS.md#inline-depth.

## Oberon Patterns

Reused, nothing new to add to the handbook. The reader keeps the start of an
unfinished token in the caller's scratch between refills
([live prefix](../oberon-ecosystem/patterns/bytes.md#1-live-prefix)). Each
writer call checks the whole token before it stages any of it
([preflight and commit](../oberon-ecosystem/patterns/bytes.md#3-preflight-and-commit)),
and `Pull` lets a short output be resumed without writing a byte twice
([reverse communication](../oberon-ecosystem/patterns/transfer.md#7-reverse-communication)).
The JSON Lines client, `examples/lines`, copies the selected value before
scratch is reused and reports it only once the line has proved valid
([pending value, then admission](../oberon-ecosystem/patterns/ingestion.md#18-pending-value-then-admission)),
the sequence Olog Records uses. Checked with Oberon 1.2.0 and stdlib 1.0.0.
