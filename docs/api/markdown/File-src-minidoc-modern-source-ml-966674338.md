# `src/minidoc/modern_source.ml`

[Home](README.md) · [Files](Files.md)

Preserves Modern declaration spelling and locates members in compiler tokens.

Package: [`minidoc.modern_source`](Package-minidoc-modern-source-1880779367.md)

Reachable from entry: **yes**

## Imports

- `minidoc/util.ml` as `util` → [src/minidoc/util.ml](File-src-minidoc-util-ml-1632979029.md)
- `mlc/minilang_parser.ml` as `parser` → `../MiniLangCompilerML/mlc/minilang_parser.ml` — external dependency
- `mlc/tools.ml` as `tools` → `../MiniLangCompilerML/mlc/tools.ml` — external dependency
- `std/string.ml` as `strings` → `../MiniLangCompilerML/std/string.ml` — external dependency

## Declarations

<a id="function-function-minidoc-modern-source-compact-function-compact-source-src-minidoc-modern-source-ml-279752906"></a>
### _compact

```ml
function _compact(source)
```

Collapses header whitespace and comments while preserving literal spelling.

| Parameter | Type | Default | Description |
| --- | --- | --- | --- |
| `source` | `dynamic` | — |  |


[View source](https://github.com/MiniLangProject/MiniDoc/blob/main/src/minidoc/modern_source.ml#L60)

<a id="function-function-minidoc-modern-source-firsttoken-function-firsttoken-tokens-start-pos-src-minidoc-modern-source-ml-1376920386"></a>
### _firstToken

```ml
function _firstToken(tokens, start_pos)
```

Finds a positioned declaration token without rescanning preceding declarations.

| Parameter | Type | Default | Description |
| --- | --- | --- | --- |
| `tokens` | `dynamic` | — |  |
| `start_pos` | `dynamic` | — |  |


[View source](https://github.com/MiniLangProject/MiniDoc/blob/main/src/minidoc/modern_source.ml#L30)

<a id="function-function-minidoc-modern-source-value-function-value-tokens-index-src-minidoc-modern-source-ml-654939871"></a>
### _value

```ml
function _value(tokens, index)
```

Reads one value from a caller-owned token arena without changing parser state.

| Parameter | Type | Default | Description |
| --- | --- | --- | --- |
| `tokens` | `dynamic` | — |  |
| `index` | `dynamic` | — |  |


[View source](https://github.com/MiniLangProject/MiniDoc/blob/main/src/minidoc/modern_source.ml#L22)

<a id="function-function-minidoc-modern-source-enumvariantheader-function-enumvariantheader-file-start-pos-src-minidoc-modern-source-ml-1756703844"></a>
### enumVariantHeader

```ml
function enumVariantHeader(file, start_pos)
```

Preserves a Modern enum variant without evaluating or inventing its value.

| Parameter | Type | Default | Description |
| --- | --- | --- | --- |
| `file` | `dynamic` | — | Parsed Modern file with positioned compiler tokens. |
| `start_pos` | `dynamic` | — | Positioned enum variant name. |


[View source](https://github.com/MiniLangProject/MiniDoc/blob/main/src/minidoc/modern_source.ml#L114)

<a id="function-function-minidoc-modern-source-hasprefix-function-hasprefix-file-start-pos-words-src-minidoc-modern-source-ml-87667059"></a>
### hasPrefix

```ml
function hasPrefix(file, start_pos, words)
```

Checks declaration keywords without depending on optional source whitespace.

| Parameter | Type | Default | Description |
| --- | --- | --- | --- |
| `file` | `dynamic` | — | Parsed Modern file with positioned compiler tokens. |
| `start_pos` | `dynamic` | — | Start of a declaration. |
| `words` | `dynamic` | — | Expected leading token values. |


[View source](https://github.com/MiniLangProject/MiniDoc/blob/main/src/minidoc/modern_source.ml#L47)

<a id="function-function-minidoc-modern-source-header-function-header-file-start-pos-binding-only-false-body-header-true-src-minidoc-modern-source-ml-1715992407"></a>
### header

```ml
function header(file, start_pos, binding_only = false, body_header = true)
```

Returns an original Modern header, excluding its body or statement delimiter.

| Parameter | Type | Default | Description |
| --- | --- | --- | --- |
| `file` | `dynamic` | — | Parsed file with its original positioned Modern tokens. |
| `start_pos` | `dynamic` | — | Start of the declaration in the original source. |
| `binding_only` | `dynamic` | <code>false</code> | Stop before a binding's initializer when true. |
| `body_header` | `dynamic` | <code>true</code> | Stop at a declaration body when true. |


[View source](https://github.com/MiniLangProject/MiniDoc/blob/main/src/minidoc/modern_source.ml#L145)

<a id="function-function-minidoc-modern-source-memberposition-function-memberposition-positions-name-fallback-src-minidoc-modern-source-ml-2025697512"></a>
### memberPosition

```ml
function memberPosition(positions, name, fallback)
```

Selects a source member position from the owning type's lexical index.

| Parameter | Type | Default | Description |
| --- | --- | --- | --- |
| `positions` | `dynamic` | — | Name/position pairs returned by memberPositions. |
| `name` | `dynamic` | — | Semantic field or variant name, without identifier escaping. |
| `fallback` | `dynamic` | — | Position to retain if an incomplete source has no match. |


[View source](https://github.com/MiniLangProject/MiniDoc/blob/main/src/minidoc/modern_source.ml#L283)

<a id="function-function-minidoc-modern-source-memberpositions-function-memberpositions-file-start-pos-enum-mode-false-src-minidoc-modern-source-ml-1351433747"></a>
### memberPositions

```ml
function memberPositions(file, start_pos, enum_mode = false)
```

Locates field or enum declarations without matching names inside literals.

| Parameter | Type | Default | Description |
| --- | --- | --- | --- |
| `file` | `dynamic` | — | Parsed Modern source file. |
| `start_pos` | `dynamic` | — | Start of the owning type declaration. |
| `enum_mode` | `dynamic` | <code>false</code> | Locate comma-separated enum variants instead of typed fields. |


[View source](https://github.com/MiniLangProject/MiniDoc/blob/main/src/minidoc/modern_source.ml#L225)

<a id="function-function-minidoc-modern-source-parameterdefaults-function-parameterdefaults-file-start-pos-src-minidoc-modern-source-ml-1984210404"></a>
### parameterDefaults

```ml
function parameterDefaults(file, start_pos)
```

Reads parameter defaults in their original Modern spelling, before lowering.

| Parameter | Type | Default | Description |
| --- | --- | --- | --- |
| `file` | `dynamic` | — | Parsed Modern file with positioned compiler tokens. |
| `start_pos` | `dynamic` | — | Start of a callable declaration. |


[View source](https://github.com/MiniLangProject/MiniDoc/blob/main/src/minidoc/modern_source.ml#L178)
