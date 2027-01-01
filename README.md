# JSON for Oberon

Read and write JSON as it arrives, in pieces of any size, in memory that does
not grow with the document. The reader hands back one event at a time: the
start or end of an object or array, a key, or a value. Keys and strings come
decoded into a buffer of yours, and a number comes exactly as it was written,
so nothing is lost to rounding. The writer builds one whole token at a time or
changes nothing, so a full output is emptied and the same call made again,
without losing or repeating a byte.

It follows [RFC 8259](https://www.rfc-editor.org/rfc/rfc8259): it checks that
text is UTF-8, decodes every escape, surrogate pairs included, and refuses
anything the standard does not allow, saying at which byte. It allocates no
memory. It builds no tree of the document, and leaves duplicate keys, schemas
and number conversion to you.

## Getting started

You need Linux on x86-64. [Oberon](https://oberonlang.org) comes through the
Gritpack package manager, which shows you its licence and asks you to accept it.

```sh
curl -fsSL https://get.gritpack.org/install/gritpack | sh
export PATH="$HOME/.frogfish/gritpack/bin:$PATH"
gritpack install oberon
oberon new demo
cd demo
gritpack add @oberon/json '=0.1.0'
gritpack add @oberon/stdlib '=1.0.0'
```

Put this in `src/main.ob`. The example uses the standard library for text and
printing.

```oberon
MODULE Main;
(* Write a small JSON object, read it back event by event, then read a broken one. *)
IMPORT J := JSON, W := JSON.Writer, IO, C := IO.Console, Text, Bytes;

VAR stage: ARRAY 64 OF BYTE;   (* the token being written *)
    file: ARRAY 256 OF BYTE;   (* the JSON text *)
    size: INTEGER;             (* how much of it is used *)

(* The token was staged: copy it to the end of the file. *)
PROCEDURE Put(VAR w: W.Writer; status: INTEGER);
BEGIN
  ASSERT(status = W.Ok);
  ASSERT(W.Pull(w, stage, file, size, LEN(file)) = W.Ok)
END Put;

PROCEDURE Key(VAR w: W.Writer; name: ARRAY OF BYTE);
BEGIN Put(w, W.Key(w, name, 0, LEN(name), stage)) END Key;

PROCEDURE Str(VAR w: W.Writer; value: ARRAY OF BYTE);
BEGIN Put(w, W.StringValue(w, value, 0, LEN(value), stage)) END Str;

PROCEDURE Write;
VAR w: W.Writer;
BEGIN
  ASSERT(W.Init(w, 4, 32)); size := 0;
  Put(w, W.BeginObject(w, stage));
  Key(w, "name"::bytes); Str(w, "Ada Lovelace"::bytes);
  Key(w, "born"::bytes); Put(w, W.Number(w, "1815"::bytes, 0, 4, stage));
  Key(w, "tags"::bytes); Put(w, W.BeginArray(w, stage));
  Str(w, "math"::bytes); Str(w, "poetry"::bytes); Put(w, W.EndArray(w, stage));
  Key(w, "note"::bytes); Str(w, "wrote \"Note G\""::bytes);
  Key(w, "alive"::bytes); Put(w, W.BooleanValue(w, FALSE, stage));
  Key(w, "heir"::bytes); Put(w, W.NullValue(w, stage));
  Put(w, W.EndObject(w, stage));
  ASSERT(W.Finish(w) = W.Ok)
END Write;

(* The first count bytes of bytes, as text. *)
PROCEDURE Decoded(bytes: ARRAY OF BYTE; count: INTEGER): STRING;
VAR part: Bytes.Range; text: STRING; at: INTEGER;
BEGIN
  ASSERT(Bytes.Prefix(bytes, count, part) & (Text.DecodeField(bytes, part, text, at) = 0))
RETURN text END Decoded;

PROCEDURE Show(e: J.Event; scratch: ARRAY OF BYTE);
VAR line: STRING;
BEGIN
  CASE e.kind OF
    J.StartObject: line := "object"
  | J.EndObject: line := "end object"
  | J.StartArray: line := "array"
  | J.EndArray: line := "end array"
  | J.Key: line := "key " + Decoded(scratch, e.count)
  | J.StringValue: line := "string " + Decoded(scratch, e.count)
  | J.Number: line := "number " + Decoded(scratch, e.count)
  | J.BooleanValue: IF e.boolean THEN line := "true" ELSE line := "false" END
  | J.NullValue: line := "null"
  END;
  ASSERT(C.PrintLine(line) = IO.Ok)
END Show;

(* Read the file five bytes at a time, as if it came from a network. *)
PROCEDURE Read;
VAR r: J.Reader; e: J.Event; scratch: ARRAY 32 OF BYTE; pos, limit, status: INTEGER;
BEGIN
  ASSERT(J.Reset(r, 4, LEN(scratch), size)); pos := 0; status := J.NeedInput;
  WHILE (status = J.NeedInput) & (pos < size) DO
    limit := pos + 5; IF limit > size THEN limit := size END;
    status := J.Next(r, file, pos, limit, scratch, e);
    WHILE status = J.Ready DO Show(e, scratch); status := J.Next(r, file, pos, limit, scratch, e) END
  END;
  REPEAT
    status := J.Finish(r, scratch, e);
    IF status = J.Ready THEN Show(e, scratch) END
  UNTIL status # J.Ready;
  ASSERT(status = J.End)
END Read;

PROCEDURE Name(status: INTEGER): STRING;
VAR name: STRING;
BEGIN
  CASE status OF
    J.Syntax: name := "Syntax"
  | J.BadUTF8: name := "BadUTF8"
  | J.TooDeep: name := "TooDeep"
  | J.TooLarge: name := "TooLarge"
  | J.Truncated: name := "Truncated"
  END
RETURN name END Name;

(* A comma with nothing after it: the reader names the byte that shows it. *)
PROCEDURE Broken;
VAR r: J.Reader; e: J.Event; scratch: ARRAY 32 OF BYTE; pos, status: INTEGER;
BEGIN
  ASSERT(J.Reset(r, 4, LEN(scratch), 100)); pos := 0;
  REPEAT status := J.Next(r, "{\"born\":1815,}"::bytes, pos, 14, scratch, e) UNTIL status # J.Ready;
  ASSERT(C.PrintLine("{\"born\":1815,} " + Name(status) + " at byte " + Text.FromInt(J.ErrorAt(r))) = IO.Ok)
END Broken;

PROCEDURE main(): INTEGER;
BEGIN
  Write;
  ASSERT(C.PrintLine(Decoded(file, size)) = IO.Ok);
  Read; Broken;
  RETURN 0
END main;
END Main.
```

`oberon run` prints the JSON it wrote, each event it read back, and where the
broken text goes wrong:

```text
{"name":"Ada Lovelace","born":1815,"tags":["math","poetry"],"note":"wrote \"Note G\"","alive":false,"heir":null}
object
key name
string Ada Lovelace
key born
number 1815
key tags
array
string math
string poetry
end array
key note
string wrote "Note G"
key alive
false
key heir
null
end object
{"born":1815,} Syntax at byte 13
```

The last line is what to tell a user: the status says what is wrong, and
`ErrorAt` gives the byte, counted from 0, that shows it. Here byte 13 is the
`}` after a comma, where JSON wants another key.

## Reading JSON Lines

This program reads [JSON Lines](https://jsonlines.org), one value to a line,
from standard input, and prints the `name` member of each record. It reads in
small pieces, so a line usually arrives in several, and starts the reader again
after every line ending. It keeps the reader's open containers in a stack of
its own, so it accepts records nested 1000 deep.

```oberon
MODULE Main;
(* Print the "name" of each record in JSON Lines read from standard input.
   Each line is one value: the reader starts again after every line ending,
   and a bad line is reported with the byte, counted from 0 in the line,
   that shows what is wrong with it. *)
IMPORT J := JSON, IO, C := IO.Console, Text, Bytes;

CONST Longest = 4096;     (* the longest line, and so the longest token *)
      Deepest = 1000;     (* the most containers open at once *)
VAR chunk: ARRAY 7 OF BYTE;                 (* a piece of the input *)
    scratch, name: ARRAY Longest OF BYTE;   (* the token, and a copy of the name *)
    stack: ARRAY Deepest OF INTEGER;        (* the reader's open containers *)
    reader: J.Reader;
    line, depth, found, failure, at: INTEGER;
    expect: BOOLEAN;                        (* the next value is the name *)

PROCEDURE Start;
BEGIN
  ASSERT(J.ResetWithStack(reader, stack, Deepest, Longest, Longest));
  depth := 0; found := -1; failure := J.Ready; at := -1; expect := FALSE
END Start;

(* The key in scratch is "name", after its escapes were decoded. *)
PROCEDURE IsName(count: INTEGER): BOOLEAN;
RETURN (count = 4) & (scratch[0] = 110) & (scratch[1] = 97) & (scratch[2] = 109) & (scratch[3] = 101)
END IsName;

(* One event. The name is copied before the reader uses scratch again. *)
PROCEDURE Event(e: J.Event);
VAR i: INTEGER;
BEGIN
  IF (e.kind = J.StartObject) OR (e.kind = J.StartArray) THEN INC(depth); expect := FALSE
  ELSIF (e.kind = J.EndObject) OR (e.kind = J.EndArray) THEN DEC(depth)
  ELSIF e.kind = J.Key THEN expect := (depth = 1) & IsName(e.count)
  ELSE
    IF expect & (e.kind = J.StringValue) THEN
      FOR i := 0 TO e.count - 1 DO name[i] := scratch[i] END;
      found := e.count
    END;
    expect := FALSE
  END
END Event;

PROCEDURE Failed(status: INTEGER);
BEGIN
  IF failure = J.Ready THEN failure := status; at := J.ErrorAt(reader) END
END Failed;

(* Give src[pos, limit), part of one line, to the reader. After it fails,
   the rest of the line is passed over. *)
PROCEDURE Data(src: ARRAY OF BYTE; start, limit: INTEGER);
VAR pos, status: INTEGER; e: J.Event;
BEGIN
  pos := start;
  WHILE (failure = J.Ready) & (pos < limit) DO
    status := J.NextWithStack(reader, stack, src, pos, limit, scratch, e);
    IF status = J.Ready THEN Event(e)
    ELSIF status # J.NeedInput THEN Failed(status) END
  END
END Data;

PROCEDURE Name(status: INTEGER): STRING;
VAR word: STRING;
BEGIN
  CASE status OF
    J.Syntax: word := "Syntax"
  | J.BadUTF8: word := "BadUTF8"
  | J.TooDeep: word := "TooDeep"
  | J.TooLarge: word := "TooLarge"
  | J.Truncated: word := "Truncated"
  END
RETURN word END Name;

(* The line has ended: finish the value, say what it held, and start again. *)
PROCEDURE EndLine;
VAR status, errorAt: INTEGER; e: J.Event; part: Bytes.Range; value, said: STRING;
BEGIN
  IF failure = J.Ready THEN
    REPEAT
      status := J.FinishWithStack(reader, stack, scratch, e);
      IF status = J.Ready THEN Event(e) END
    UNTIL status # J.Ready;
    IF status # J.End THEN Failed(status) END
  END;
  said := "line " + Text.FromInt(line) + ": ";
  IF failure # J.Ready THEN said := said + Name(failure) + " at byte " + Text.FromInt(at)
  ELSIF found < 0 THEN said := said + "no name"
  ELSE
    ASSERT(Bytes.Prefix(name, found, part) & (Text.DecodeField(name, part, value, errorAt) = 0));
    said := said + value
  END;
  ASSERT(C.PrintLine(said) = IO.Ok);
  INC(line); Start
END EndLine;

PROCEDURE main(): INTEGER;
VAR got, size, pos, start: INTEGER; open: BOOLEAN;
BEGIN
  line := 1; open := FALSE; Start;
  REPEAT
    got := C.ReadSome(chunk, 0, LEN(chunk), size);
    IF got = IO.Ok THEN
      start := 0;
      FOR pos := 0 TO size - 1 DO
        IF chunk[pos] = 10 THEN Data(chunk, start, pos); EndLine; start := pos + 1; open := FALSE END
      END;
      IF start < size THEN Data(chunk, start, size); open := TRUE END
    ELSE ASSERT(got = IO.End)
    END
  UNTIL got # IO.Ok;
  IF open THEN EndLine END;
  RETURN 0
END main;
END Main.
```

Given

```text
{"name":"Ada","born":1815}
{"born":1906,"name":"Grace \u0048opper"}
{"tags":["x",{"name":"inner"}],"name":"Zo\u00eb"}
{"name":"Edsger",}
{"name":["not","text"]}
{"title":"none"}
{"name":"Barbara"}
```

it prints

```text
line 1: Ada
line 2: Grace Hopper
line 3: Zoë
line 4: Syntax at byte 17
line 5: no name
line 6: no name
line 7: Barbara
```

The key `"name"` is compared after its escapes are decoded, so `"n\u0061me"`
matches too. A CR before the LF is white space to the reader, so files with
Windows line endings work the same.

## Reading

```oberon
PROCEDURE Reset*(VAR r: Reader; depth, tokenBytes, inputBytes: INTEGER): BOOLEAN;
PROCEDURE Next*(VAR r: Reader; src: ARRAY OF BYTE; VAR pos: INTEGER; limit: INTEGER;
                VAR scratch: ARRAY OF BYTE; VAR item: Event): INTEGER;
PROCEDURE Finish*(VAR r: Reader; VAR scratch: ARRAY OF BYTE; VAR item: Event): INTEGER;
PROCEDURE ErrorAt*(r: Reader): INTEGER;

PROCEDURE ResetWithStack*(VAR r: Reader; VAR stack: ARRAY OF INTEGER;
                          depth, tokenBytes, inputBytes: INTEGER): BOOLEAN;
PROCEDURE NextWithStack*(VAR r: Reader; VAR stack: ARRAY OF INTEGER; src: ARRAY OF BYTE;
                         VAR pos: INTEGER; limit: INTEGER; VAR scratch: ARRAY OF BYTE;
                         VAR item: Event): INTEGER;
PROCEDURE FinishWithStack*(VAR r: Reader; VAR stack: ARRAY OF INTEGER;
                           VAR scratch: ARRAY OF BYTE; VAR item: Event): INTEGER;
```

These are in module `JSON`.

**`Reset`** starts reading a new value, whatever the reader was doing. `depth`
is the most containers that may be open at once, `tokenBytes` the longest key,
string or number you accept, counted after decoding, and `inputBytes` the most
input you accept in all. The reader keeps its open containers inside itself, so
`depth` may be at most `MaxDepth`, which is 64. Use `Next` and `Finish` with it.
Arguments it cannot use return FALSE and leave the reader as it was.

**`ResetWithStack`** is `Reset` for any depth. You give it a `stack`, one
`INTEGER` for each level, and `depth` may be anything up to `LEN(stack)`. Use
`NextWithStack` and `FinishWithStack` with it, and pass them the same stack.
Calling `Next` or `Finish` on such a reader, or the `WithStack` calls on one
started by `Reset`, returns `InvalidState` and changes nothing.

**`Next`** reads `src` from `pos` up to, but not including, `limit`, and leaves
`pos` at the first byte it has not used. `Ready` gives one event in `item`;
call again for the next. `NeedInput` means every byte was used: read more input
and call again. A number ends only at the byte after it, so it comes when that
byte arrives, which `Next` then reads with the next call.

**`Finish`** says that the input has ended. It may first return `Ready` with
a number that ends the input; call it again until it returns `End`. If the value
is not complete, it returns `Truncated`. After `End`, `Next` with nothing to
read returns `End`, and with more input `InvalidState`: one value is all the
reader takes, and `Reset` starts the next.

**`Event`** tells what was found. `kind` is one of `StartObject`, `EndObject`,
`StartArray`, `EndArray`, `Key`, `StringValue`, `Number`, `BooleanValue` and
`NullValue`. `offset` is the position in the whole input, counted from 0 since
the reset, of the token's first byte: the opening quote of a key or string, the
bracket of a container. For a `Key`, `StringValue` or `Number`, `count` is the
number of bytes it has in `scratch`, from `scratch[0]`; otherwise it is 0.
`boolean` is the value of a `BooleanValue`. Keys come in the order written,
duplicates included.

**`ErrorAt`** gives the position in the input of the byte that showed a failure,
or -1 while there is none.

### Scratch and the stack

`scratch` must hold `tokenBytes` bytes. On `Ready` it holds the token until the
next call, which may overwrite it: copy what you need first, as both programs
above do. While a token is not yet complete, `scratch` holds its beginning, so
pass the same array every time and leave it alone between calls. Strings are
decoded as they arrive, so a split UTF-8 character or escape needs nothing of
you. The reader keeps no reference to `src`, `scratch` or `stack`.

The `stack` belongs to the reader from `ResetWithStack` until the value has been
read, or the reader fails, or you reset it. Pass the same one to every call in
between, and do not change it. After that it may be used again, for this reader
or another. A stack shorter than `depth` gets `ShortBuffer` and changes nothing,
so you can call again with the right one. You can copy a reader to come back to
a place in the input; copy `scratch` with it, and for a reader with a stack,
the stack too.

### What can go wrong

The input is not JSON. `ErrorAt` gives the byte that shows it:

| Status | What was found there |
|---|---|
| `Syntax` | A byte the grammar does not allow where it stands: a comma with nothing after it, a missing colon, a bad escape or number, a lone surrogate, a control character in a string, a second value, or a byte order mark |
| `BadUTF8` | A byte in a string that is not UTF-8, such as an overlong form or an encoded surrogate |
| `Truncated` | Nothing: `Finish` came before the value was complete. `ErrorAt` is where the input ended |

The input goes past what you allowed. `ErrorAt` gives the position here too:

| Status | What was found there |
|---|---|
| `TooDeep` | The bracket that would open one container more than `depth` |
| `TooLarge` | The byte that would make a token longer than `tokenBytes`, or the first byte past `inputBytes` |

After any of these, every call returns the same status until a reset, and
`ErrorAt` keeps its value.

The call was wrong. Nothing changed, so you can call again:

| Status | What to do |
|---|---|
| `InvalidRange` | `pos` and `limit` do not lie within `src` |
| `ShortBuffer` | `scratch` is shorter than `tokenBytes`, or `stack` shorter than `depth`. Call again with a longer one that holds the same |
| `InvalidState` | There was no reset, more input came after `End`, or the call is not of the family the reader was started with |

## Writing

```oberon
PROCEDURE Init*(VAR w: Writer; depth, tokenBytes: INTEGER): BOOLEAN;
PROCEDURE BeginObject*(VAR w: Writer; VAR stage: ARRAY OF BYTE): INTEGER;
PROCEDURE EndObject*(VAR w: Writer; VAR stage: ARRAY OF BYTE): INTEGER;
PROCEDURE BeginArray*(VAR w: Writer; VAR stage: ARRAY OF BYTE): INTEGER;
PROCEDURE EndArray*(VAR w: Writer; VAR stage: ARRAY OF BYTE): INTEGER;
PROCEDURE Key*(VAR w: Writer; data: ARRAY OF BYTE; start, count: INTEGER;
               VAR stage: ARRAY OF BYTE): INTEGER;
PROCEDURE StringValue*(VAR w: Writer; data: ARRAY OF BYTE; start, count: INTEGER;
                       VAR stage: ARRAY OF BYTE): INTEGER;
PROCEDURE Number*(VAR w: Writer; data: ARRAY OF BYTE; start, count: INTEGER;
                  VAR stage: ARRAY OF BYTE): INTEGER;
PROCEDURE BooleanValue*(VAR w: Writer; value: BOOLEAN; VAR stage: ARRAY OF BYTE): INTEGER;
PROCEDURE NullValue*(VAR w: Writer; VAR stage: ARRAY OF BYTE): INTEGER;
PROCEDURE Pull*(VAR w: Writer; stage: ARRAY OF BYTE; VAR dst: ARRAY OF BYTE;
                VAR pos: INTEGER; limit: INTEGER): INTEGER;
PROCEDURE Finish*(w: Writer): INTEGER;
```

These are in `JSON.Writer`, imported above as `W`.

**`Init`** starts writing a new value. `depth` is the most containers that may
be open at once, at most `MaxDepth`, which is 64, and `tokenBytes` the longest
key, string or number you will give it, before escaping. Arguments it cannot use
return FALSE and leave the writer as it was.

**`InitWithStack`** is `Init` for any depth, with a `stack` of yours, one
`INTEGER` for each level; `depth` may be anything up to `LEN(stack)`. Use the
calls that end in `WithStack` with it: `BeginObjectWithStack`,
`EndObjectWithStack`, `BeginArrayWithStack`, `EndArrayWithStack`,
`KeyWithStack`, `StringValueWithStack`, `NumberWithStack`,
`BooleanValueWithStack` and `NullValueWithStack`. Each takes the same stack
just after the writer, and otherwise the same arguments. The stack belongs to
the writer until the value is finished, just as for the reader. Calls of the
other family return `InvalidState`, and a stack shorter than `depth` gets
`NoSpace`; neither changes anything.

**The token calls** each check that their token may come next, then build all
of it in `stage`, with the comma before it when one is needed. `Key` writes the
key, its quotes and the colon after it, where an object expects a key.
`StringValue`, `Number`, `BooleanValue`, `NullValue`, `BeginObject` and
`BeginArray` write a value where one may come: the first and only value, a value
after a key, or an element of an array. `EndObject` and `EndArray` close the
innermost container, which must be of that kind; an object cannot close while
it waits for the value of a key. Keys and strings must be UTF-8. Quotes and
backslashes are escaped with a backslash, bytes below 32 as `\u00XX`, and
everything else is written as it is. A number must be written as JSON writes
one, such as `-12.5e3`: it is copied as it is, so it keeps every digit.

**`Pull`** copies the staged token to `dst` from `pos`, up to but not including
`limit`, and moves `pos` past what it copied. `Ok` means the whole token has
gone; `WouldBlock` that some remains, so write out `dst` and call again. Until
then the token calls return `Busy`, and `stage` must stay as it is.

**`Finish`** returns `Ok` when one whole value has been written and pulled.

A `stage` of 6 × `tokenBytes` + 6 bytes is enough for any token. `data`, `stage`
and `dst` must be different arrays. The writer keeps no reference to them.

When a token call returns anything but `Ok`, it changed nothing:

| Status | What to do |
|---|---|
| `NoSpace` | `stage` is too short for this token: give a longer one. Or `stack` is shorter than `depth` |
| `Busy` | The last token is not all pulled yet: `Pull` it, then call again |
| `InvalidState` | The token cannot come here, such as a value where a key belongs, the wrong closing bracket or a second value; or there was no `Init`, or the call is of the other family |
| `InvalidRange` | `start` and `count` do not lie within `data` |
| `Syntax` | The key or string is not UTF-8, or the number is not a JSON number |
| `TooDeep` | It would open one container more than `depth`. Close one first |
| `TooLarge` | `count` is more than `tokenBytes` |

`Pull` returns `InvalidRange` when `pos` and `limit` do not lie within `dst`.
`Finish` returns `Busy` while bytes remain staged, and `Incomplete` while a
container is open or before anything was written.

## What it costs

Reading and writing take time in proportion to the bytes, and memory that does
not grow with the document. A `Reader` or `Writer` holds its 64 frames for
`Reset` and `Init` inside itself, 8 bytes each, and a few integers. With a
stack, each level of nesting costs one `INTEGER` of it. Your arrays hold the
rest: `scratch` the longest token you allow, and `stage` the longest token you
write.

What you pass to `Reset` and `Init` limits a document, and the arrays you pass
limit a token. The library's own two numbers, and why they are there, are in
[LIMITS.md](LIMITS.md).

## Running the tests

With Oberon installed as above:

```sh
git clone https://github.com/frogfishio/oberon-json
cd oberon-json
gritpack sync
oberon run --member tests
oberon run --member examples/stream
oberon run --member examples/residiuum
```

No output and exit status 0 mean that every test passed. A failure names the
line that failed.

## Learn more

- [oberonlang.org](https://oberonlang.org) teaches the language and has its reference.
- [gritpack.org](https://gritpack.org/install/) explains the package manager.

## Licence

[MIT](LICENSE). Copyright (c) 2026 Alexander R. Croft. Published by Frogfish LLC.
