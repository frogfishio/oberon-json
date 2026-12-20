# @oberon/json

`@oberon/json` provides a bounded incremental UTF-8 JSON reader and writer.
It is MIT licensed and depends on exact `@oberon/stdlib =1.0.0`. The reader
emits events without allocating a DOM; the writer stages one complete token
at a time in caller storage. Both are byte-oriented and usable with
`--heap none`.

## Consumer example

For a package available on the public registry, create `gritpack.toml` in an
empty directory:

```toml
[package]
name = "@oberon/json-demo"
version = "0.1.0"
dialect = "oberon/07z"
encoding = "source/utf8"
files = ["src/**"]
```

Run `gritpack add @oberon/json '=0.1.0'` and `gritpack verify`. Save this as
`src/Main.ob`:

```oberon
MODULE Main;
IMPORT J := JSON, W := JSON.Writer;

PROCEDURE Deep();
VAR writer: W.Writer; reader: J.Reader; event: J.Event;
    writeStack, readStack: ARRAY 65 OF INTEGER;
    stage, scratch: ARRAY 1 OF BYTE; wire: ARRAY 130 OF BYTE;
    i, pos, status, seen: INTEGER;
BEGIN
  ASSERT(W.InitWithStack(writer, writeStack, 65, 1)); pos := 0;
  FOR i := 0 TO 64 DO
    ASSERT(W.BeginArrayWithStack(writer, writeStack, stage) = W.Ok);
    ASSERT(W.Pull(writer, stage, wire, pos, LEN(wire)) = W.Ok)
  END;
  FOR i := 0 TO 64 DO
    ASSERT(W.EndArrayWithStack(writer, writeStack, stage) = W.Ok);
    ASSERT(W.Pull(writer, stage, wire, pos, LEN(wire)) = W.Ok)
  END;
  ASSERT(W.Finish(writer) = W.Ok); ASSERT(pos = LEN(wire));
  ASSERT(J.ResetWithStack(reader, readStack, 65, 1, LEN(wire)));
  pos := 0; seen := 0;
  REPEAT
    status := J.NextWithStack(reader, readStack, wire, pos, LEN(wire), scratch, event);
    IF status = J.Ready THEN
      IF seen < 65 THEN ASSERT(event.kind = J.StartArray)
      ELSE ASSERT(event.kind = J.EndArray) END;
      INC(seen)
    END
  UNTIL status # J.Ready;
  ASSERT((status = J.NeedInput) & (seen = 130));
  ASSERT(J.FinishWithStack(reader, readStack, scratch, event) = J.End)
END Deep;

PROCEDURE main(): INTEGER;
VAR reader: J.Reader; event: J.Event; wire: ARRAY 32 OF BYTE;
    chunk: ARRAY 1 OF BYTE; scratch, saved: ARRAY 16 OF BYTE;
    i, j, pos, status, seen, n: INTEGER;
BEGIN
  Deep();
  wire[0] := 123;
  wire[1] := 34;
  wire[2] := 97;
  wire[3] := 34;
  wire[4] := 58;
  wire[5] := 34;
  wire[6] := 92;
  wire[7] := 117;
  wire[8] := 68;
  wire[9] := 56;
  wire[10] := 51;
  wire[11] := 68;
  wire[12] := 92;
  wire[13] := 117;
  wire[14] := 68;
  wire[15] := 69;
  wire[16] := 48;
  wire[17] := 48;
  wire[18] := 34;
  wire[19] := 44;
  wire[20] := 34;
  wire[21] := 98;
  wire[22] := 34;
  wire[23] := 58;
  wire[24] := 45;
  wire[25] := 49;
  wire[26] := 46;
  wire[27] := 50;
  wire[28] := 101;
  wire[29] := 43;
  wire[30] := 51;
  wire[31] := 125;
  ASSERT(J.Reset(reader, 4, 16, 128)); seen := 0; n := 0;
  FOR i := 0 TO LEN(wire)-1 DO
    chunk[0] := wire[i]; pos := 0;
    status := J.Next(reader, chunk, pos, 1, scratch, event);
    WHILE status = J.Ready DO
      CASE seen OF
        0: ASSERT((event.kind = J.StartObject) & (event.offset = 0))
      | 1: ASSERT((event.kind = J.Key) & (event.offset = 1) & (event.count = 1) & (scratch[0] = 97))
      | 2: ASSERT((event.kind = J.StringValue) & (event.offset = 5) & (event.count = 4));
           ASSERT((scratch[0] = 240) & (scratch[1] = 159) & (scratch[2] = 152) & (scratch[3] = 128))
      | 3: ASSERT((event.kind = J.Key) & (event.offset = 20) & (event.count = 1) & (scratch[0] = 98))
      | 4: ASSERT((event.kind = J.Number) & (event.offset = 24) & (event.count = 7));
           n := event.count; FOR j := 0 TO n-1 DO saved[j] := scratch[j] END
      | 5: ASSERT((event.kind = J.EndObject) & (event.offset = 31))
      END;
      INC(seen); status := J.Next(reader, chunk, pos, 1, scratch, event)
    END;
    ASSERT((status = J.NeedInput) & (pos = 1))
  END;
  ASSERT(J.Finish(reader, scratch, event) = J.End); ASSERT(seen = 6);
  FOR i := 0 TO LEN(scratch)-1 DO scratch[i] := 0 END;
  ASSERT((n = 7) & (saved[0] = 45) & (saved[1] = 49) & (saved[2] = 46) &
         (saved[3] = 50) & (saved[4] = 101) & (saved[5] = 43) & (saved[6] = 51));
RETURN 0 END main;
END Main.
```

This reads an object one byte at a time, including a split surrogate pair,
and copies a raw number lexeme before scratch is reused. It also writes and reads 65 nested arrays using caller-owned stacks. Build with
`oberon build . -O --heap none -o demo` and run `./demo`; success is silent
with exit zero. Keep the generated lock; restore with `gritpack sync --frozen`
and run `gritpack verify`.

For a separately prepared local hub, append `--hub "$hub" --ca "$ca"` to
both `gritpack add` and `gritpack sync --frozen`. The hub must serve JSON and
its pinned stdlib dependency. A local fixture does not establish public
registry availability.

## Reader

`JSON.Reset(reader, depth, tokenBytes, inputBytes)` starts a stream with
caller-chosen limits; the inline stack supports depth up to `MaxDepth` (64). For deeper streams, use `ResetWithStack(reader, stack, depth, tokenBytes, inputBytes)`, followed by `NextWithStack` and `FinishWithStack`, passing the same stack immediately after the reader. The requested depth must be between zero and `LEN(stack)`. `Next` consumes the
input interval `[pos, limit)` and returns `Ready` for one event or `NeedInput`
after consuming the offered interval. Only `Ready` replaces the event. Key,
string and number bytes are in caller scratch at `[0, event.count)`; preserve
the unfinished scratch prefix between refills and copy any bytes needed after
the next token. `Finish` signals true EOF and may first return a final number;
call it again until `End`.

The reader preserves number lexemes rather than converting through REAL,
emits duplicate keys in wire order, validates UTF-8 and JSON string escapes,
and rejects a second root. On `InvalidRange` or `ShortBuffer`, state and input
position are unchanged and the caller may retry. Scratch must have at least the
configured `tokenBytes` capacity, including when finishing. Syntax, UTF-8, size and
depth failures are sticky until reset; `ErrorAt` reports an absolute byte
offset. A caller owns the input, scratch, reader and any copied values. Keep the same stack and its contents intact throughout a stream. Supplying a shorter stack returns `ShortBuffer` without consuming input. Mixing inline and caller-stack calls returns `InvalidState`; invalid resets leave the existing reader unchanged.

## Writer

`JSON.Writer.Init` initializes an independent writer and limits with an inline stack of at most 64 levels. `InitWithStack(writer, stack, depth, tokenBytes)` accepts a caller-owned stack and a depth from zero to `LEN(stack)`. For that writer, use the corresponding `WithStack` token operations, passing the same stack immediately after the writer. Keep the stack and its contents intact until the stream is finished. Mixing token operation families returns `InvalidState`, and a stack shorter than the configured depth returns `NoSpace` without changing state or stage. Invalid initialization leaves the writer unchanged. `Pull` and `Finish` are shared by both families. Begin/end
object and array, `Key`, `StringValue`, `Number`, `BooleanValue` and `NullValue`
preflight and stage one whole token in the caller's stage buffer. Keep that
buffer unchanged until `Pull` drains it. `Pull` advances the caller's output
position and returns `WouldBlock` if bytes remain; retry with writable output.
A new token while bytes remain returns `Busy`. `NoSpace` and invalid-token
refusals leave writer state and stage unchanged. `Finish` reports whether the
root is complete and no bytes remain. The input data, stage and output buffers
must be distinct and disjoint. Schema, duplicate-key policy, DOM and canonicalization are outside
this package.

## Checking a source checkout

Use Bosun and Captain 1.0.1+build-1029, Gritpack 1.2.91+build-1356,
Oberon 1.0.0+build-371 and the verified published stdlib 1.0.0 on Linux
x86-64. The compiler SHA-256 is
`1ad0fb64d32d69ad56d1055f87935aae6462aa99c4d7b04912b751e0f1f65c1f`.
Set `compiler` and `stdlib` to absolute paths; use a fresh absolute scratch and
one Victus gate unit per command.

```sh
bosun list --json
bosun check
bosun test compiler="$compiler" stdlib="$stdlib" scratch="$(mktemp -d)" suite=self profile=heap-free
bosun test compiler="$compiler" stdlib="$stdlib" scratch="$(mktemp -d)" suite=residiuum profile=optimized
bosun mutate compiler="$compiler" stdlib="$stdlib" scratch="$(mktemp -d)" profile=heap-free fault=array-trailing
```

The self suite supports `debug`, `optimized`, and `heap-free`; the separate
Residiuum-shaped suite uses an Arena and requires `debug` or `optimized` with
an allocating heap and zero live records. Mutations `array-trailing`,
`utf8-overlong` and `writer-atomic` must reach intended client assertions.
`wrong` changes the client oracle and is a runner control, not a product
mutation. Run each between passing tests. A build failure does not count as
detection. The local stdlib source is verified before copying.

### Staged installation check

Run `bosun check` to produce `.bosun/json.capsule`. With a read-only loopback
hub serving JSON and the pinned stdlib, an absolute CA path and compiler path,
and an existing fresh absolute scratch directory, run each as a separate
Victus gate unit with the same arguments:

```sh
bosun install compiler="$compiler" scratch="$scratch" hub="$hub" ca="$ca" path="$PATH"
bosun restore compiler="$compiler" scratch="$scratch" hub="$hub" ca="$ca" path="$PATH"
```

Install creates a consumer; restore copies its lock into a separate fresh
consumer with empty caches. Both compare the capsule with the lock and
installed files, then run the README example with `--heap none`. The local hub
is prepared separately; neither task publishes.
