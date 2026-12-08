# MiniDoc 0.5.0 — Classic and Modern documentation

MiniDoc now documents MiniLang Classic (`.ml`) and Modern (`.ml2`) together.
Each file uses the corresponding MiniLang 1.3.21 parser, followed by the same
documentation, graph, metrics, and rendering pipeline.

## Changes

- Discover both source extensions and follow imports between them. Dotted imports
  search both dialects and diagnose ambiguity; explicit quoted paths select the
  requested extension.
- Preserve Modern signatures and defaults: type-first contracts, `dynamic`,
  `checked<T>`, `null`, escaped identifiers, constructors, named arguments,
  variadic parameters, modifiers, operators, binary layouts, and extern APIs.
- Keep enum expressions in their original spelling, including parentheses and
  escaped member names. Implicit enum values remain implicit in the signature.
- Attach documentation through lexical string/comment boundaries, including
  inline block comments, multiline strings, Unicode columns, and CRLF lines.
- Measure brace-based callable spans and Modern source tokens. Three-part
  `for (init; condition; update)` loops count as source loops; generated control
  variables and branches do not inflate complexity.
- Mark Modern HTML signatures with `language-ml2` and Markdown signatures with
  `ml2` fences. Classic signatures keep their existing presentation.
- Add Modern syntax and metrics regression suites, a Modern guide, and regenerated
  MiniDoc API documentation.

## Use

```bash
./minidoc path/to/main.ml2
./minidoc --config minidoc.toml
```

On Windows, use `minidoc.exe`. Prebuilt executables include both compiler
frontends; no separate compiler checkout is needed to generate documentation.
Building MiniDoc from source requires the MiniLang 1.3.21 compiler sources beside
the MiniDoc checkout.

## Downloads and verification

- `MiniDoc-0.5.0-linux-x64.tar.gz`
- `MiniDoc-0.5.0-windows-x64.zip`
- A `.sha256` sidecar for each archive

Each archive contains the executable, README, license, changelog, Modern guide,
verification report, and `BUILD_INFO.txt` with the exact published source
revisions and binary checksums.

Linux execution, the full Classic and Modern test suites, and deterministic
self-documentation are covered by the verification report: **236/236 checks
passed**, strict self-documentation has no warnings, and both generated trees
were reproduced byte for byte. The Windows x64
image is cross-compiled and checked as PE32+; Windows runtime execution was not
performed in the Linux build environment.

MiniDoc remains a documentation preview. Its existing static call-resolution
limitations still apply; adopting Modern syntax does not add a separate semantic
validation engine to MiniDoc.
