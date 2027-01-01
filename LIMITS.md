# Limits

You choose every bound on a document. The reader takes the deepest nesting, the
longest key, string or number, and the most input it accepts when you call
`Reset` or `ResetWithStack`; the writer takes the deepest nesting and the
longest token in `Init` or `InitWithStack`. Your arrays hold what is read and
written: `scratch` the token being read, `stage` the token being written, and,
with the `WithStack` calls, `stack` one entry for each open container. Positions
in the input are counted in 64-bit integers, so no input is too long to count.

Two numbers are the library's own. One comes from the JSON standard. The other
is how many frames a reader or writer holds inside itself, for the calls that
take no stack.

## inline-depth
- Value: 64
- Why: a `Reader` or `Writer` is a record, and Oberon fixes the size of a record when the program is compiled, so the frames it holds inside itself are a fixed number. They let `Reset` and `Init` read and write without a stack of yours, which most documents, a few levels deep, never need. 64 is the value of `MaxDepth`, which programs written for this interface may name, and each frame costs every reader and writer 8 bytes, whether it is used or not. Any other depth is yours to choose: `ResetWithStack` and `InitWithStack` take a stack of your own and accept any depth up to its length.
- At the limit: `Reset` and `Init` return FALSE for a depth above 64 and leave the reader or writer as it was. The reader returns `TooDeep` at the bracket that would open one container more than you allowed, with `ErrorAt` at that bracket, and stays failed until the next reset. The writer returns `TooDeep` and changes nothing, so you can close a container and go on.

## literals
- Value: 4, 5
- Why: [RFC 8259, section 3](https://www.rfc-editor.org/rfc/rfc8259#section-3) allows exactly three literal names, in lower case: `true` and `null`, of four bytes, and `false`, of five. The writer builds exactly those bytes, after a comma when the value is not the first in its array. Any other width would write another word, which no JSON reader accepts.
- At the limit: there is no longer literal. A `stage` shorter than the literal and its comma gets `NoSpace`, and nothing changes.
