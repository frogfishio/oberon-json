# Changelog

## 1.0.0

The first version.

- `JSON.Document`: a whole document as one value. Read it by path, walk through it, change it, build it, write it, load and save files. There
  is no highest size or depth but the memory, and the limits for input from strangers can be set.
- `JSON.Sequence`: files of many values, one after the other, such as JSON Lines, with only one value in memory.
- `JSON`: a reader that gives one event after the other from pieces of input, and a writer into an array of yours, without a heap.
