// SPDX-License-Identifier: Apache-2.0
//! Integration checks for mixed Classic and Modern documentation.

import std.fs as fs
import std.string as strings
import minidoc.app as app
import minidoc.config as configuration
import minidoc.doc_comments as comments
import minidoc.loader as loader
import minidoc.util as util

failures = 0
checks = 0

function expect(condition, name)
  global failures, checks
  checks += 1
  if condition then print "[PASS] " + name
  else failures += 1 print "[FAIL] " + name
  end if
end function

function findSymbol(project, name)
  for each entry_symbol in project.symbols
    if entry_symbol.qualified_name == name then return entry_symbol end if
  end for
  return void
end function

function findFile(project, name)
  for each file in project.files
    if file.relative_path == name then return file end if
  end for
  return void
end function

function hasDiagnostic(project, code)
  for each issue in project.diagnostics
    if issue.code == code then return true end if
  end for
  return false
end function

function hasRelation(project, kind, from_name, to_name)
  source = findSymbol(project, from_name)
  target = findSymbol(project, to_name)
  if typeof(source) != "struct" or typeof(target) != "struct" then return false end if
  for each relation in project.relations
    if relation.kind == kind and relation.from_id == source.id and relation.to_id == target.id then return true end if
  end for
  return false
end function

function signature(project, name)
  entry_symbol = findSymbol(project, name)
  if typeof(entry_symbol) != "struct" then return "" end if
  return entry_symbol.signature
end function

function generateFile(path, extra = [])
  cfg = configuration.load([path, "--no-timestamp", "--no-graphs", "--reachable-only", "--contract-warnings", "off", "--summary-quality", "off"] + extra)
  if typeof(cfg) == "error" then return cfg end if
  return app.generate(cfg)
end function

function main(args)
  root = "."
  if len(args) > 0 then root = util.normalizePath(args[0]) end if
  output = util.joinPath(root, "build/modern-syntax-output")
  cfg = configuration.load(["--config", util.joinPath(root, "tests/fixtures/modern/minidoc.toml"), "--no-timestamp", "--html-out", util.joinPath(output, "html"), "--md-out", util.joinPath(output, "markdown")])
  project = app.generate(cfg)
  expect(typeof(project) == "struct" and project.complete, "mixed Classic and Modern fixture parses")
  if typeof(project) != "struct" then return 1 end if
  if project.complete == false then
    for each issue in project.diagnostics
      print issue.message
    end for
    return 1
  end if
  expect(len(project.diagnostics) == 0, "mixed fixture has no documentation warnings")
  expect(len(project.files) == 4 and len(project.symbols) == 32, "both extensions are discovered")
  orphan = findFile(project, "orphan.ML2")
  expect(typeof(orphan) == "struct" and orphan.reachable == false, "uppercase Modern extension retains orphan status")
  main_file = findFile(project, "main.ml2")
  legacy = findFile(project, "legacy.ml")
  helper = findFile(project, "modern_helper.ml2")
  expect(typeof(main_file.modern_tokens) == "struct" and typeof(legacy.modern_tokens) == "void", "token cache follows each file's dialect")
  expect(len(main_file.imports) == 2 and helper.reachable and legacy.reachable, "Modern dotted import and explicit Classic import resolve")
  expect(len(legacy.imports) == 1 and legacy.imports[0].resolved_path == helper.path, "Classic explicitly imports Modern")
  expect(signature(project, "sample.legacy.identity") == "function identity(value as int) returns int", "Classic signatures remain unchanged")
  expect(signature(project, "sample.modern.Helpers.counted") == "int counted(int limit = 4)", "Modern typed callable keeps its source signature")
  expect(signature(project, "sample.modern.new") == "int @new", "escaped Modern binding keeps its marker")
  expect(signature(project, "sample.modern.checkedValue") == "checked<int> checkedValue", "one-write contract keeps checked syntax")
  expect(signature(project, "sample.modern.Helpers") == "namespace Helpers", "namespace brace scopes produce source headers")
  expect(signature(project, "sample.modern.Base") == "abstract class Base implements Readable", "abstract type and interface signatures")
  expect(signature(project, "sample.modern.Item") == "final class Item extends Base", "final type and inheritance signatures")
  expect(signature(project, "sample.modern.Record") == "binary struct Record", "binary layout modifier is documented")
  expect(signature(project, "sample.modern.Record.identifier") == "i32 identifier", "binary field uses type-first spelling")
  later = findSymbol(project, "sample.modern.Base.later")
  expect(later.signature == "int later = 7" and later.summary == "Counts the stored items.", "inline block docs bind to the typed field, not a string occurrence")
  expect(signature(project, "sample.modern.Item.read") == "public override int read()", "method visibility and override appear exactly once")
  expect(signature(project, "sample.modern.Item.init") == "dynamic init(string value)", "constructor declaration retains dynamic contract")
  reader = findSymbol(project, "sample.modern.Readable.read")
  expect(reader.signature == "int read()" and reader.summary == "Returns the current integer.", "interface semicolon declaration uses original location")
  expect(signature(project, "sample.modern.Counter.operator !(Counter)") == "bool operator !(Counter value)", "logical operator spelling is Modern")
  expect(signature(project, "sample.modern.Counter.operator +(Counter,Counter)") == "inline Counter operator +(Counter left, Counter right)", "operator lowering does not leak static or generated names")
  default_counter = findSymbol(project, "sample.modern.Helpers.defaultCounter")
  expect(default_counter.signature == "int defaultCounter(Counter item = new Counter(value: 2))" and default_counter.parameters[0].default_value == "new Counter(value: 2)", "constructor and named argument defaults preserve source spelling")
  escaped = findSymbol(project, "sample.modern.Helpers.escaped")
  expect(escaped.signature == "string? escaped(string? @new = null)" and escaped.parameters[0].default_value == "null", "nullable and escaped parameter defaults")
  expect(signature(project, "sample.modern.values") == "lazy iterator int values()", "lazy iterator signature")
  expect(signature(project, "sample.modern.nativeAdd") == "extern i64 nativeAdd(i64 left, i64 right) from \"example.dll\"", "external callable source signature")
  done = findSymbol(project, "sample.modern.State.Done")
  expect(done.signature == "Done" and done.summary == "The next state.", "inline enum documentation retains implicit source values")
  expect(hasRelation(project, "calls", "sample.modern.Helpers.counted", "sample.legacy.identity") and hasRelation(project, "calls", "sample.modern.Helpers.counted", "sample.helper.twice"), "Cfor bodies preserve cross-dialect call graph edges")
  expect(hasRelation(project, "extends", "sample.modern.Item", "sample.modern.Base") and hasRelation(project, "implements", "sample.modern.Base", "sample.modern.Readable"), "Modern type relations resolve")
  phantom = false
  for each doc in main_file.docs
    if strings.contains(doc.summary, "this is not documentation") then phantom = true end if
  end for
  expect(phantom == false and strings.contains(signature(project, "sample.modern.BANNER"), "\\n/// this is not documentation"), "multiline literal cannot inject documentation blocks")

  rendered = app.render(project)
  expect(rendered == true, "mixed project renders both formats")
  html = util.readText(util.joinPath(output, "html/symbols.html"))
  markdown = util.readText(util.joinPath(output, "markdown/Symbols.md"))
  search = util.readText(util.joinPath(output, "html/search-index.json"))
  tests = util.readText(util.joinPath(output, "markdown/Tests.md"))
  modern_md = util.readText(util.joinPath(output, "markdown/File-" + util.stableSlug("main.ml2") + ".md"))
  classic_md = util.readText(util.joinPath(output, "markdown/File-" + util.stableSlug("legacy.ml") + ".md"))
  modern_html = util.readText(util.joinPath(output, "html/file-" + util.stableSlug("main.ml2") + ".html"))
  item_md = util.readText(util.joinPath(output, "markdown/Type-" + util.stableSlug("sample.modern.Item") + ".md"))
  expect(strings.contains(modern_md, "```ml2\nint counted(int limit = 4)") and strings.contains(classic_md, "```ml\nfunction identity(value as int) returns int"), "Markdown labels each source dialect")
  expect(strings.contains(modern_html, "class=\"language-ml2\">checked&lt;int&gt; checkedValue") and strings.contains(modern_html, "Counter(value: 2)"), "HTML safely renders original Modern signatures")
  expect(strings.contains(search, "sample.modern.Helpers.counted") and strings.contains(search, "sample.legacy.identity"), "search index contains both dialects")
  expect(strings.contains(item_md, "Modern callback") and strings.contains(tests, "modern") and strings.contains(tests, "Item.smoke"), "Modern test metadata is inventoried")
  expect(strings.contains(modern_md, "main.ml2#L") and strings.contains(classic_md, "legacy.ml#L"), "source URLs retain both extensions")
  app.render(project)
  expect(html == util.readText(util.joinPath(output, "html/symbols.html")) and markdown == util.readText(util.joinPath(output, "markdown/Symbols.md")) and search == util.readText(util.joinPath(output, "html/search-index.json")), "mixed documentation regenerates byte-identically")

  extra = generateFile(util.joinPath(root, "tests/fixtures/modern_signatures/main.ml2"))
  expect(typeof(extra) == "struct" and extra.complete, "extended Modern declarations and directives parse")
  if typeof(extra) == "struct" and extra.complete then
    native = findSymbol(extra, "signatures.Empty")
    expect(native.kind == "extern_struct" and native.signature == "extern struct Empty", "empty extern struct retains its kind")
    compact_native = findSymbol(extra, "signatures.dynamic")
    compact_empty = findSymbol(extra, "signatures.checked")
    expect(compact_native.kind == "extern_struct" and compact_empty.kind == "extern_struct", "extern kind is independent of whitespace before an escaped identifier")
    expect(signature(extra, "signatures.getPoint") == "extern bool getPoint(out Point point) from \"example.dll\" symbol \"get_point\"", "extern output parameters and symbol alias")
    expect(signature(extra, "signatures.new.null") == "int @null" and signature(extra, "signatures.new.afterAssembly") == "int afterAssembly = 2", "escaped fields and ASM initializer scopes")
    expect(signature(extra, "signatures.null") == "enum @null" and signature(extra, "signatures.null.new") == "@new = 2" and signature(extra, "signatures.null.do") == "@do", "escaped enum names and variants")
    expect(signature(extra, "signatures.ErrorCode.Missing") == "Missing = -1" and signature(extra, "signatures.ErrorCode.Found") == "Found", "negative enum values and implicit successors remain source expressions")
    expect(signature(extra, "signatures.Calculated.First") == "First = 2 * (3 + 4)" and signature(extra, "signatures.Calculated.Second") == "Second" and signature(extra, "signatures.Reference.Item") == "Item = @null.@new", "enum expressions retain parentheses and escaped member references")
    expect(signature(extra, "signatures.foreach") == "namespace @foreach" and signature(extra, "signatures.foreach.do") == "int @do(int value = 2)", "escaped namespace and function names")
    typed = findSymbol(extra, "signatures.typed")
    expect(typed.parameters[1].variadic and typed.parameters[0].default_value == "new @new(@null: 2)", "variadic and escaped constructor defaults")
    arrays = findSymbol(extra, "signatures.arrays")
    expect(arrays.parameters[0].default_value == "array<int>([1, 2])", "nested commas are part of a single default")
    callback = findSymbol(extra, "signatures.callback")
    expect(callback.parameters[0].default_value == "int (int n) => n + 1", "typed lambda default is preserved")
    assembly = findSymbol(extra, "signatures.assembly")
    expect(assembly.parameters[0].default_value == "asm x64<int>() { mov result, 1; }" and strings.endsWith(assembly.signature, "})"), "ASM default braces do not end a callable header")
    expect(signature(extra, "signatures.decorated") == "inline synchronized int decorated(int n = 1)" and signature(extra, "signatures.concurrent") == "async int concurrent(int value)", "combined and async modifiers")
    expect(signature(extra, "signatures.counter") == "synchronized counter" and signature(extra, "signatures.text") == "dynamic text", "synchronized and dynamic bindings")
    located = findSymbol(extra, "signatures.located")
    expect(located.column == 17 and located.summary == "Grüße 🙂.", "UTF-8 columns count code points before inline declarations")
    expect(signature(extra, "signatures.active") == "int active()" and hasDiagnostic(extra, "MD1002") == false, "Modern logical compile-time directives blank inactive syntax")
  else if typeof(extra) == "struct" then
    for each issue in extra.diagnostics
      print issue.message
    end for
  end if

  utf = util.lineAndColumn("ä🙂x\r\ny", len("ä🙂"))
  next_line = util.lineAndColumn("ä🙂x\r\ny", len("ä🙂x\r\n"))
  expect(utf[0] == 1 and utf[1] == 3 and next_line[0] == 2 and next_line[1] == 1, "UTF-8 and CRLF source coordinates")
  inline_source = "/**/ /** Inline summary. */ int value = 1;"
  inline_docs = comments.scan(inline_source, true)
  inline_doc = comments.documentationBefore(inline_docs, inline_source, strings.indexOf(inline_source, "int value", 0))
  expect(len(inline_docs) == 2 and inline_doc.summary == "Inline summary.", "empty block followed by inline documentation")
  string_source = "dynamic text = \"line\\\"\r\n/// fake\r\n/* still a string */\";\r\n/// Real.\r\nint actual = 1;"
  string_docs = comments.scan(string_source, true)
  expect(len(string_docs) == 1 and string_docs[0].summary == "Real." and string_docs[0].start_line == 4, "comment scanning handles multiline strings, escaped quotes and CRLF")

  import_root = util.joinPath(output, "imports")
  license = "// SPDX-License-Identifier: Apache-2.0\n"
  util.writeText(util.joinPath(import_root, "choice.ml"), license + "package classic\nfunction value()\n return 1\nend function\n")
  util.writeText(util.joinPath(import_root, "choice.ml2"), license + "package modern; int value() { return 2; }\n")
  import_entry = util.joinPath(import_root, "entry.ml2")
  util.writeText(import_entry, license + "import choice as selected;\n")
  ambiguous = generateFile(import_entry)
  expect(ambiguous.complete == false and hasDiagnostic(ambiguous, "MD1102"), "dotted import reports .ml/.ml2 ambiguity")
  util.writeText(import_entry, license + "import \"choice.ml2\" as selected;\n")
  exact = generateFile(import_entry)
  expect(exact.complete and len(exact.files) == 2 and typeof(findSymbol(exact, "modern.value")) == "struct", "quoted import disambiguates by exact extension")
  util.writeText(util.joinPath(import_root, "only_modern.ml2"), license + "package modernonly; int value() { return 3; }\n")
  classic_entry = util.joinPath(import_root, "entry.ml")
  util.writeText(classic_entry, license + "import only_modern as selected\n")
  dotted_classic = generateFile(classic_entry)
  expect(dotted_classic.complete and len(dotted_classic.files) == 2 and typeof(findSymbol(dotted_classic, "modernonly.value")) == "struct", "Classic dotted import resolves Modern module")
  second_root = util.joinPath(output, "second-import-root")
  util.writeText(util.joinPath(second_root, "only_modern.ml"), license + "package shadow\n")
  root_ambiguity = generateFile(classic_entry, ["-I", second_root])
  expect(root_ambiguity.complete == false and hasDiagnostic(root_ambiguity, "MD1102"), "dotted ambiguity is checked across import roots")
  duplicate_root = generateFile(classic_entry, ["-I", import_root, "-I", import_root])
  expect(duplicate_root.complete and len(duplicate_root.files) == 2, "repeated roots do not create false ambiguity")
  broken_entry = util.joinPath(output, "broken.ml2")
  util.writeText(broken_entry, license + "int before() { return 1; }\nint broken = ;\nint after() { return 2; }\n")
  recovered = generateFile(broken_entry, ["--keep-going"])
  expect(recovered.complete == false and hasDiagnostic(recovered, "MD1003") and typeof(findSymbol(recovered, "before")) == "struct" and typeof(findSymbol(recovered, "after")) == "struct", "Modern keep-going preserves declarations around a syntax error")
  crlf_entry = util.joinPath(output, "crlf.ml2")
  util.writeText(crlf_entry, "// SPDX-License-Identifier: Apache-2.0\r\n#option bool ENABLED = true\r\n#if ENABLED\r\n/** Grüße 🙂. */ int positioned() { return 1; }\r\n#endif\r\n")
  positioned = generateFile(crlf_entry)
  position_symbol = findSymbol(positioned, "positioned")
  expect(positioned.complete and position_symbol.line == 4 and position_symbol.column == 17 and position_symbol.summary == "Grüße 🙂.", "preprocessing retains original CRLF and Unicode declaration positions")

  print "Modern syntax checks=" + checks + ", failures=" + failures
  return failures
end function
