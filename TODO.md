# JSON · current scope

The original [plan](evidence/archive/TODO.md) is retained. The 0.1.0 candidate
provides a bounded UTF-8 event reader and staged token writer. It keeps number
lexemes exact, leaves duplicate-key policy to callers and has no DOM.

- [x] Exercise fragmented strings, surrogate pairs, raw numbers, invalid input,
  writer retries, three profiles and independent implementation mutations.
- [x] Run the installed heap-free consumer and a separate allocating nested
  record caller with Arena retention across scratch reuse.
- [x] Support caller-owned nesting stacks for reader and writer without heap allocation.
- [ ] Defer schema binding, comments, canonicalization, full Residiuum schema
  compatibility and typed unsigned conversion until separately scoped.
