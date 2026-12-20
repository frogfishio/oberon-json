# JSON and Jinn event integration

This checkout includes a separate, non-shipped [integration caller](tests/jinn/Main.ob).
It uses a locally supplied Jinn ABI 44 shared library to create and render a
minimal document, focus an editable node, feed synthetic Unicode text and
poll a real event. It checks the event's revision, target, type, source and
decoded text with the `@oberon/json` streaming reader, feeding one byte at a
time. It writes no event text to the log. No SDK, SDK source or event capture
is packaged with JSON.

Jinn owns the renderer's event buffer. The compiler copies the UTF-8 output
of `PollEvent` into an Oberon `STRING` before return, including on failure:
inspect the temporary only on status 0, and stop draining on status 8. The
caller preserves a successful string across a subsequent poll, re-encodes it
as UTF-8 and processes each reader event before reusing scratch. A production
application should also handle statuses other than OK and EMPTY, bound its
input and token storage, and copy any token it needs after the next reader
call. The test's fixed 4096-byte input, 512-byte token and depth-8 budgets
are fixture choices, not limits guaranteed by Jinn. The legacy JSON reader uses at most 64 frames. The caller-supplied stack API permits a larger explicit budget; the caller must allocate enough integer entries and use the stack API consistently.

With the accepted `@oberon/stdlib =1.0.0`, a Linux x86-64 ABI 44 shared SDK
and an absolute compiler path, run each task under the local gate with a
different, existing, empty absolute scratch directory:

```sh
bosun jinn compiler="$C" scratch="$W" stdlib="$L" sdk="$SDK" profile=debug fault=none
bosun jinn compiler="$C" scratch="$W" stdlib="$L" sdk="$SDK" profile=optimized fault=none
bosun jinn compiler="$C" scratch="$W" stdlib="$L" sdk="$SDK" profile=debug fault=wrong
bosun jinn compiler="$C" scratch="$W" stdlib="$L" sdk="$SDK" profile=optimized fault=wrong
```

The `wrong` run changes one expected UTF-8 byte in the disposable client and
must reach its assertion. It is a negative control, not a product mutation.
The SDK is a shared object passed to the compiler as `--object "$SDK"`; the
build also uses `--crt -lc --heap-stats`, and the optimized profile adds
`-O`. Runtime uses the SDK's directory in `LD_LIBRARY_PATH`. The task records
SHA-256 identities for the compiler, SDK, client, both JSON modules, manifest,
candidate `.bosun/json.capsule`, and a deterministic source-level interface inventory. The
inventory includes public constants and procedure signatures and the full
record layouts, including private fields. Reproduce it from the package root
with `awk -f tests/jinn/interface.awk src/JSON.ob src/JSON/Writer.ob > "$W/interface.txt"` and hash that
file with `sha256sum`; this inventory is not a compiler-produced ABI digest.
Successful runs
must report zero live Oberon records. These allocating profiles exercise the
foreign `STRING` output; they are not a heap-free Jinn claim. The existing
JSON-only `bosun test` suite separately covers debug, optimized and heap-free
parsing and writer behavior. Prior accepted capsule evidence remains in
`evidence/stream/accepted/`.

The caller-stack candidate passed six live Jinn runs with zero live records; six wrong-oracle controls reached the intended assertion at line 56. All twelve runs produced source inventory SHA-256 `7e2685728987b2207c4750d09d4945763fbf49a9274f390bcb21aa1b0261f9df`. The caller retains active external stack contents across operations. Existing API compatibility is source-level because private record layout changes. The public registry lookup found the pinned stdlib, but not
`@oberon/json`; local fixture installation does not establish public JSON
availability. Publication remains held.
