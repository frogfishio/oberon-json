# @oberon/json

JSON for Oberon-07z, by [RFC 8259](https://www.rfc-editor.org/rfc/rfc8259): read, change, build and write whole documents, or go through JSON
event by event without a heap.

```oberon
MODULE Main;
IMPORT JSON := JSON.Document, Console := IO.Console;

PROCEDURE main(): INTEGER;
VAR doc: JSON.Value; err: JSON.Error; status, ignored: INTEGER;
BEGIN
  status := JSON.Parse("""
    {"name": "Ada", "age": 36}
    """, doc, err);
  IF status # JSON.Ok THEN ignored := Console.PrintLine(JSON.Explain(err))
  ELSE
    ignored := Console.PrintLine(JSON.TextOr(doc, "name", "nobody"));
    status := JSON.SetInt(doc, "age", JSON.IntOr(doc, "age", 0) + 1);
    ignored := Console.PrintLine(JSON.Format(doc))
  END
RETURN status
END main;
END Main.
```

It prints:

```text
Ada
{"name":"Ada","age":37}
```

## Install

The commands below use a Unix shell. Gritpack shows you the [Oberon](https://oberonlang.org) compiler licence and asks you to accept it.

```sh
curl -fsSL https://get.gritpack.org/install/gritpack | sh
export PATH="$HOME/.frogfish/gritpack/bin:$PATH"
gritpack install oberon
oberon new demo
cd demo
gritpack add @oberon/json 1.0.0
gritpack add @oberon/stdlib 1.0.0
```

Then put the program above in `src/main.ob` and run it with `oberon run`. You need Oberon 1.2.0 or later.

## Which module

| You have | Use |
|---|---|
| A whole JSON text, in memory or in a file, or values that should become one | `JSON.Document` |
| A file of many values, one after the other, such as JSON Lines | `JSON.Sequence`, see [Many values](#many-values-one-after-the-other) |
| JSON that comes in pieces, or no heap | `JSON`, see [Event by event](#event-by-event-without-a-heap) |

Everything but these two parts is about `JSON.Document`. This program shows most of it:

```oberon
MODULE Main;
(* Ask a document for values, walk through a list, change something, and build a new one. *)
IMPORT JSON := JSON.Document, Console := IO.Console, Text;

PROCEDURE Say(line: STRING);
VAR ignored: INTEGER;
BEGIN ignored := Console.PrintLine(line)
END Say;

PROCEDURE main(): INTEGER;
VAR doc, users, user: JSON.Value; err: JSON.Error; b: JSON.Builder; status, port, i: INTEGER; text: STRING;
BEGIN
  status := JSON.LoadFile("service.json", doc, err); Say(JSON.Explain(err));
  status := JSON.Parse("""
    {
      "server": {"host": "localhost", "port": 9000, "timeout": 2.5},
      "users": [{"name": "Ada", "admin": true}, {"name": "Grace"}],
      "weights": {"a.example": 3}
    }
    """, doc, err);
  IF status # JSON.Ok THEN Say(JSON.Explain(err)) END;

  (* One value: with a status if you must know, or with a default. *)
  status := JSON.GetInt(doc, "server.port", port);
  IF status # JSON.Ok THEN Say("server.port: " + JSON.Describe(status)) ELSE Say("port " + Text.FromInt(port)) END;
  Say("retries " + Text.FromInt(JSON.IntOr(doc, "server.retries", 5)));
  Say("weight " + Text.FromInt(JSON.IntOr(doc, "weights.'a.example'", 0)));

  (* Every user. *)
  IF JSON.Get(doc, "users", users) = JSON.Ok THEN
    i := 0;
    WHILE JSON.Next(users, i, user) DO
      IF JSON.BoolOr(user, "admin", FALSE) THEN Say(JSON.TextOr(user, "name", "?") + " is an admin") END
    END
  END;

  (* Change it. What the path needs is made. *)
  IF JSON.SetText(doc, "users[2].name", "Edsger") = JSON.Ok THEN Say(JSON.TextOr(doc, "users[2].name", "?") + " is new") END;
  IF JSON.Remove(doc, "users") = JSON.Ok THEN Say(JSON.FormatIndented(doc, 2)) END;

  (* Build one. *)
  JSON.BeginMap(b);
    JSON.PutText(b, "title", "demo");
    JSON.PutReal(b, "ratio", 0.1);
    JSON.AddKey(b, "ports"); JSON.BeginArray(b); JSON.AddInt(b, 80); JSON.AddInt(b, 443); JSON.EndArray(b);
  JSON.EndMap(b);
  status := JSON.Finish(b, text, err);
  IF status = JSON.Ok THEN Say(text) ELSE Say(JSON.Explain(err)) END
RETURN status
END main;
END Main.
```

It prints:

```text
service.json: the file does not exist
port 9000
retries 5
weight 3
Ada is an admin
Edsger is new
{
  "server": {
    "host": "localhost",
    "port": 9000,
    "timeout": 2.5
  },
  "weights": {
    "a.example": 3
  }
}
{"title":"demo","ratio":0.1,"ports":[80,443]}
```

## Reading

A document is a `Value`, and so is every value in it. A Value is plain data: a copy is independent, and nothing has to be closed. It keeps
its whole document in memory.

| Call | What it does |
|---|---|
| `Parse(text, doc, err)`, `ParseBytes(data, doc, err)` | Read a `STRING`, or the bytes of a UTF-8 text. |
| `LoadFile(path, doc, err)` | Read a file. |
| `ParseNext(data, at, doc, err)` | Read one of [many values](#many-values-one-after-the-other) in some bytes. |
| `ParseWithin`, `ParseBytesWithin`, `ParseNextWithin`, `LoadFileWithin` | The same with your own [limits](#limits), after the input. |
| `GetInt`, `GetReal`, `GetBool`, `GetText` `(doc, path, value)` | Read one value, and give a status. |
| `IntOr`, `RealOr`, `BoolOr`, `TextOr` `(doc, path, default)` | One value, or the default for every status but `Ok`. |
| `GetSource(doc, path, text)` | A number exactly as it was written, `true`, `false` or `null`, or the characters of a string. |
| `Get(doc, path, item)` | The value itself, for example an object. |
| `Next(value, i, item)` | The next value in an array or an object. Begin with `i := 0`, and `Key(item)` is its key. |
| `Kind`, `KindName`, `Count`, `Key`, `Path`, `Line`, `Column` `(value)` | About one value. |

A call that fails leaves its variables as they were.

**`IntOr` and its sisters also hide mistakes**, such as a string where a number belongs. To accept only a missing value, put the default in the
variable first, call `GetInt`, and accept `Ok` and `Missing`.

### Paths

`users[0].name` is the key `users`, there the first item, and there the key `name`. The empty path is the value itself. A key with anything
but letters, digits, `-` and `_` stands in quotes:

- **In single quotes** every character stands for itself: `weights.'a.example'`. A `'` cannot be in it.
- **In double quotes** a `\` begins an escape, as in JSON: `"tab\there"`.

For a key that you do not know in advance, take `Quote`: `"weights." + JSON.Quote(host)`. **Without it, a name such as `a.b` from a stranger would
be a path of two steps.** `Path(value)` gives the path of any value.

`null` is a value: `GetInt` gives `WrongType` for it, and a path that goes on below a `null` gives `Missing`.

### Numbers

JSON has only one kind of number, of any size. **No number becomes another one without a word:**

| In the text | `GetInt` | `GetReal` | `GetSource` |
|---|---|---|---|
| `100`, `100.0`, `1e2` | 100 | 100.0 | as written |
| `1.5` | `WrongType` | 1.5 | `1.5` |
| `-0` | 0 | -0.0 | `-0` |
| `9007199254740993` | 9007199254740993 | 9007199254740992.0 | as written |
| `18446744073709551616` | `Overflow` | 18446744073709551616.0 | as written |
| `1e400` | `Overflow` | `Overflow` | `1e400` |
| `1e-400` | `WrongType` | `Overflow` | `1e-400` |

- `GetInt` is exact, or fails. It takes `100.0` too, because many programs write every number like that.
- `GetReal` gives the nearest `REAL`, which has about 16 digits. **For an id or an amount of money take `GetInt` or `GetSource`.**
- `Format` writes every number that you did not change exactly as it was: `1.10` stays `1.10`.
- `SetReal`, `AddReal` and `PutReal` write the shortest number that reads back as the same `REAL`. NaN and infinity give `InvalidValue`.
- `SetNumber`, `AddNumber` and `PutNumber` write the digits that you give, for a number that no variable can hold.

### What is JSON

`Parse` takes exactly one value of any kind, and is as strict as the RFC: no comments, no comma after the last value, no single quotes, no
NaN, nothing after the end. Where the RFC leaves a choice, it is this:

- **A key that an object has twice** is refused, `Duplicate`, also when it is written in two ways. Readers do not agree which one counts, and
  that has been used to get past checks. `limits.duplicates := TRUE` accepts it: all are kept, and a path finds the last.
  A `Builder` never accepts it.
- **Half of a surrogate pair**, such as `"\ud83d"` alone, is refused. No text can hold it.
- **A byte order mark** at the very start is skipped. None is ever written.
- `\u0000` in a string is accepted, and the string has that character.
- Text that is not UTF-8 is refused, `InvalidUTF8`.

## Changing

| Call | What it does |
|---|---|
| `SetInt`, `SetReal`, `SetNumber`, `SetBool`, `SetText` `(doc, path, x)`, `SetNull(doc, path)` | Put a value at the path. |
| `Set(doc, path, item)` | Put a value there that you took from any document. |
| `Remove(doc, path)` | Take a value away, with its key. |

- **What is missing on the way is made**, also in a new `Value` and in place of a `null`. So a typing mistake in a path makes a new key, without an
  error.
- A new key comes after the others. An index that is the `Count` of the array adds an item; one beyond it gives `Missing`.
- **A Value never changes.** What you took from the document before is as it was, and does not show the change: take it anew.
- The rest of the document keeps its order and its numbers as they were written.
- **If the document was read with `duplicates`** and the object has the key more than once, `Set` and its sisters put the new value in the place
  of the last one and take all the others away. `Remove` takes all of them away.
- Each call copies the whole document. To make many changes in a large one, build a new one, and take over with `PutValue` what stays.

## Building

A `Builder` needs no preparation. In an object, `PutInt(b, key, x)`, `PutText`, `PutReal`, `PutNumber`, `PutBool`, `PutNull` and `PutValue` add a
key with its value. In an array, `AddInt(b, x)` and the others add a value. For an array or an object in an object, call `AddKey`, and
then `BeginArray` or `BeginMap`.

These calls give no status. The Builder keeps the first mistake and ignores what follows, and `Finish(b, text, err)` names it:

```text
call 7, in users[1]: a value in an object needs a key before it
```

The number counts your calls from 1, and `PutInt` is one call. `FinishValue(b, doc, err)` gives a `Value` instead of a text. Both leave the Builder
empty, also after a failure. A key that you add twice is `Duplicate`.

## Writing

| Call | What it writes |
|---|---|
| `Format(doc)` | One line without blanks. |
| `FormatIndented(doc, spaces)` | Every value on its own line. |
| `FormatBytes(doc, spaces)` | The same as the bytes of UTF-8. |
| `FormatForHTML(doc)` | One line for `<script type="application/json">`, and only for that. |

Objects keep the order of the text or of your calls, so the same document always gives the same text. Only quotes, backslashes and control
characters are escaped.

None of them has a status. As with every `STRING`, the program stops if there is no memory for the text, and so does a `Builder`.

**To put JSON into a page of HTML, take `FormatForHTML`, put it inside a script element with `type="application/json"`, and read it there with
`JSON.parse`:**

```html
<script type="application/json" id="data">...</script>
<script>const data = JSON.parse(document.getElementById("data").textContent)</script>
```

It writes `<`, `>`, `&` and two rare line ends as escapes. Otherwise a string with `</script>` in it would end the element, and what follows would
be part of the page. Every reader of JSON gets the same values from it. It is safe in no other place:

- **Never in an attribute.** Quotes come out as they are, and the first one would end the attribute.
- **Never as an expression in JavaScript**, such as `const data = ...`. A key `__proto__` would set the prototype of the object there.

## Files

```oberon
MODULE Main;
(* Count the runs of this program in a file. *)
IMPORT JSON := JSON.Document, Console := IO.Console, Text;

PROCEDURE main(): INTEGER;
VAR doc: JSON.Value; err: JSON.Error; status, logins, ignored: INTEGER; line: STRING;
BEGIN
  logins := 0; status := JSON.LoadFile("user.json", doc, err); line := JSON.Explain(err);
  IF status = JSON.FileMissing THEN status := JSON.Ok              (* the first run: begin with an empty document *)
  ELSIF status = JSON.Ok THEN status := JSON.GetInt(doc, "logins", logins); line := "logins: " + JSON.Describe(status) END;
  IF status = JSON.Ok THEN status := JSON.SetInt(doc, "logins", logins + 1); line := "logins: " + JSON.Describe(status) END;
  IF status = JSON.Ok THEN status := JSON.SaveFile("user.json", doc, err); line := JSON.Explain(err) END;
  IF status = JSON.Ok THEN line := "logins: " + Text.FromInt(logins + 1) END;
  ignored := Console.PrintLine(line)
RETURN status
END main;
END Main.
```

The first run prints `logins: 1`, the next one `logins: 2`.

`SaveFile` writes with an indent of 2 spaces and a line end after the last line. It makes a new file and gives it the name of the old one when
it is whole. So another program sees the old file or the new one, and a failure leaves the old one. It also means:

- The new file can be read and written only by its owner, whatever the rights of the old one were. A read-only file is replaced too.
- If the path is a symbolic link, the link is replaced by the file, and what it pointed to stays as it was.
- A program that is killed in between can leave a temporary file beside it.

## Many values, one after the other

`JSON.Sequence` reads and writes files of many values, such as [JSON Lines](https://jsonlines.org), also called NDJSON. Only one value is in memory at a
time, so a file can be larger than that.

```oberon
MODULE Main;
(* Add an event to a log with one JSON value on each line. *)
IMPORT JSON := JSON.Document, Lines := JSON.Sequence, Console := IO.Console, Text;

PROCEDURE main(): INTEGER;
VAR w: Lines.Writer; r: Lines.Reader; b: JSON.Builder; doc: JSON.Value; err: JSON.Error; count, status, ignored: INTEGER;
BEGIN
  count := 0; status := Lines.Create(w, "log.jsonl", err);      (* the old file is there until Finish *)
  IF status = JSON.Ok THEN
    status := Lines.Open(r, "log.jsonl", err);
    IF status = JSON.FileMissing THEN status := JSON.Ok         (* the first run *)
    ELSIF status = JSON.Ok THEN
      WHILE (status = JSON.Ok) & Lines.Next(r, doc, err) DO status := Lines.AddValue(w, doc, err); INC(count) END;
      Lines.Close(r); status := err.code                        (* Ok: the old file ended after a whole value *)
    END
  END;
  IF status # JSON.Ok THEN Lines.Cancel(w)                      (* the old file stays as it was *)
  ELSE
    JSON.BeginMap(b); JSON.PutInt(b, "id", count); JSON.PutText(b, "event", "login"); JSON.EndMap(b);
    status := Lines.Add(w, b, err); status := Lines.Finish(w, err)    (* Finish also gives an earlier failure *)
  END;
  IF status = JSON.Ok THEN ignored := Console.PrintLine("events: " + Text.FromInt(count + 1)) ELSE ignored := Console.PrintLine(JSON.Explain(err)) END
RETURN status
END main;
END Main.
```

The first run prints `events: 1`, the next one `events: 2`. It reads and writes the whole file each time. For a long log, add many values in
one run, or begin a new file each time and give it another name.

| Call | What it does |
|---|---|
| `Open(r, path, err)`, `OpenWithin(r, path, limits, err)` | Open a file to read. The limits hold for each value. |
| `Next(r, doc, err)` | The next value, or `FALSE` at the end. |
| `Line(r)` | In which line the value begins that `Next` gave last. `JSON.Line(doc)` counts from the start of the value. |
| `Close(r)` | Close it, also after a failure. |
| `Create(w, path, err)` | Begin a new file. The old one stays until `Finish`. |
| `Add(w, b, err)`, `AddValue(w, doc, err)` | Write what a Builder has, or a value of a document, on a line of its own. |
| `Finish(w, err)`, `Cancel(w)` | Give the file its name, or give it up. |

When `Next` is `FALSE`, `err` says why, and its place is that in the whole file:

- **`err.code` is `Ok`**: the file ended after a whole value. All is well. The last line needs no line end.
- **`err.cut`**: the last value is not finished, as when the program that wrote it was stopped. Only a number can hide that: `12` may have been `1234`.
- **Otherwise** the value there is damaged or over a limit. All before it were good, and nothing after it is read, because nobody knows where the next
  one begins. If each value of your file is on one line, and you want to go on after a bad one, take the lines apart yourself, and give each
  to `ParseBytes`.

Between values there may be any number of blanks and line ends. One must stand after a number, `true`, `false` and `null`. A value may stand on
several lines.

**For values that you have as `BYTES`**, call `JSON.ParseNext(data, at, doc, err)` with `at := 0` WHILE `at < LEN(data)`: it moves `at` to the next
value. If the bytes come in pieces, as from a network, `err.cut` says that more of them could change the answer:

- **With `Syntax`** the value goes on after the last byte. If `err.offset` is `LEN(data)`, there were only blanks, and no value has begun.
- **With `Ok`** the value is a number, `true`, `false` or `null`, and ends at the last byte: `12` may be the start of `1234`, and `true` that of
  `truefalse`, which is wrong. It begins at `err.offset`. Read it again from there when more has come. If no more comes, it is whole.

In every other case `err.cut` is `FALSE`: a string, an array or an object shows its end itself, and so does a blank after a number or a word.
This procedure reads what is whole, and leaves the rest until more has come:

```oberon
(* held: all bytes so far. at: up to where they were read, 0 at first. last: no more will come. FALSE if err says what is wrong. *)
PROCEDURE ReadOn(held: BYTES; VAR at: INTEGER; last: BOOLEAN; VAR err: JSON.Error): BOOLEAN;
VAR doc: JSON.Value; from: INTEGER; good, wait: BOOLEAN;
BEGIN
  good := TRUE; wait := FALSE;
  WHILE good & ~wait & (at < LEN(held)) DO
    from := at; good := JSON.ParseNext(held, at, doc, err) = JSON.Ok;
    IF err.cut & ~last THEN at := from; good := TRUE; wait := TRUE            (* read it again with more *)
    ELSIF good THEN Use(doc)
    ELSIF err.cut & (err.offset = LEN(held)) THEN good := TRUE; wait := TRUE  (* only blanks *) END
  END
RETURN good
END ReadOn;
```

## Errors

`Explain(err)` is one sentence with the place, for a person or a log:

```text
config.json, line 2, column 2: the key port is already defined on line 1
```

It can hold a key of the document, but never a value, and control characters in it are escaped. The fields of `err` have the same for a program:

| Field | |
|---|---|
| `code` | The status that the call gave. |
| `name` | The name of the file. |
| `line`, `column`, `offset` | Where: lines and columns from 1, in characters, and bytes from 0. In a file of many values, in the whole file. |
| `key`, `firstLine`, `firstColumn` | For `Duplicate`: the path of the key, and where it was before. |
| `call`, `path` | For a Builder: which of your calls, and in which array or object. |
| `cut` | The text ends in the middle of the value. Perhaps more comes. |

`Describe(status)` puts a status in words without a place. The statuses:

| Status | Meaning |
|---|---|
| `Ok` | It worked. It is 0. |
| `Missing` | There is no value at that path. |
| `WrongType` | There is one, but of another kind. |
| `InvalidPath` | The path is not written correctly. |
| `Syntax` | This is not JSON. |
| `Duplicate` | An object has the same key twice. |
| `InvalidUTF8` | The input is not UTF-8. |
| `Overflow` | The variable cannot hold the number. |
| `TooLarge` | The input is over one of the limits. |
| `InvalidRange` | A limit is below 1, or a position is outside the data. |
| `NoSpace` | There is not enough memory. |
| `FileMissing` | There is no such file. |
| `CannotRead` | The file cannot be read. `Explain` says why. |
| `CannotWrite` | The file cannot be written. The old one is as it was. |
| `InvalidState` | The calls do not fit together, or nothing was read into the Value. |
| `InvalidValue` | NaN and infinity cannot be written as JSON. |

## Limits

`Defaults(limits)` sets what `Parse` and `LoadFile` use. It is meant for input from strangers:

| Field | Default | Without it |
|---|---|---|
| `bytes` | 16 MiB | One message can take all the memory. |
| `depth` | 100 | Nothing breaks. It refuses what no honest sender writes, and what other programs may fail on. |
| `entries` | 2,000,000 values | A small message can take much memory: a value of one character needs many times that. |
| `duplicates` | `FALSE` | See [What is JSON](#what-is-json). |

`ParseWithin` and the others take your own, and none of the numbers has a highest value: memory is the only end. Whoever raises them takes over
what they protect. To build or change a document there is no limit. [LIMITS.md](LIMITS.md) gives the reason for every fixed number in the code.

## Event by event, without a heap

Module `JSON` reads one event after the other: an object begins, a key, a string, a number, an object ends. It writes into an array of yours. It
allocates nothing, so it works with `oberon build . --heap none`.

```oberon
MODULE Main;
(* Find the port in an object that comes in pieces, and write an object with the next port. Nothing here needs a heap. *)
IMPORT JSON, Bytes;

(* Stands for a socket or a file: the next bytes of the text, 7 at most. FALSE if these are the last. *)
PROCEDURE Receive(text: ARRAY OF CHAR; VAR at: INTEGER; VAR data: ARRAY OF BYTE; VAR part: Bytes.Range): BOOLEAN;
BEGIN
  part.start := 0; part.count := 0;
  WHILE (part.count < 7) & (at < LEN(text)) & (text[at] # 0X) DO data[part.count] := ORD(text[at]); INC(part.count); INC(at) END
RETURN (at < LEN(text)) & (text[at] # 0X)
END Receive;

(* Ok, or why there is no port. If the key is there twice, the last one counts. *)
PROCEDURE FindPort(text: ARRAY OF CHAR; VAR port: INTEGER): INTEGER;
VAR r: JSON.Reader; limits: JSON.Limits; e: JSON.Event; part: Bytes.Range; data: ARRAY 16 OF BYTE; scratch: ARRAY 100 OF BYTE;
  status, found, at: INTEGER; more, mine: BOOLEAN;
BEGIN
  JSON.Defaults(limits); ASSERT(JSON.Reset(r, limits)); found := JSON.WrongType; mine := FALSE;
  at := 0; more := Receive(text, at, data, part);
  REPEAT
    status := JSON.Next(r, scratch, data, part, ~more, e);
    IF status = JSON.NeedMore THEN more := Receive(text, at, data, part)
    ELSIF (status = JSON.Ready) & (e.depth = 1) THEN              (* directly in the outer object *)
      IF mine THEN found := JSON.AsInt(e, scratch, port) END;
      mine := (e.kind = JSON.Key) & JSON.IsText(e, scratch, "port"::bytes)
    END
  UNTIL (status # JSON.Ready) & (status # JSON.NeedMore);
  IF status = JSON.End THEN status := found END                   (* the whole text was JSON *)
RETURN status
END FindPort;

PROCEDURE main(): INTEGER;
VAR text: ARRAY 64 OF CHAR; w: JSON.Writer; out: ARRAY 64 OF BYTE; whole: Bytes.Range; port, used, status: INTEGER;
BEGIN
  text := "{\"host\": \"localhost\", \"port\": 9000, \"old\": {\"port\": 80}}"; status := FindPort(text, port);
  used := 0; whole.start := 0; whole.count := 4;
  IF status = JSON.Ok THEN status := JSON.BeginMap(w, out, used) END;
  IF status = JSON.Ok THEN status := JSON.WriteKey(w, out, used, "port"::bytes, whole) END;
  IF status = JSON.Ok THEN status := JSON.WriteInt(w, out, used, port + 1) END;
  IF status = JSON.Ok THEN status := JSON.EndMap(w, out, used) END;
  IF status = JSON.Ok THEN status := JSON.Finish(w) END;          (* the first used bytes of out are {"port":9001} *)
  IF status = JSON.Ok THEN ASSERT((used = 13) & (out[11] = ORD("1"))) END
RETURN status
END main;
END Main.
```

It prints nothing; its exit status is 0.

### The reader

Call `Reset` once, then `Next` until it gives something else than `Ready`. `Next` reads from `data` the part `remaining`, and moves it forward. An
`Event` has a `kind`, the `offset` where it begins, and the `depth`: how many arrays and objects are around it.

- **A key, a string or a number** is in `scratch`, `e.count` bytes from 0 on, until the next call. Keys and strings are without quotes and
  escapes. `scratch` has to be as long as the longest one that you accept.
- **`NeedMore`**: all bytes are used, and the event is not whole. Load more and call again with the same `scratch`. The text can be cut
  anywhere, also inside a character.
- **`final`** says that nothing comes after these bytes. Without it, the end of a number at the very end cannot be known, and `End` never comes.
- `AsInt` and `AsReal` give what a number is worth, by the rules of [Numbers](#numbers).
- `IsText(e, scratch, "port"::bytes)` compares a key or a string with a text of yours: all bytes of its UTF-8, after the escapes, so `"\u0070ort"` is
  `port`. Capital letters count. A key and a string are always whole in one event, however the input is cut.
- **A key that is there twice is not noticed here.** That would need memory for all keys. `JSON.Document` refuses it.
- After a failure `ErrorAt` says where it was, and only a `Reset` helps.
- **`offset`, `ErrorAt` and `Offset` count bytes from the last `Reset`.**

`Defaults` sets a `depth` of 100 and 16 MiB for the whole value, `root`. The depth can go up to `MaxDepth`, 4,096. For more, give an array of yours to
`ResetWithStack` and `NextWithStack`.

**Many values one after the other**, such as one on each line: when an event has `complete`, the value is whole. Add `Offset(r)` to a sum of yours,
call `Reset`, and go on with `Next` and the same `remaining`. `Empty` is the end of the stream then. The sum and `e.offset`, or the sum and
`ErrorAt(r)`, are a place in the whole stream. With a heap, `JSON.Sequence` does this for you.

### The writer

A `Writer` needs no preparation. `BeginMap`, `WriteKey`, `WriteText`, `WriteInt`, `WriteReal`, `WriteNumber`, `WriteBool`, `WriteNull`, `BeginArray`, `EndArray` and
`EndMap` each append at `used`, with commas and escapes. `Finish` says whether the value is whole. `ResetWriter` begins another one.

- If a call does not succeed, nothing was written. The longest string has to fit in the array. After `NoSpace` send away what is in the array, set `used` to 0, and make the same call again.
- Text comes as a part of an array of bytes, which must be another array than the one that is written to.

### Its statuses

A name that `JSON.Document` has too is the same status with the same number.

| `JSON` | Meaning |
|---|---|
| `Ok`, `Ready` | It worked; there is an event. |
| `End` | The input ended after one whole value. |
| `NeedMore` | All input was used, and more can come. |
| `Truncated` | The input ends inside the value. |
| `Empty` | There was nothing but blanks. |
| `Trailing` | Something follows after the value. |
| `Syntax` | This is not JSON. |
| `InvalidUTF8` | A string or a key is not UTF-8. |
| `Overflow` | The variable cannot hold the number. |
| `WrongType` | The event is no number, or no whole one. |
| `TooLarge` | A token is longer than `scratch`, or the value longer than `root`. |
| `TooDeep` | More is open than `depth`, or for a Writer than `MaxDepth`. |
| `NoSpace` | The array has no room for this. |
| `InvalidRange` | `used` or a range is outside the array. Nothing changed. |
| `InvalidState` | The reader was not reset or failed before, or this cannot be written here. |
| `InvalidValue` | NaN and infinity cannot be written. |

## What it does not do

- No comments, trailing commas or other dialects such as JSON5.
- No JSON Schema, no JSON Pointer or JSONPath: paths are written as shown above.
- No canonical form for signatures, RFC 8785. The output is stable, but its order is that of the document.
- No reading into records of yours: ask for each value.
- No appending to a file of many values: the example above copies it.

## What was checked

Tested on macOS arm64 and Linux x86-64, debug and optimized, and on macOS with Oberon 1.2.0 and 1.4.0.

- `tests/core` gives the reader every text in pieces of each size from 1 byte on, and the writer every room that is too small.
- `tests/oracle` compares documents, places, output and changes with stored answers that another JSON reader gave.
- `tests/damage` cuts small documents at every byte, puts every byte in every place and between, and takes each out. What is JSON and where it
  is wrong is decided there by a third reader, written only for this test after the grammar of the RFC.
- `tests/sequence` cuts a file of many values at every character, and bytes at every byte, and moves what is in the file over the place where it
  is read in pieces. `tests/small` reads long runs of blanks with a heap that is shorter than they are.
- `tests/large` reads and changes documents of 20,000 levels, of 300,000 values, and with 30,000 keys in one object.
- `tests/document` and `tests/contract` check every call, status and message, also with input that is wrong.

101 mistakes were put into the code on purpose, one at a time, and a test noticed each of them.

## Running the tests

```sh
git clone https://github.com/frogfishio/oberon-json.git
cd oberon-json
gritpack sync
for test in core contract document oracle damage sequence large readme; do oberon run --release --member tests/$test; done
oberon run --release --heap-size 16M --member tests/small
```

Each prints `all checks passed`, or stops at the check that failed.

## Licence

MIT, see [LICENSE](LICENSE).
