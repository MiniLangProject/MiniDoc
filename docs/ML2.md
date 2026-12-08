# MiniLang Modern support in MiniDoc

MiniDoc **0.5.0** documents MiniLang Classic (`.ml`) and MiniLang Modern
(`.ml2`) in the same project. Modern uses C-/Java-style braces, type-first
declarations, parentheses, and semicolons with the existing MiniLang semantics.
MiniDoc selects the matching compiler frontend for each file and analyzes the
shared AST.

Building MiniDoc requires the **MiniLang 1.3.21 compiler and compiler sources**,
including the Modern frontend and three-part `for` implementation. The default
build scripts expect a sibling `MiniLangCompilerML` checkout; see the
[build instructions](../README.md#prerequisites). A prebuilt MiniDoc executable
already contains the frontend needed to document either dialect.

## Select the dialect

| Source extension | Parser | Example |
| --- | --- | --- |
| `.ml` | Classic | `if ready then ... end if` |
| `.ml2` | Modern | `if (ready) { ... }` |

Extension matching is case-insensitive, including during source discovery.
Each imported file selects its own dialect. MiniDoc uses file extensions for
this selection; it does not expose the compiler's `--syntax` override.

```bash
./build/minidoc src/main.ml2
./build/minidoc --config minidoc.toml
./build/minidoc --project minilang.toml
```

On Windows, use `build/minidoc.exe`. The existing configuration, include paths,
dependency settings, and `--reachable-only` selection apply to both extensions.
Configured source roots discover both Classic and Modern orphan files.

## Document a mixed project

This example has a Modern entry point, a Classic helper, and a Modern module:

| File | Role |
| --- | --- |
| `src/main.ml2` | Modern entry point |
| `src/legacy.ml` | Classic module importing a Modern helper |
| `src/example/modern.ml2` | Modern helper resolved by a dotted import |
| `minidoc.toml` | Shared documentation configuration |

`src/main.ml2`:

```ml2
//! Demonstrates a mixed Classic and Modern application.
package example.app;
import "legacy.ml" as legacy;
import example.modern as modern;

/// Runs the mixed application.
/// @param args Command-line arguments.
/// @returns The process exit code.
int main(dynamic args)
{
    print(legacy.adjustedValue(3));
    print(modern.tripleValue(3));
    return 0;
}
```

`src/legacy.ml`:

```ml
//! Classic helpers that use a Modern module.
package example.legacy
import example.modern as modern

/// Triples a value and adds one.
/// @param value Input value.
/// @returns The adjusted value.
function adjustedValue(value as int) returns int
    return modern.tripleValue(value) + 1
end function
```

`src/example/modern.ml2`:

```ml2
//! Arithmetic helpers in Modern syntax.
package example.modern;

/// Multiplies a value by three.
/// @param value Input value.
/// @returns Three times the input.
int tripleValue(int value) { return value * 3; }
```

`minidoc.toml`:

```toml
[project]
name = "Mixed example"
entry = "src/main.ml2"
source_roots = ["src"]
include = ["src"]
target = "linux-x64"

[documentation]
reachable_only = false
dependencies = "summary"

[output]
formats = ["html", "markdown"]
html_dir = "build/docs/html"
markdown_dir = "build/docs/markdown"
include_timestamp = false
```

Configuration paths are relative to the configuration file. A MiniLang project
manifest may likewise select an `.ml2` entry file. Import resolution searches
the importing file's directory, the entry file's directory, and configured
include roots.

A dotted import such as `import example.modern as modern;` searches for both
`example/modern.ml` and `example/modern.ml2`. Multiple distinct matches produce
`MD1102` (ambiguous import), including matches in different roots. A quoted
import such as `import "example/modern.ml2" as modern;` selects that exact
filename spelling and follows the same root search. Missing imports produce
`MD1101`. Package and alias handling is shared across both dialects.

## Documentation comments

Use the same documentation tags in either dialect. `//!` and `/*! ... */`
describe a file; `///` and `/** ... */` describe the following declaration.
Ordinary leading `//` comments and a directly preceding `/* ... */` block are
also accepted. Only whitespace may separate a documentation block from its
declaration.

```ml2
//! Public counter types.
package example.counters;

/// Stores a counter value.
struct Counter
{
    /** Current value. */ int value = 0;

    /// Returns the current value plus an offset.
    /// @param offset Amount to add.
    /// @returns The adjusted value.
    int read(int offset = 0) { return this.value + offset; }
}
```

Modern block documentation may precede a declaration on the same line.
Comment markers and braces inside strings, including multiline literals,
do not create documentation blocks or change declaration boundaries.

Tags refer to semantic names without identifier escaping. For example,
`int accept(int @new)` uses `@param new ...`. Existing `@returns`, `@error`,
`@see`, `@internal`, and test-discovery tags work as before; the
[documentation-comment reference](../README.md#documentation-comments)
lists every supported tag and validation rule.

## Signatures and source locations

Modern signatures retain the original declaration spelling. This includes
type-first functions and fields, `dynamic`, `checked<T>`, optional and typed-array
contracts, escaped identifiers such as `@new`, constructors, named arguments,
modifiers, operators, and extern declarations. Parameter defaults preserve
their source expressions, including lambda and inline-assembly defaults.
Whitespace and comments are compacted for display; literal content remains
represented, with embedded line breaks escaped.

For example, the generated signature for this function keeps `new`, `@new`,
and the named argument instead of reconstructing an alternative spelling:

```ml2
struct Item { int @new; }
dynamic make(Item? value = new Item(@new: 2)) { return value; }
```

Modern enum signatures also retain their original declarations:

```ml2
enum Code { Missing = -2, Next, Mask = 2 * (3 + 4) }
```

The variants appear as `Missing = -2`, `Next`, and `Mask = 2 * (3 + 4)`.
Implicit values remain implicit instead of being guessed, and explicit
expressions keep their grouping and identifier escaping.

HTML signature blocks identify Modern source with `language-ml2`; Markdown
uses `ml2` fences. Classic signatures continue to use `ml`. Source links retain
the actual file extension and physical line numbers. Modern offsets preserve
CRLF input and Unicode character columns. Target selection and `-D` definitions
select conditional-compilation branches while keeping source positions stable.

## Loops and metrics

Modern offers an inclusive range loop, a collection loop, and a three-part loop.
The first two correspond directly to Classic's `for ... to` and `for each`:

```ml2
// Inclusive range: visits 1, 2, 3, 4, and 5.
for (i in 1..=5)
{
    print(i);
}

// Collection iteration.
foreach (item in [10, 20, 30])
{
    print(item);
}

// Initializer; condition; update.
for (int index = 0; index < 5; index++)
{
    if (index == 2) { continue; }
    print(index);
}
```

Range endpoints are evaluated once, both endpoints are included, and descending
ranges are automatic. A three-part loop runs its initializer once, tests its
condition before each iteration, and runs its update after the body or a
`continue`. `break`, `return`, and automatic error propagation leave the loop
without running its updates. Its header-created bindings follow MiniLang's
existing scope rules. Increment and decrement are statement forms.

MiniDoc counts the three-part loop as one source loop, including its written
initializers, condition, updates, and body. Compiler-generated flags and helper
branches do not inflate cyclomatic complexity, cognitive complexity, statement
counts, or maximum nesting. The other control-flow forms, including `while`
and `do { ... } while (...);`, use the same source-analysis pipeline.

Function and method metrics follow their actual brace-delimited spans, including
multiple callables on one line and nested functions. Strings, comments, and
inline-assembly parameter defaults cannot terminate a callable prematurely.
LOC and duplicate-code analysis use physical source lines even though the
Modern lexer treats newlines as whitespace. Empty lines within multiline string
literals count as source code. Halstead metrics use the selected dialect's
tokens, so different surface spellings can yield different lexical metrics.

## Language reference and examples

MiniDoc parses and documents the selected source. Compiler type checking and
runtime validation remain the compiler's responsibility; the existing
[MiniDoc limitations](../README.md#current-limitations) also apply to Modern.

For the complete language grammar and semantic rules, see the compiler's
[Modern specification](https://github.com/MiniLangProject/MiniLangCompilerML/blob/main/docs/ML2.md)
and [EBNF grammar](https://github.com/MiniLangProject/MiniLangCompilerML/blob/main/docs/ML2_GRAMMAR.ebnf).
The MiniDoc repository includes mixed-project examples in
[`tests/fixtures/modern`](../tests/fixtures/modern), declaration examples in
[`tests/fixtures/modern_signatures`](../tests/fixtures/modern_signatures), and
loop/body examples in
[`tests/fixtures/modern_metrics`](../tests/fixtures/modern_metrics).
