# Changelog

All notable changes to MiniDoc are documented in this file.

## 0.5.1 — 2027-01-02

This maintenance release updates the embedded MiniLang frontend to 1.3.49 and fixes four issues found while documenting Classic and Modern projects.

- Keep documentation attached to Classic methods with visibility modifiers.
- Render unnamed native parameters with their original types and match documentation by position (arg1, arg2, ...).
- Index same-named local callbacks in separate branches independently while retaining duplicate declaration diagnostics.
- Stabilize fractional SVG coordinates across compiler versions.

Older Classic projects using newly reserved identifiers such as binary or override may still require an older frontend. Check diagnostics before relying on coverage totals.

## 0.5.0 — 2026-12-08

- Add MiniLang Modern (`.ml2`) alongside Classic (`.ml`) using the shared 1.3.21
  compiler frontends. Discover both extensions and resolve cross-dialect imports,
  reporting dotted-path ambiguity across extensions and import roots.
- Preserve original Modern declarations and parameter defaults in HTML and
  Markdown, including type-first contracts, modifiers, escaped identifiers,
  constructors, named arguments, operators, binary/extern layouts, and lambdas.
- Attach Modern documentation using lexical string/comment boundaries and exact
  declaration positions, including inline block comments and UTF-8/CRLF source.
- Measure brace-based callable spans and Modern lexical source lines. Count
  three-part `for` loops from their source structure, excluding generated control
  variables and branches from complexity and statement counts.
- Add mixed-syntax integration fixtures and a dedicated Modern metrics suite to
  both build scripts; regenerate MiniDoc's HTML and Markdown API reference.

## 0.4.9 — 2026-11-26

- Index graph entities, ownership, nodes, and edges while rendering relation
  graphs, avoiding repeated full-symbol scans in large projects such as MiniQuake3.
- Preserve graph ordering, dependency visibility, unresolved relations, and node
  limits; compare SVG output with reference results from the previous renderer.
- Add a large-symbol-table regression and regenerate the HTML and Markdown API
  reference with the updated generator.

## 0.4.8 — 2026-11-26

- Build and test with the MiniLang 1.3.11 frontend and runtime.
- Preserve fixed `var` binding contracts in global and namespace signatures,
  including optional types, without changing legacy one-write annotations.
- Preserve Unicode and escape control characters in string constants and
  parameter defaults. Render Markdown table code cells without doubling
  backslashes or breaking on backticks, pipes, or HTML characters.
- Count conditional inline-assembly branches inside struct-field and array
  assignments, including array-index expressions.
- Document and test the Windows, Linux, and MinUX preprocessing targets.
- Regenerate the HTML and Markdown API references from current repository
  sources with reproducible, timestamp-free output.

## 0.4.7 — 2026-11-23

- Build and test with MiniLang compiler 1.3.10 on Windows and Linux.
- Refresh the compiler and standard-library references for MiniLang 1.3.10.
- Regenerate MiniDoc's own HTML and Markdown API reference.

## 0.4.6 — 2026-11-14

- Build and test with MiniLang compiler 1.3.8 on Windows and Linux.
- Verify documentation of the 1.3.8 standard library's FileHandle and TLS
  methods and owning TCP/UDP socket types against the actual compiler sources.
- Raise the generator's default virtual heap reserve to 16 GiB for large
  repositories while keeping committed pages demand-driven and shrinkable.
- Build declaration symbols in a growable vector with a transient hash index,
  avoiding repeated full-array copies and linear duplicate/parent lookups.
- Build call references and relations in vectors and resolve call/type names
  through an indexed lookup instead of rescanning every symbol per reference.
- Resolve relation sort keys through a transient id-to-name index; this avoids
  a symbol-table scan for both endpoints of every call edge in large projects.
- Precompute folded and original byte keys for deterministic symbol sorting,
  avoiding repeated case conversion and allocation during merge comparisons.
- Sort filename and output-manifest lists with a stable merge sort so large
  generated references do not spend quadratic time ordering their pages.
- Index function source positions while collecting metrics, avoiding a full
  symbol-table scan for every function in large projects.
- Regenerate MiniDoc and repository API references with the current frontend.

## 0.4.5 — 2026-11-09

- Document MiniLang classes as a separate type kind, including inherited base
  classes, visibility, field defaults, constructor signatures, and method
  override, abstract, and final modifiers.
- Document interface inheritance and resolve class and interface `extends`
  relations in the type graph and generated HTML and Markdown.
- Build and test with MiniLang compiler 1.3.3 and regenerate the self-hosted
  HTML and Markdown API reference.

## 0.4.4 — 2026-10-31

- Build and test with MiniLang compiler 1.3.0 and its updated standard library.
- Count typed inline x64 assembly conditional jumps in callable cyclomatic and
  cognitive complexity metrics, including jumps nested in expressions.
- Preserve configured revision labels such as `shared-stdlib-1.3.0` in full;
  abbreviate only Git commit hashes.
- Regenerate the self-hosted HTML and Markdown API reference.

## 0.4.3 — 2026-09-05

- Added first-class documentation for user-defined unary and binary operators,
  including overload-safe identities, source-level signatures, search entries,
  declaration comments, contract coverage, and per-operator code metrics.
- Prevented compiler-internal `__operator_*` lowering names and implicit static
  modifiers from leaking into generated HTML or Markdown documentation.
- Added structured support and diagnostics for `std.test` declaration tags,
  including callback signatures, fixture uniqueness, categories, coverage
  targets, skips, and positive millisecond timeouts.
- Added HTML and Markdown test inventories and rendered test metadata on
  declaration pages.

## 0.4.2 — 2026-09-02

- Fixed function LOC detection when a function body contains the string literal
  `"function"`; normalized string tokens can no longer masquerade as nested
  declarations and collapse long functions to one reported line.
- Added `output.include_timestamp`, `--no-timestamp`, and `SOURCE_DATE_EPOCH`
  support so separately generated documentation trees can be byte-identical.
- Added regressions for both the LOC edge case and reproducible timestamp
  conversion, suppression, and rendering.

## 0.4.1 — 2026-09-02

- Fixed declaration source locations when a field, enum variant, or other symbol
  name also appears in its own documentation comment.
- Made constant signature rendering robust for `void` and other values that do
  not have a string representation.
- Added regression coverage for declaration comments that mention their target
  names and for the corrected source positions.

## 0.4.0 — 2026-09-02

- Added documentation coverage for API declarations, parameters, fields, constants, globals, enum variants, and the combined documentation contract.
- Added configurable warnings for missing `@param` and `@returns` documentation, known generic summaries, and summaries reused above a configurable threshold.
- Added `none`, `summary`, and `full` dependency-output modes; the default summary mode keeps imported libraries out of project API indexes while preserving a compact inventory.
- Added package-level graph aggregation, duplicate-edge removal, dependency-boundary filtering, and empty-graph suppression, with symbol-level graphs still available on demand.
- Added automatic Git `HEAD` detection and explicit source-revision metadata in HTML and Markdown output.
- Added stale generated-file cleanup based on the previous safe output manifest.
- Added interface-method documentation association and inherited `@internal` visibility for container members.
- Made diagnostic collection linear so large warning sets no longer degrade quadratically.
- Removed residual constant-signature debug output and added regression coverage for constant extraction.
- Expanded the MiniLang test suite for dependency modes, contract quality, summary quality, granular coverage, source revisions, and scalable graphs.

## 0.3.0 — 2026-09-02

- Added project introductions, project statistics, and structured navigation to generated home pages.
- Added LOC, cyclomatic complexity, cognitive complexity, duplicate-code, Halstead, maintainability, and documentation-coverage metrics.
- Added deterministic case-insensitive ordering throughout HTML and Markdown output.
- Added generator version and local generation time to generated documentation.
- Added responsive navigation and package cards for long names.
- Added `MD1201` warnings for project source files without recognized license headers.
- Added complete MiniDoc source annotations and committed self-generated HTML and Markdown API documentation.

## 0.1.0 — 2026-09-02

- Added the self-hosted MiniLang analysis pipeline.
- Added offline HTML and GitHub-compatible Markdown renderers.
- Added imports, calls, and interface-implementation SVG graphs.
- Added configuration loading, diagnostics, deterministic manifests, and the MiniLang test suite.
