# Changelog

## 0.1.0

- The first version: a streaming event reader that keeps numbers as written,
  and a writer that builds each token whole or not at all. Both work without
  allocating, with their own frames for 64 levels or a stack of yours for any
  depth.
