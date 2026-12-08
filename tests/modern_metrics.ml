// SPDX-License-Identifier: Apache-2.0
//! Focused Modern metrics checks independent of the Classic fixture goldens.

import std.string as strings
import minidoc.app as app
import minidoc.config as config
import minidoc.metrics as metrics
import minidoc.util as util
import mlc.modern_parser as modern_parser
import mlc.minilang_parser as parser

failures = 0

function expect(condition, name)
  global failures
  if condition then print "[PASS] " + name
  else failures += 1 print "[FAIL] " + name
  end if
end function

function findMetric(project, name)
  for each metric in project.metrics.function_metrics
    if metric.qualified_name == name then return metric end if
  end for
  return void
end function

function main(args)
  global failures
  root = "."
  if len(args) > 0 then root = args[0] end if

  physical = "// outside\r\ndynamic text = \"first {\r\n\r\nlast }\";\r\n/* } fake\r\n   { */\r\ntext++;"
  lines = metrics._normalizedLines(physical, true)
  expect(len(lines) == 7, "Modern physical lines without NL tokens")
  if len(lines) == 7 then
    expect(lines[0] == "" and lines[4] == "" and lines[5] == "", "Modern comment-only lines")
    expect(lines[1] != "" and lines[2] != "" and lines[3] != "" and lines[6] != "", "Modern multiline literal source lines")
  end if
  newline = metrics._normalizedLines("x++;\n", true)
  expect(len(newline) == 1, "Modern trailing newline adds no phantom line")
  halstead = metrics._halstead("i++;", true)
  expect(halstead.total_operators == 2 and halstead.total_operands == 1, "Modern increment is one lexical operator")

  same_line = "dynamic first() { return \"}\"; } dynamic second() { return 2; }"
  tokens = parser.tokenize_modern(same_line)
  expect(metrics._modernFunctionSlice(same_line, 0, tokens) == "dynamic first() { return \"}\"; }", "Modern same-line callable isolation")
  second_pos = strings.indexOf(same_line, "dynamic second", 0)
  expect(metrics._modernFunctionSlice(same_line, second_pos, tokens) == "dynamic second() { return 2; }", "Modern second same-line callable")
  default_asm = "dynamic f(dynamic value = asm x64<int>() { mov result, 1; }) { /* } */ return value; } dynamic g() { }"
  default_slice = metrics._modernFunctionSlice(default_asm, 0, parser.tokenize_modern(default_asm))
  expect(default_slice == "dynamic f(dynamic value = asm x64<int>() { mov result, 1; }) { /* } */ return value; }", "Modern default ASM and comment braces")
  declaration = "abstract int read(); int next() { return 1; }"
  expect(metrics._modernFunctionSlice(declaration, 0, parser.tokenize_modern(declaration)) == "abstract int read();", "Modern semicolon-only callable")

  empty = modern_parser.parse_program("for (;;) { break; }", "empty.ml2")
  empty_metrics = metrics._complexity(empty)
  expect(empty_metrics.cyclomatic_complexity == 2 and empty_metrics.cognitive_complexity == 1 and empty_metrics.maximum_nesting == 1, "Cfor generated branches are not source decisions")
  expect(empty_metrics.statement_count == 2, "Cfor hidden flag and generated break are not source statements")
  header = modern_parser.parse_program("for (i = 0, j = 9; i < j; i++, --j) { continue; }", "header.ml2")
  header_metrics = metrics._complexity(header)
  expect(header_metrics.statement_count == 6 and header_metrics.cyclomatic_complexity == 2, "Cfor counts written initializer and update statements")
  if header_metrics.statement_count != 6 or header_metrics.cyclomatic_complexity != 2 then print "header statements=" + header_metrics.statement_count + " cyclomatic=" + header_metrics.cyclomatic_complexity end if

  path = util.joinPath(root, "tests/fixtures/modern_metrics/main.ml2")
  cfg = config.load([path, "--check", "--no-graphs", "--reachable-only", "--contract-warnings", "off", "--summary-quality", "off"])
  project = app.generate(cfg)
  expect(typeof(project) != "error" and project.complete, "Modern metric fixture parses")
  if typeof(project) == "error" then print project.message return 1 end if
  if project.complete == false then
    for each issue in project.diagnostics
      if issue.severity == "error" then print issue.message end if
    end for
    return 1
  end if
  first = findMetric(project, "metrics.modern.one")
  second = findMetric(project, "metrics.modern.two")
  expect(typeof(first) == "struct" and typeof(second) == "struct" and first.lines_of_code == 1 and second.lines_of_code == 1, "Same-line functions retain separate spans")
  if typeof(first) == "struct" and typeof(second) == "struct" then
    expect(first.halstead.length == second.halstead.length, "Same-line functions exclude neighbor tokens")
  end if
  cfor = findMetric(project, "metrics.modern.cfor")
  expect(typeof(cfor) == "struct" and cfor.cyclomatic_complexity == 4 and cfor.cognitive_complexity == 4 and cfor.maximum_nesting == 2, "Cfor condition and body source complexity")
  expect(typeof(cfor) == "struct" and cfor.lines_of_code == 8, "Cfor function full brace span")
  nested = findMetric(project, "metrics.modern.nested")
  expect(typeof(nested) == "struct" and nested.cyclomatic_complexity == 4 and nested.cognitive_complexity == 6 and nested.maximum_nesting == 3, "Nested Cfor source depth")
  alternatives = findMetric(project, "metrics.modern.alternatives")
  expect(typeof(alternatives) == "struct" and alternatives.cyclomatic_complexity == 6 and alternatives.cognitive_complexity == 6 and alternatives.maximum_nesting == 2, "Range, foreach, while and do source complexity")
  outer = findMetric(project, "metrics.modern.outer")
  inner = findMetric(project, "metrics.modern.outer.local.inner")
  expect(typeof(outer) == "struct" and typeof(inner) == "struct" and outer.cyclomatic_complexity == 2 and inner.cyclomatic_complexity == 2, "Nested functions own their decisions")
  if typeof(outer) != "struct" or typeof(inner) != "struct" or outer.cyclomatic_complexity != 2 or inner.cyclomatic_complexity != 2 then
    for each metric in project.metrics.function_metrics
      if strings.contains(metric.qualified_name, "outer") then print metric.qualified_name + " cyclomatic=" + metric.cyclomatic_complexity end if
    end for
  end if
  assembly = findMetric(project, "metrics.modern.assembly")
  expect(typeof(assembly) == "struct" and assembly.cyclomatic_complexity == 2, "Modern ASM conditional jump complexity")
  defaults = findMetric(project, "metrics.modern.defaults")
  expect(typeof(defaults) == "struct" and defaults.lines_of_code == 7, "Default-expression ASM is not the callable body")
  literal = findMetric(project, "metrics.modern.literal")
  expect(typeof(literal) == "struct" and literal.lines_of_code == 6, "Multiline literal including empty line is source code")
  method_one = findMetric(project, "metrics.modern.Counter.first")
  method_two = findMetric(project, "metrics.modern.Counter.second")
  expect(typeof(method_one) == "struct" and typeof(method_two) == "struct" and method_one.lines_of_code == 1 and method_two.lines_of_code == 1 and method_two.cyclomatic_complexity == 2, "Class methods use exact Modern spans")
  expect(typeof(findMetric(project, "metrics.modern.Reader.read")) == "void", "Interface signatures are not executable metrics")
  expect(project.metrics.function_count == 13, "Modern functions, nested functions, methods and operators are all measured")
  expect(project.metrics.physical_lines == 95, "Modern file physical-line aggregate")
  print "Modern metrics failures=" + failures
  return failures
end function
