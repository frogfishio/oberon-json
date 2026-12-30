# Limits

What you can set, and what it is for, is in the README under "Limits". This page gives the reason for each number that stands in the
code.

## defaults
- Value: 16777216, 100, 2000000
- Why: `Defaults` protects a program that reads input from strangers, in `JSON.Document` and in `JSON`. Without `bytes` or `root` one
  message could take all the memory, or never end. Without `entries` a small message could take much: a value that has one character in
  the text needs many times that while it is read. `depth` protects nothing in this library, which does not call itself for
  each level; it refuses what no honest sender writes, and what other programs may fail on. You can set each of them, and none has a
  highest value but the `depth` of a reader without a stack of yours, see depth-without-a-heap.
- At the limit: `Parse`, `LoadFile` and the others give `TooLarge`, and `Explain` says which limit it was. `Next` of module `JSON` gives
  `TooDeep` or `TooLarge`.

## depth-without-a-heap
- Value: 4096, 512
- Why: a Reader and a Writer remember for each open array or object which of the two it is, one bit each. They work without a heap, so
  the bits are in an array of fixed length inside them, 512 bytes for 4,096 levels. A longer one would make each of them larger, also for
  input that is three levels deep. To read deeper input, `ResetWithStack` takes an array of yours. A Writer has no such call until somebody
  needs one. A Builder of `JSON.Document` has no limit.
- At the limit: `Reset` refuses a larger `depth`, and `BeginMap` and `BeginArray` of a Writer give `TooDeep`.

## largest-exponent
- Value: 100000000000000000
- Why: the exponent of a number can have any number of digits, and an INTEGER cannot. A number with this exponent is out of range, or
  no whole number, whatever stands before the exponent: that would need more digits than any memory has.
- At the limit: the digits of the exponent that follow are not read. The answer is the same.

## fixed-by-the-standard
- Value: 2, 3, 4, 5, 6, 7, 8, 9, 10, 16, 20, 24, 32, 64, 65, 128, 191, 256, 55296, 56319, 56320, 57343, 2147483648,
  9223372036854775807
- Why: RFC 8259, UTF-8 and the size of a byte, a SET or an INTEGER fix them: the four digits after \u, the halves of a surrogate pair,
  which bytes a character may have, the letters of true, false and null, the longest INTEGER in digits, and how a number is laid out in
  bytes. A document remembers eight numbers for each value, with four bytes each as long as they fit, and with eight for larger
  documents. With any other number the result is wrong.
- At the limit: nothing happens. No input can reach these numbers as a limit.

## sizes-of-room
- Value: 16, 64, 256, 1024, 4096, 16384, 65536, 262144, 1048576, 4194304, 16777216, 67108864, 268435456, 1073741824, 4294967296,
  17179869184, 68719476736, 274877906944, 1099511627776
- Why: the length of an array is fixed in Oberon, so `JSON.Document` has one array for each of many sizes, each four times as long as
  the one before, and works in the smallest that fits. It is freed before the call returns. What is not used of it takes addresses, but
  no memory.
- At the limit: a document whose index needs more than 1 TiB gives `NoSpace`. That is more than 16,000,000,000 values. No machine that we
  know has the memory for it.

## levels-of-a-builder
- Value: 4096, 2048, 256, 64
- Why: a Builder remembers for each open array or object which of the two it is, one bit each. The innermost 4,096 are in the record;
  when they are full, 2,048 of them, 256 bytes, move to a value of type BYTES that grows.
- At the limit: nothing happens. The depth of a document that is built has no limit but the memory.

## blocks-for-copying
- Value: 64, 128, 512, 1024, 4096, 16384
- Why: bytes are gathered in an array and added to a value of type BYTES or STRING a block at a time, because adding them one by one
  copies the whole value each time. The reader of a document takes the input in pieces of 4,096 bytes.
- At the limit: nothing happens. The block is handed over and the next one begins.

## first-reading-of-a-value
- Value: 65536
- Why: `JSON.Sequence` reads a file in pieces of this size, because it does not know how long the next value is. Smaller pieces would need more
  calls to the system.
- At the limit: nothing happens. For a longer value it reads on until it has twice as much as before, up to the limit `bytes`.

## length-of-a-name
- Value: 200
- Why: `Explain` puts names of files, paths and keys into its sentence, and those can come from a stranger. Without this a log could get
  a line of a megabyte.
- At the limit: the name is cut after 200 characters and `...` follows. The Error itself has the whole name.
