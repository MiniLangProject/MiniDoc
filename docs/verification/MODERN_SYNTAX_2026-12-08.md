# MiniDoc 0.5.0 Modern syntax verification

Date: 2026-12-08.

## Build inputs and scope

MiniDoc 0.5.0 was built on Linux x64 using the self-hosted MiniLang compiler
**1.3.21** and its frontend/standard-library sources. The published compiler
revision is
[`c331063f0455cddbbc77e9e91c12241297a399fc`](https://github.com/MiniLangProject/MiniLangCompilerML/commit/c331063f0455cddbbc77e9e91c12241297a399fc).
The final MiniDoc GitHub revision is recorded in each archive's `BUILD_INFO.txt`,
after source publication; the report does not substitute a local preparation
commit for that published revision.

The generator is built from Classic source. It imports both compiler frontends,
selects one per input extension, and analyzes the shared AST. Modern token helpers
preserve source presentation and positions; they do not implement a separate
language grammar.

## Results

| Check | Result |
| --- | --- |
| Classic regression suite | 145/145 passed |
| Modern syntax integration suite | 64/64 passed |
| Modern metrics suite | 27/27 passed |
| Total automated checks | **236/236 passed**, process exit 0 |
| Strict mixed fixture | 4 files, 32 symbols, 0 warnings |
| Strict self-documentation | 40 files, 2,619 symbols, 0 warnings |
| Independent self-documentation regeneration | All 71 HTML-tree files and 68 Markdown-tree files byte-identical |
| Linux image | Built and executed; reports `MiniDoc 0.5.0` |
| Windows image | Cross-compiled successfully; AMD64 PE32+ header verified |

Final executable SHA-256 values:

| File | SHA-256 |
| --- | --- |
| `minidoc` (Linux x64) | `46e975d5ce85f827974a328d9ba42f0d27083b95a8e6bda8cc7ba93da682aff8` |
| `minidoc.exe` (Windows x64) | `33f4e3f02a0c3ff48c801e8586ff4a7f150b3bed4bd0193cb41eb66639b503ed` |
| Builder `mlc_linux_x64` 1.3.21 | `b007bef583c48e5a6f4a4494ce32a348fbce723be407822d885808ece582c34c` |

## Reproduce the Linux build and suites

With `MiniDoc` and `MiniLangCompilerML` as sibling checkouts, run from MiniDoc:

```bash
MINILANG_COMPILER=../MiniLangCompilerML/build/mlc_linux_x64 bash ./build.sh
```

The script builds the Linux executable and runs three independent MiniLang test
programs:

| Suite | Coverage |
| --- | --- |
| `tests/runtests.ml` | Existing Classic behavior, rendering, graph reference fixtures, configuration, target preprocessing, diagnostics, dependency handling, metrics, and standard-library declarations |
| `tests/modern_syntax.ml` | Mixed imports, ambiguity, declaration signatures, source-spelled defaults, scoped comments, Unicode/CRLF positions, compile directives, recovery, graph edges, both renderers, and deterministic output |
| `tests/modern_metrics.ml` | Modern lexical metrics, physical lines, exact callable spans, nested functions, all loop forms, and source-level three-part-loop complexity |

The mixed fixture is also checked with strict documentation validation:

```bash
build/minidoc --config tests/fixtures/modern/minidoc.toml \
  --check --strict --target linux-x64
```

It contains four source files, 32 symbols, and no documentation warnings. Its
entry imports a Classic module and a Modern module, the Classic module imports
Modern, and an uppercase `.ML2` orphan is discovered independently.

## Targeted regression cases

- Type-first globals, persistent contracts and `checked<T>` remain distinct.
- Original parameter defaults preserve `new`, named argument colons, arrays with
  nested commas, typed lambdas, optional `null`, and inline assembly.
- Interfaces, abstract/final classes, visibility, overrides, named constructors,
  operators, binary structs, extern functions, and empty extern structs retain
  their source declarations and model relationships.
- Extern type detection works with minimal whitespace, including
  `extern struct@dynamic { i32 number; }`.
- Enum declarations keep negative values, arithmetic parentheses, escaped member
  references, and implicit successors without guessing their numeric values.
- Braces and documentation-looking text inside multiline string literals cannot
  create declarations or comments. Inline `/** ... */` comments attach to the
  following typed declaration using exact lexical positions.
- Dotted imports diagnose competing `.ml`/`.ml2` modules in one or several roots;
  explicit paths select the requested file, and repeated roots are deduplicated.
- Keep-going parsing retains declarations surrounding a Modern syntax error.
- Source links retain `.ml` or `.ml2`; UTF-8 columns count code points, and
  preprocessing preserves physical CRLF line positions.
- Three-part loops exclude the compiler's private control flag and generated
  `If`/`While`/`Break` scaffolding from source complexity. Written initializers,
  updates, loop conditions, nested decisions, and assembly branches still count.
- Brace matching isolates functions sharing a line and handles nested functions,
  methods, operators, multiline literals, comments, and assembly in defaults.

An independent source review produced the enum-expression and minimal-whitespace
extern cases above; both are included in the permanent regression suite.

## Self-documentation

The committed HTML and Markdown references are regenerated with:

```bash
build/minidoc --config minidoc.toml --strict
```

The configuration omits generation timestamps and uses the descriptive revision
`MiniDoc-0.5.0`. A second generation into separate output directories is compared
byte for byte with the committed trees, including manifests and navigation.

```bash
build/minidoc --config minidoc.toml --strict \
  --html-out build/selfdoc-repro/html \
  --md-out build/selfdoc-repro/markdown
```

## Windows image

The Windows x64 image is cross-compiled with:

```bash
../MiniLangCompilerML/build/mlc_linux_x64 src/main.ml \
  build/minidoc_windows_x64.exe --target windows-x64 \
  -I src -I ../MiniLangCompilerML \
  --heap-reserve 16g --heap-commit 32m --heap-shrink
```

The output is checked as an AMD64 PE32+ executable. No Windows host or Wine is
available in this build environment, so Windows runtime execution is outside
this verification scope. Linux binaries are executed directly.

## Packaging

After the final source commits are published, run:

```bash
scripts/package-release.sh \
  <final-MiniDoc-GitHub-SHA> \
  c331063f0455cddbbc77e9e91c12241297a399fc
```

The script validates complete source revisions and executable formats, packages
the binaries and accompanying documents with normalized archive metadata, and
writes SHA-256 sidecars. `BUILD_INFO.txt` records the actual published revisions,
compiler version, binary hashes, and the Windows execution limitation. Repeating
packaging with identical files and revisions produces identical archives.

These checks validate MiniDoc extraction and rendering. Runtime semantic parity
between Classic and Modern is tested by the compiler projects themselves.
