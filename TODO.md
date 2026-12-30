# What remains

- [ ] `JSON.Sequence` cannot append to a file, as `CBOR.Sequence` cannot: that needs a way to see that the last value there is whole.
- [ ] A Writer of module `JSON` that goes deeper than `MaxDepth`, with an array of the caller, when somebody needs it.
- [ ] Not planned until somebody needs it: schemas, comments, the canonical form of RFC 8785, JSON Pointer.
- [ ] STOPGAP: `Encoded` in `src/JSON/Document/Room.ob` is there because `Text.Encode` of the stdlib 1.0.0 joins single characters. Remove
  it, here and in CBOR.Document, when the stdlib does it in blocks.
- [ ] STOPGAP: `Frozen` in `src/JSON/Document/Room.ob` is there because `Managed.Freeze` of the stdlib 1.0.0 copies a part of an array byte
  by byte. Remove it when the stdlib is better there.
- [ ] STOPGAP: `Quote`, `IsUnsafe` and the text steps of a path in `src/JSON/Document/Access.ob` are also in the libraries for CBOR, TOML and
  YAML. One shared place in the stdlib would replace the copies.
- [ ] A source in the array that is written to, or `scratch` as `data`, is a mistake that the library cannot notice, because Oberon has no
  way to ask if two arrays are the same.
- [ ] `tests/oracle` holds stored answers. The program that made them is gone; a new one should be written in Oberon.
