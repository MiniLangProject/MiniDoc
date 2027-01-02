/*
Copyright 2026 Nils Kopal

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

http://www.apache.org/licenses/LICENSE-2.0
*/

//! Builds symbols, signatures, documentation diagnostics, and static relations.

package minidoc.analyzer

import std.string as strings
import mlc.tools as tools
import minidoc.doc_comments as comments
import minidoc.model as model
import minidoc.modern_source as modern_text
import minidoc.util as util

/// Performs the '_qualified' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _qualified(prefix, name)
  if prefix == "" then return name end if
  if name == "" then return prefix end if
  return prefix + "." + name
end function

/// Performs the '_scope' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _scope(package_name, namespace_name)
  return _qualified(package_name, namespace_name)
end function

/// Performs the '_typeName' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _typeName(value, optional)
  result = ""
  if typeof(value) == "string" then result = value end if
  if result != "" and optional then result = result + "?" end if
  return result
end function

/// Escapes a Classic-compatible name reserved only by the Modern frontend.
/// @internal
function _modernIdentifier(name)
  if util.containsString(["do", "foreach", "dynamic", "checked", "null", "new"], name) then return "@" + name end if
  return name
end function

/// Converts a MiniLang expression node into a compact source-like representation.
/// @param expr Expression AST node to format.
/// @param modern_source Use Modern expression spelling when true.
/// @since 0.1.0
function expressionText(expr, modern_source = false)
  if typeof(expr) == "void" then return "" end if
  kind = tools.ast_kind(expr)
  if kind == "VoidLit" then
    if modern_source then return "null" end if
    return "void"
  end if
  if kind == "Num" or kind == "Bool" then
    scalar = tools.ast_value(expr)
    // Compact AST arenas can be reset while MiniDoc loads additional orphan
    // files. Never stringify a stale/void payload while formatting a default.
    if typeof(scalar) == "void" then return "..." end if
    return "" + scalar
  end if
  if kind == "Str" then
    scalar_text = tools.ast_value(expr)
    if typeof(scalar_text) == "void" then return "\"...\"" end if
    value = "" + scalar_text
    value = strings.replaceAll(value, "\\", "\\\\")
    value = strings.replaceAll(value, "\"", "\\\"")
    value = strings.replaceAll(value, "\n", "\\n")
    value = strings.replaceAll(value, "\r", "\\r")
    value = strings.replaceAll(value, "\t", "\\t")
    value = strings.replaceAll(value, "\0", "\\0")
    return "\"" + value + "\""
  end if
  if kind == "Var" then
    if modern_source then return _modernIdentifier(tools.ast_name(expr)) end if
    return tools.ast_name(expr)
  end if
  if kind == "Unary" then
    op = tools.ast_op(expr)
    if modern_source and op == "not" then op = "!" end if
    return op + expressionText(tools.ast_right(expr), modern_source)
  end if
  if kind == "Bin" then
    op = tools.ast_op(expr)
    if modern_source and op == "and" then op = "&&" end if
    if modern_source and op == "or" then op = "||" end if
    return expressionText(tools.ast_left(expr), modern_source) + " " + op + " " + expressionText(tools.ast_right(expr), modern_source)
  end if
  if kind == "Coalesce" then return expressionText(expr.left, modern_source) + " ?? " + expressionText(expr.right, modern_source) end if
  if kind == "IsType" then
    suffix = " is "
    if expr.negated then suffix = " is not " end if
    return expressionText(expr.expr, modern_source) + suffix + expr.type_name
  end if
  if kind == "TypeGuard" then return expressionText(expr.expr, modern_source) end if
  if kind == "Member" then return expressionText(expr.target, modern_source) + "." + expr.name end if
  if kind == "SafeMember" then return expressionText(expr.target, modern_source) + "?." + expr.name end if
  if kind == "Index" then return expressionText(expr.target, modern_source) + "[" + expressionText(expr.index, modern_source) + "]" end if
  if kind == "ArrayLit" then
    values = []
    if len(expr.items) > 0 then
      for i = 0 to len(expr.items) - 1
        values = values + [expressionText(expr.items[i], modern_source)]
      end for
    end if
    return "[" + strings.join(values, ", ") + "]"
  end if
  if kind == "Call" then
    args = []
    if len(expr.args) > 0 then
      for i = 0 to len(expr.args) - 1
        prefix = ""
        if typeof(expr.arg_names) == "array" and i < len(expr.arg_names) and typeof(expr.arg_names[i]) == "string" and expr.arg_names[i] != "" then
          if modern_source then prefix = _modernIdentifier(expr.arg_names[i]) + ": "
          else prefix = expr.arg_names[i] + " = "
          end if
        end if
        args = args + [prefix + expressionText(expr.args[i], modern_source)]
      end for
    end if
    return expressionText(expr.callee, modern_source) + "(" + strings.join(args, ", ") + ")"
  end if
  if kind == "Lambda" then
    if modern_source then return "dynamic (...) => ..." end if
    return "function(...) => ..."
  end if
  return "..."
end function

/// Reports whether a source position belongs to a scanned documentation block.
/// @internal
function _insideDocumentation(docs, position)
  if typeof(docs) != "array" or len(docs) == 0 then return false end if
  for i = 0 to len(docs) - 1
    if position >= docs[i].start_pos and position < docs[i].end_pos then return true end if
  end for
  return false
end function

/// Finds a declaration word while ignoring identical words inside its comments.
/// @internal
function _findWord(source, name, start_pos, docs)
  if name == "" then return start_pos end if
  cursor = start_pos
  while cursor < len(source)
    found = strings.indexOf(source, name, cursor)
    if typeof(found) != "int" or found < 0 then return start_pos end if
    before_ok = found == 0
    after_pos = found + len(name)
    after_ok = after_pos >= len(source)
    if before_ok == false then
      b = bytes(source[found - 1])[0]
      before_ok = not ((b >= 48 and b <= 57) or (b >= 65 and b <= 90) or (b >= 97 and b <= 122) or b == 95)
    end if
    if after_ok == false then
      a = bytes(source[after_pos])[0]
      after_ok = not ((a >= 48 and a <= 57) or (a >= 65 and a <= 90) or (a >= 97 and a <= 122) or a == 95)
    end if
    if before_ok and after_ok and not _insideDocumentation(docs, found) then return found end if
    cursor = found + len(name)
  end while
  return start_pos
end function

/// Performs the '_diagnostic' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _diagnostic(project, severity, code, file, position, message)
  location = util.lineAndColumn(file.processed_source, position)
  project.diagnostics = tools.arr_vec_push(project.diagnostics, model.newDiagnostic(severity, code, file.relative_path, location[0], location[1], message))
end function

/// Performs the '_fileById' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _fileById(project, id)
  if len(project.files) == 0 then return 0 end if
  for i = 0 to len(project.files) - 1
    if project.files[i].id == id then return project.files[i] end if
  end for
  return 0
end function

/// Performs the '_symbolById' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _symbolById(project, id)
  if typeof(project.symbol_index) == "struct" then
    return tools.fastmap_get(project.symbol_index, id, 0)
  end if
  if len(project.symbols) == 0 then return 0 end if
  for i = 0 to len(project.symbols) - 1
    if project.symbols[i].id == id then return project.symbols[i] end if
  end for
  return 0
end function

/// Performs the '_symbolId' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _symbolId(kind, qualified_name, signature, file_path)
  key = kind + ":" + qualified_name + ":" + signature + ":" + file_path
  return kind + "-" + util.stableSlug(key)
end function

/// Performs the '_addSymbol' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _addSymbol(project, file, kind, name, qualified_name, container_id, namespace_name, position, signature, type_name, modifiers, parameters, return_type, doc)
  location = util.lineAndColumn(file.processed_source, position)
  id = _symbolId(kind, qualified_name, signature, file.relative_path)
  existing = tools.fastmap_get(project.symbol_index, id, 0)
  if typeof(existing) == "struct" then
    _diagnostic(project, "error", "MD2001", file, position, "duplicate symbol identity: " + qualified_name)
    return existing
  end if
  deprecated = comments.hasTag(doc, "deprecated")
  internal = doc.internal
  if container_id != "" then
    parent = _symbolById(project, container_id)
    if typeof(parent) == "struct" and parent.internal then internal = true end if
  end if
  source_url = util.sourceUrl(project.config.repository, project.config.repository_ref, file.relative_path, location[0])
  sym = model.SymbolDoc(
    id,
    kind,
    name,
    qualified_name,
    container_id,
    file.package_name,
    namespace_name,
    file.id,
    file.relative_path,
    position,
    location[0],
    location[1],
    signature,
    type_name,
    modifiers,
    parameters,
    return_type,
    doc.summary,
    doc.details,
    doc.tags,
    internal,
    deprecated,
    source_url
  )
  project.symbols = tools.arr_vec_push(project.symbols, sym)
  project.symbol_index = tools.fastmap_set(project.symbol_index, id, sym)
  file.symbol_ids = file.symbol_ids + [id]
  return sym
end function

/// Returns whether a configured validation scope includes a declaration.
/// @internal
function _warningScopeIncludes(scope, internal)
  if scope == "off" then return false end if
  if scope == "all" then return true end if
  return internal == false
end function

/// Return whether a tag participates in std.test discovery.
/// @internal
function _isTestRoleTag(name)
  return name == "testmethod" or name == "beforeall" or name == "afterall" or name == "beforeeach" or name == "aftereach"
end function

/// Return whether a string contains a positive decimal integer.
/// @internal
function _isPositiveDecimal(value)
  if typeof(value) != "string" or value == "" then return false end if
  raw = bytes(value)
  number = 0
  for i = 0 to len(raw) - 1
    if raw[i] < 48 or raw[i] > 57 then return false end if
    number = number * 10 + raw[i] - 48
  end for
  return number > 0
end function

/// Validate std.test discovery tags attached to one callable declaration.
/// @internal
function _validateTestTags(project, file, node, doc, parameters, return_type, kind)
  if util.isProjectSource(file.path, project.config.entry, project.config.source_roots) == false or len(doc.tags) == 0 then return end if
  role_count = 0
  testmethod_count = 0
  has_test_metadata = false
  for i = 0 to len(doc.tags) - 1
    tag = doc.tags[i]
    if _isTestRoleTag(tag.name) then
      role_count = role_count + 1
      if tag.name == "testmethod" then testmethod_count = testmethod_count + 1 end if
    else if tag.name == "skip" or tag.name == "timeout" or tag.name == "category" or tag.name == "covers" then
      has_test_metadata = true
    end if
    if tag.name == "timeout" and not _isPositiveDecimal(tag.key) then
      _diagnostic(project, "warning", "MD2304", file, node._pos, "@timeout expects a positive number of milliseconds")
    end if
    if (tag.name == "category" or tag.name == "covers") and tag.key == "" then
      _diagnostic(project, "warning", "MD2305", file, node._pos, "@" + tag.name + " requires a value")
    end if
  end for

  if role_count > 1 then _diagnostic(project, "warning", "MD2301", file, node._pos, "a declaration may have only one std.test role tag") end if
  if role_count > 0 then
    if kind != "function" and kind != "static_method" then
      _diagnostic(project, "warning", "MD2302", file, node._pos, "std.test roles require a top-level or static function")
    end if
    if len(parameters) != 0 then _diagnostic(project, "warning", "MD2303", file, node._pos, "std.test callbacks must have zero parameters") end if
    if return_type != "" and return_type != "void" then _diagnostic(project, "warning", "MD2306", file, node._pos, "std.test callbacks should not declare a non-void return contract") end if
    if (kind == "function" or kind == "static_method" or kind == "method") and (node.is_async or node.is_iterator) then _diagnostic(project, "warning", "MD2309", file, node._pos, "async and iterator functions cannot be std.test callbacks") end if
  end if
  if has_test_metadata and testmethod_count == 0 then
    _diagnostic(project, "warning", "MD2307", file, node._pos, "@skip, @timeout, @category, and @covers require @testmethod")
  end if
end function

/// Performs the '_validateFunctionDoc' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _validateFunctionDoc(project, file, node, doc, parameters, return_type, internal, kind)
  if util.isProjectSource(file.path, project.config.entry, project.config.source_roots) == false then return end if
  seen = []
  has_returns = false
  if len(doc.tags) > 0 then
    for i = 0 to len(doc.tags) - 1
      tag = doc.tags[i]
      if tag.name == "param" then
        exists = false
        if len(parameters) > 0 then
          for pi = 0 to len(parameters) - 1
            if parameters[pi].name == tag.key then exists = true break end if
          end for
        end if
        if exists == false then _diagnostic(project, "warning", "MD2101", file, node._pos, "@param names an unknown parameter: " + tag.key) end if
        if util.containsString(seen, tag.key) then _diagnostic(project, "warning", "MD2102", file, node._pos, "duplicate @param documentation: " + tag.key) end if
        seen = seen + [tag.key]
      else if tag.name == "returns" then
        has_returns = true
        if return_type == "" or return_type == "void" then
          _diagnostic(project, "warning", "MD2103", file, node._pos, "@returns is present on a function without a return contract")
        end if
      end if
    end for
  end if

  _validateTestTags(project, file, node, doc, parameters, return_type, kind)
  if _warningScopeIncludes(project.config.contract_warnings, internal) == false then return end if
  missing = []
  if len(parameters) > 0 then
    for pi2 = 0 to len(parameters) - 1
      if strings.trim(parameters[pi2].description) == "" then missing = missing + [parameters[pi2].name] end if
    end for
  end if
  if len(missing) > 0 then
    _diagnostic(project, "warning", "MD2104", file, node._pos, "missing @param documentation for: " + strings.join(missing, ", "))
  end if
  if return_type != "" and return_type != "void" and has_returns == false then
    _diagnostic(project, "warning", "MD2105", file, node._pos, "missing @returns documentation for return type: " + return_type)
  end if
end function

/// Performs the '_functionParameters' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _functionParameters(node, doc, modern_source = false)
  result = []
  count = len(node.params)
  if count == 0 then return result end if
  for i = 0 to count - 1
    type_name = ""
    optional = false
    default_value = ""
    if typeof(node.param_types) == "array" and i < len(node.param_types) then
      if typeof(node.param_types[i]) == "string" then type_name = node.param_types[i] end if
    end if
    if typeof(node.param_optional) == "array" and i < len(node.param_optional) then optional = node.param_optional[i] == true end if
    if optional and type_name != "" then type_name = type_name + "?" end if
    if typeof(node.param_defaults) == "array" and i < len(node.param_defaults) and typeof(node.param_defaults[i]) != "void" then default_value = expressionText(node.param_defaults[i], modern_source) end if
    variadic = typeof(node.variadic_index) == "int" and node.variadic_index == i
    description = comments.tagText(doc, "param", node.params[i])
    result = result + [model.ParameterDoc(node.params[i], type_name, optional, default_value, variadic, description)]
  end for
  return result
end function

/// Converts callable parameters into their source-level signature fragments.
/// @internal
function _parameterSignaturePieces(parameters)
  pieces = []
  if len(parameters) == 0 then return pieces end if
  for i = 0 to len(parameters) - 1
    parameter = parameters[i]
    part = parameter.name
    if parameter.type_name != "" then part = part + " as " + parameter.type_name end if
    if parameter.default_value != "" then part = part + " = " + parameter.default_value end if
    if parameter.variadic then part = part + "..." end if
    pieces = pieces + [part]
  end for
  return pieces
end function

/// Performs the '_functionSignature' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _functionSignature(node, parameters, name, kind)
  pieces = _parameterSignaturePieces(parameters)
  prefix = "function "
  if kind == "interface_method" then prefix = "function "
  else if node.is_async then prefix = "async function "
  else if node.is_iterator == 2 then prefix = "lazy iterator function "
  else if node.is_iterator then prefix = "iterator function "
  end if
  modifier = ""
  if node.is_static then modifier = modifier + "static " end if
  if node.is_inline then modifier = modifier + "inline " end if
  if node.is_synchronized then modifier = modifier + "synchronized " end if
  signature = modifier + prefix + name + "(" + strings.join(pieces, ", ") + ")"
  return_type = _typeName(node.return_type, node.return_optional)
  if return_type != "" then signature = signature + " returns " + return_type end if
  return signature
end function

/// Recovers the source operator from the compiler's reserved lowered method name.
/// @internal
function _operatorSourceSymbol(name)
  mappings = [
    ["__operator_pos__overload_", "+"],
    ["__operator_neg__overload_", "-"],
    ["__operator_not__overload_", "not"],
    ["__operator_bitnot__overload_", "~"],
    ["__operator_add__overload_", "+"],
    ["__operator_sub__overload_", "-"],
    ["__operator_mul__overload_", "*"],
    ["__operator_div__overload_", "/"],
    ["__operator_mod__overload_", "%"],
    ["__operator_eq__overload_", "=="],
    ["__operator_ne__overload_", "!="],
    ["__operator_lt__overload_", "<"],
    ["__operator_le__overload_", "<="],
    ["__operator_gt__overload_", ">"],
    ["__operator_ge__overload_", ">="],
    ["__operator_bitand__overload_", "&"],
    ["__operator_bitor__overload_", "|"],
    ["__operator_bitxor__overload_", "^"],
    ["__operator_shl__overload_", "<<"],
    ["__operator_shr__overload_", ">>"]
  ]
  for i = 0 to len(mappings) - 1
    if strings.startsWith(name, mappings[i][0]) then return mappings[i][1] end if
  end for
  return ""
end function

/// Builds a source-level signature for a user-defined operator declaration.
/// @internal
function _operatorSignature(node, parameters, operator_symbol)
  prefix = "operator "
  if node.is_inline then prefix = prefix + "inline " end if
  signature = prefix + operator_symbol + "(" + strings.join(_parameterSignaturePieces(parameters), ", ") + ")"
  return_type = _typeName(node.return_type, node.return_optional)
  if return_type != "" then signature = signature + " returns " + return_type end if
  return signature
end function

/// Builds an overload-safe qualified name without exposing compiler internals.
/// @internal
function _operatorQualifiedName(prefix, operator_symbol, parameters)
  operand_types = []
  if len(parameters) > 0 then
    for i = 0 to len(parameters) - 1
      type_name = parameters[i].type_name
      if type_name == "" then type_name = "dynamic" end if
      operand_types = operand_types + [type_name]
    end for
  end if
  return _qualified(prefix, "operator " + operator_symbol + "(" + strings.join(operand_types, ",") + ")")
end function

/// Performs the '_calleeName' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _calleeName(expr)
  kind = tools.ast_kind(expr)
  if kind == "Var" then return tools.ast_name(expr) end if
  if kind == "Member" or kind == "SafeMember" then
    left = _calleeName(expr.target)
    if left == "" then return expr.name end if
    return left + "." + expr.name
  end if
  return ""
end function

/// Performs the '_walkExpression' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _walkExpression(project, file, caller, expr, namespace_name)
  if typeof(expr) == "void" or tools.ast_is_node(expr) == false then return end if
  kind = tools.ast_kind(expr)
  if kind == "Call" then
    raw = _calleeName(expr.callee)
    dynamic = raw == "" or tools.ast_kind(expr.callee) == "SafeMember"
    if raw != "" then project.call_references = tools.arr_vec_push(project.call_references, model.CallReference(caller.id, raw, file.id, file.package_name, namespace_name, tools.ast_pos(expr), dynamic)) end if
    _walkExpression(project, file, caller, expr.callee, namespace_name)
    if len(expr.args) > 0 then
      for i = 0 to len(expr.args) - 1
        _walkExpression(project, file, caller, expr.args[i], namespace_name)
      end for
    end if
  else if kind == "Unary" then _walkExpression(project, file, caller, tools.ast_right(expr), namespace_name)
  else if kind == "Bin" then
    _walkExpression(project, file, caller, tools.ast_left(expr), namespace_name)
    _walkExpression(project, file, caller, tools.ast_right(expr), namespace_name)
  else if kind == "Coalesce" then
    _walkExpression(project, file, caller, expr.left, namespace_name)
    _walkExpression(project, file, caller, expr.right, namespace_name)
  else if kind == "IsType" or kind == "TypeGuard" then _walkExpression(project, file, caller, expr.expr, namespace_name)
  else if kind == "Member" or kind == "SafeMember" then _walkExpression(project, file, caller, expr.target, namespace_name)
  else if kind == "Index" then
    _walkExpression(project, file, caller, expr.target, namespace_name)
    _walkExpression(project, file, caller, expr.index, namespace_name)
  else if kind == "ArrayLit" then
    if len(expr.items) > 0 then
      for i = 0 to len(expr.items) - 1
        _walkExpression(project, file, caller, expr.items[i], namespace_name)
      end for
    end if
  else if kind == "Lambda" then
    _walkStatementsForCalls(project, file, caller, expr.body, namespace_name)
  end if
end function

/// Performs the '_walkStatementsForCalls' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _walkStatementsForCalls(project, file, caller, body, namespace_name)
  if typeof(body) != "array" or len(body) == 0 then return end if
  for i = 0 to len(body) - 1
    st = body[i]
    kind = tools.ast_kind(st)
    if kind == "FunctionDef" then continue end if
    if kind == "Print" or kind == "ExprStmt" or kind == "Return" or kind == "Yield" then _walkExpression(project, file, caller, st.expr, namespace_name)
    else if kind == "Assign" or kind == "ConstDecl" or kind == "SynchronizedDecl" then _walkExpression(project, file, caller, st.expr, namespace_name)
    else if kind == "SetMember" then
      _walkExpression(project, file, caller, st.obj, namespace_name)
      _walkExpression(project, file, caller, st.expr, namespace_name)
    else if kind == "SetIndex" then
      _walkExpression(project, file, caller, st.target, namespace_name)
      _walkExpression(project, file, caller, st.index, namespace_name)
      _walkExpression(project, file, caller, st.expr, namespace_name)
    else if kind == "Defer" then _walkExpression(project, file, caller, st.expr, namespace_name)
    else if kind == "If" then
      _walkExpression(project, file, caller, st.cond, namespace_name)
      _walkStatementsForCalls(project, file, caller, st.then_body, namespace_name)
      if len(st.elifs) > 0 then
        for ei = 0 to len(st.elifs) - 1
          pair = st.elifs[ei]
          _walkExpression(project, file, caller, pair[0], namespace_name)
          _walkStatementsForCalls(project, file, caller, pair[1], namespace_name)
        end for
      end if
      _walkStatementsForCalls(project, file, caller, st.else_body, namespace_name)
    else if kind == "While" then
      _walkExpression(project, file, caller, st.cond, namespace_name)
      _walkStatementsForCalls(project, file, caller, st.body, namespace_name)
    else if kind == "For" then
      _walkExpression(project, file, caller, st.start, namespace_name)
      _walkExpression(project, file, caller, st.end_expr, namespace_name)
      _walkStatementsForCalls(project, file, caller, st.body, namespace_name)
    else if kind == "ForEach" then
      _walkExpression(project, file, caller, st.iterable, namespace_name)
      _walkStatementsForCalls(project, file, caller, st.body, namespace_name)
    else if kind == "DoWhile" then
      _walkStatementsForCalls(project, file, caller, st.body, namespace_name)
      _walkExpression(project, file, caller, st.cond, namespace_name)
    else if kind == "SynchronizedBlock" then
      _walkExpression(project, file, caller, st.lock, namespace_name)
      _walkStatementsForCalls(project, file, caller, st.body, namespace_name)
    else if kind == "Switch" then
      _walkExpression(project, file, caller, st.expr, namespace_name)
      if len(st.cases) > 0 then
        for ci = 0 to len(st.cases) - 1
          case_item = st.cases[ci]
          if len(case_item.values) > 0 then
            for vi = 0 to len(case_item.values) - 1
              _walkExpression(project, file, caller, case_item.values[vi], namespace_name)
            end for
          end if
          _walkStatementsForCalls(project, file, caller, case_item.body, namespace_name)
        end for
      end if
      _walkStatementsForCalls(project, file, caller, st.default_body, namespace_name)
    end if
  end for
end function

/// Performs the '_addFunction' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _addFunction(project, file, node, kind, prefix, namespace_name, container_id)
  doc_position = node._pos
  modern_file = util.isModernSource(file.path)
  // Classic method offsets start after an explicit visibility modifier.
  if not modern_file and (kind == "method" or kind == "static_method") and doc_position > 0 then
    line_start = doc_position
    while line_start > 0 and file.processed_source[line_start - 1] != "\n"
      line_start = line_start - 1
    end while
    visibility = strings.trim(strings.substr(file.processed_source, line_start, doc_position - line_start))
    if visibility == "public" or visibility == "protected" or visibility == "private" then
      doc_position = line_start
    end if
  end if
  doc = comments.documentationBefore(file.docs, file.processed_source, doc_position)
  parameters = _functionParameters(node, doc, modern_file)
  if modern_file then
    for each default_item in modern_text.parameterDefaults(file, node._pos)
      for each parameter in parameters
        if parameter.name == default_item[0] then parameter.default_value = default_item[1] break end if
      end for
    end for
  end if
  symbol_kind = kind
  symbol_name = node.name
  operator_symbol = _operatorSourceSymbol(node.name)
  if util.isModernSource(file.path) and operator_symbol == "not" then operator_symbol = "!" end if
  signature = _functionSignature(node, parameters, symbol_name, symbol_kind)
  qualified_name = _qualified(prefix, symbol_name)
  if operator_symbol != "" then
    symbol_kind = "operator"
    symbol_name = "operator " + operator_symbol
    signature = _operatorSignature(node, parameters, operator_symbol)
    qualified_name = _operatorQualifiedName(prefix, operator_symbol, parameters)
  end if
  if modern_file then signature = modern_text.header(file, node._pos) end if
  modifiers = []
  // Operators are semantically static, but `static` is not part of their
  // source syntax and must not leak from the lowered FunctionDef node.
  if node.is_static and operator_symbol == "" then modifiers = modifiers + ["static"] end if
  if node.is_inline then modifiers = modifiers + ["inline"] end if
  if node.is_synchronized then modifiers = modifiers + ["synchronized"] end if
  if node.is_async then modifiers = modifiers + ["async"] end if
  if node.is_iterator == 2 then modifiers = modifiers + ["lazy", "iterator"]
  else if node.is_iterator then modifiers = modifiers + ["iterator"]
  end if
  return_type = _typeName(node.return_type, node.return_optional)
  fn_sym = _addSymbol(project, file, symbol_kind, symbol_name, qualified_name, container_id, namespace_name, node._pos, signature, "", modifiers, parameters, return_type, doc)
  _validateFunctionDoc(project, file, node, doc, parameters, return_type, fn_sym.internal, symbol_kind)
  _walkStatementsForCalls(project, file, fn_sym, node.body, namespace_name)
  _walkNested(project, file, node.body, fn_sym, namespace_name, [tools.fastmap_new(8)])
  return fn_sym
end function

/// Performs the '_walkNested' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _walkNested(project, file, body, parent, namespace_name, scopes)
  if typeof(body) != "array" or len(body) == 0 then return end if
  for i = 0 to len(body) - 1
    st = body[i]
    kind = tools.ast_kind(st)
    if kind == "FunctionDef" then
      // Sibling blocks can declare callbacks with the same name. Preserve
      // the original link for the first block and detect repeats within it.
      block_key = "" + body[0]._pos
      first_block = tools.fastmap_get(scopes[0], st.name, "")
      prefix = parent.qualified_name + ".local"
      if first_block == "" then
        scopes[0] = tools.fastmap_set(scopes[0], st.name, block_key)
      else if first_block != block_key then
        prefix = prefix + ".block" + block_key
      end if
      _addFunction(project, file, st, "nested_function", prefix, namespace_name, parent.id)
    else if kind == "If" then
      _walkNested(project, file, st.then_body, parent, namespace_name, scopes)
      if len(st.elifs) > 0 then
        for ei = 0 to len(st.elifs) - 1
          _walkNested(project, file, st.elifs[ei][1], parent, namespace_name, scopes)
        end for
      end if
      _walkNested(project, file, st.else_body, parent, namespace_name, scopes)
    else if kind == "While" or kind == "For" or kind == "ForEach" or kind == "DoWhile" or kind == "SynchronizedBlock" then
      _walkNested(project, file, st.body, parent, namespace_name, scopes)
    else if kind == "Switch" then
      if len(st.cases) > 0 then
        for ci = 0 to len(st.cases) - 1
          _walkNested(project, file, st.cases[ci].body, parent, namespace_name, scopes)
        end for
      end if
      _walkNested(project, file, st.default_body, parent, namespace_name, scopes)
    end if
  end for
end function

/// Performs the '_addExternFunction' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _addExternFunction(project, file, node, prefix, namespace_name)
  doc = comments.documentationBefore(file.docs, file.processed_source, node._pos)
  parameters = []
  pieces = []
  if len(node.params) > 0 then
    for i = 0 to len(node.params) - 1
      param = node.params[i]
      type_name = "" + param.ty
      // Classic accepts bare types in extern declarations. Keep the source
      // signature and give each positional parameter a stable documentation key.
      param_name = param.name
      part = type_name
      if typeof(param_name) != "string" or param_name == "" then
        param_name = "arg" + (i + 1)
      else
        part = param_name + " as " + type_name
      end if
      if param.is_out then part = "out " + part end if
      pieces = pieces + [part]
      parameters = parameters + [model.ParameterDoc(param_name, type_name, false, "", false, comments.tagText(doc, "param", param_name))]
    end for
  end if
  return_type = "" + node.ret_ty
  signature = "extern function " + node.name + "(" + strings.join(pieces, ", ") + ") from \"" + node.dll + "\""
  if typeof(node.symbol_name) == "string" and node.symbol_name != "" then signature = signature + " symbol \"" + node.symbol_name + "\"" end if
  if return_type != "" then signature = signature + " returns " + return_type end if
  if util.isModernSource(file.path) then signature = modern_text.header(file, node._pos) end if
  fn_sym = _addSymbol(project, file, "extern_function", node.name, _qualified(prefix, node.name), "", namespace_name, node._pos, signature, "", ["extern"], parameters, return_type, doc)
  _validateFunctionDoc(project, file, node, doc, parameters, return_type, fn_sym.internal, "extern_function")
  return fn_sym
end function

/// Performs the '_addStruct' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _addStruct(project, file, node, prefix, namespace_name)
  doc = comments.documentationBefore(file.docs, file.processed_source, node._pos)
  qualified_name = _qualified(prefix, node.name)
  is_extern = typeof(node._extern_field_types) == "array" and len(node._extern_field_types) > 0
  modern_file = util.isModernSource(file.path)
  if modern_file then is_extern = is_extern or modern_text.hasPrefix(file, node._pos, ["extern", "struct"]) end if
  kind = "struct"
  signature = "struct " + node.name
  modifiers = []
  if is_extern then kind = "extern_struct" signature = "extern struct " + node.name modifiers = ["extern"] end if
  if node.is_class then
    kind = "class"
    signature = "class " + node.name
    if node.is_abstract then signature = "abstract " + signature modifiers = modifiers + ["abstract"] end if
    if node.is_final then signature = "final " + signature modifiers = modifiers + ["final"] end if
    if typeof(node.base) == "string" and node.base != "" then signature = signature + " extends " + node.base end if
  end if
  if typeof(node.interfaces) == "array" and len(node.interfaces) > 0 then signature = signature + " implements " + strings.join(node.interfaces, ", ") end if
  if node.is_binary then signature = "binary " + signature modifiers = modifiers + ["binary"] end if
  if modern_file then signature = modern_text.header(file, node._pos) end if
  type_sym = _addSymbol(project, file, kind, node.name, qualified_name, "", namespace_name, node._pos, signature, node.name, modifiers, [], "", doc)

  cursor = node._pos + len(node.name)
  field_positions = []
  if modern_file then field_positions = modern_text.memberPositions(file, node._pos) end if
  if len(node.fields) > 0 then
    for fi = 0 to len(node.fields) - 1
      field_name = node.fields[fi]
      field_pos = _findWord(file.processed_source, field_name, cursor, file.docs)
      if modern_file then field_pos = modern_text.memberPosition(field_positions, field_name, field_pos) end if
      cursor = field_pos + len(field_name)
      field_doc = comments.documentationBefore(file.docs, file.processed_source, field_pos)
      field_type = ""
      optional = false
      if is_extern and fi < len(node._extern_field_types) then field_type = node._extern_field_types[fi]
      else
        if typeof(node.field_types) == "array" and fi < len(node.field_types) and typeof(node.field_types[fi]) == "string" then field_type = node.field_types[fi] end if
        if typeof(node.field_optional) == "array" and fi < len(node.field_optional) then optional = node.field_optional[fi] == true end if
      end if
      display_type = _typeName(field_type, optional)
      field_signature = field_name
      if display_type != "" then field_signature = field_signature + " as " + display_type end if
      field_modifiers = []
      if typeof(node.field_visibility) == "array" and fi < len(node.field_visibility) and node.field_visibility[fi] != "public" then
        field_modifiers = [node.field_visibility[fi]]
        field_signature = node.field_visibility[fi] + " " + field_signature
      end if
      if typeof(node.field_defaults) == "array" and fi < len(node.field_defaults) and typeof(node.field_defaults[fi]) != "void" then
        field_signature = field_signature + " = " + expressionText(node.field_defaults[fi])
      end if
      if modern_file then field_signature = modern_text.header(file, field_pos, false, false) end if
      _addSymbol(project, file, "field", field_name, qualified_name + "." + field_name, type_sym.id, namespace_name, field_pos, field_signature, display_type, field_modifiers, [], "", field_doc)
    end for
  end if

  if len(node.methods) > 0 then
    for mi = 0 to len(node.methods) - 1
      method_kind = "method"
      if node.methods[mi].is_static then method_kind = "static_method" end if
      method = node.methods[mi]
      method_sym = _addFunction(project, file, method, method_kind, qualified_name, namespace_name, type_sym.id)
      method_modifiers = []
      if typeof(node.method_visibility) == "array" and len(node.method_visibility) > 0 then
        for vi = 0 to len(node.method_visibility) - 1
          if node.method_visibility[vi][0] == method.name and node.method_visibility[vi][1] != "public" then method_modifiers = method_modifiers + [node.method_visibility[vi][1]] break end if
        end for
      end if
      if typeof(node.override_methods) == "array" and util.containsString(node.override_methods, method.name) then method_modifiers = method_modifiers + ["override"] end if
      if typeof(node.abstract_methods) == "array" and util.containsString(node.abstract_methods, method.name) then method_modifiers = method_modifiers + ["abstract"] end if
      if typeof(node.final_methods) == "array" and util.containsString(node.final_methods, method.name) then method_modifiers = method_modifiers + ["final"] end if
      if len(method_modifiers) > 0 then
        if modern_file == false then method_sym.signature = strings.join(method_modifiers, " ") + " " + method_sym.signature end if
        method_sym.modifiers = method_modifiers + method_sym.modifiers
      end if
    end for
  end if
  if typeof(node.interfaces) == "array" and len(node.interfaces) > 0 then
    for ii = 0 to len(node.interfaces) - 1
      project.relations = tools.arr_vec_push(project.relations, model.RelationDoc(type_sym.id, "", "implements", "exact", node.interfaces[ii]))
    end for
  end if
  if node.is_class and typeof(node.base) == "string" and node.base != "" then
    project.relations = tools.arr_vec_push(project.relations, model.RelationDoc(type_sym.id, "", "extends", "exact", node.base))
  end if
  return type_sym
end function

/// Performs the '_addInterface' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _addInterface(project, file, node, prefix, namespace_name)
  doc = comments.documentationBefore(file.docs, file.processed_source, node._pos)
  qualified_name = _qualified(prefix, node.name)
  signature = "interface " + node.name
  if typeof(node.bases) == "array" and len(node.bases) > 0 then signature = signature + " extends " + strings.join(node.bases, ", ") end if
  if util.isModernSource(file.path) then signature = modern_text.header(file, node._pos) end if
  interface_sym = _addSymbol(project, file, "interface", node.name, qualified_name, "", namespace_name, node._pos, signature, node.name, [], [], "", doc)
  if typeof(node.bases) == "array" and len(node.bases) > 0 then
    for bi = 0 to len(node.bases) - 1
      project.relations = tools.arr_vec_push(project.relations, model.RelationDoc(interface_sym.id, "", "extends", "exact", node.bases[bi]))
    end for
  end if
  cursor = node._pos + len(node.name)
  if len(node.methods) > 0 then
    for i = 0 to len(node.methods) - 1
      if util.isModernSource(file.path) then
        _addFunction(project, file, node.methods[i], "interface_method", qualified_name, namespace_name, interface_sym.id)
        continue
      end if
      declaration_pos = _findWord(file.processed_source, "function", cursor, file.docs)
      if declaration_pos >= 0 then
        node.methods[i]._pos = declaration_pos
        method_pos = _findWord(file.processed_source, node.methods[i].name, declaration_pos + len("function"), file.docs)
        if method_pos >= 0 then cursor = method_pos + len(node.methods[i].name) end if
      end if
      _addFunction(project, file, node.methods[i], "interface_method", qualified_name, namespace_name, interface_sym.id)
    end for
  end if
  return interface_sym
end function

/// Performs the '_addEnum' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _addEnum(project, file, node, prefix, namespace_name)
  doc = comments.documentationBefore(file.docs, file.processed_source, node._pos)
  qualified_name = _qualified(prefix, node.name)
  enum_signature = "enum " + node.name
  if util.isModernSource(file.path) then enum_signature = modern_text.header(file, node._pos) end if
  enum_sym = _addSymbol(project, file, "enum", node.name, qualified_name, "", namespace_name, node._pos, enum_signature, node.name, [], [], "", doc)
  cursor = node._pos + len(node.name)
  variant_positions = []
  if util.isModernSource(file.path) then variant_positions = modern_text.memberPositions(file, node._pos, true) end if
  next_number = 0
  if len(node.variants) == 0 then return enum_sym end if
  for i = 0 to len(node.variants) - 1
    variant_name = node.variants[i]
    variant_pos = _findWord(file.processed_source, variant_name, cursor, file.docs)
    if util.isModernSource(file.path) then variant_pos = modern_text.memberPosition(variant_positions, variant_name, variant_pos) end if
    cursor = variant_pos + len(variant_name)
    variant_doc = comments.documentationBefore(file.docs, file.processed_source, variant_pos)
    if util.isModernSource(file.path) then
      variant_signature = modern_text.enumVariantHeader(file, variant_pos)
      _addSymbol(project, file, "enum_variant", variant_name, qualified_name + "." + variant_name, enum_sym.id, namespace_name, variant_pos, variant_signature, node.name, [], [], "", variant_doc)
      continue
    end if
    value = ""
    if typeof(node.values[i]) != "void" then
      value = expressionText(node.values[i], util.isModernSource(file.path))
      literal_value = try(tools.ast_value(node.values[i]))
      if typeof(literal_value) == "int" then next_number = literal_value + 1 end if
    else
      value = "" + next_number
      next_number = next_number + 1
    end if
    variant_signature = variant_name + " = " + value
    if util.isModernSource(file.path) then variant_signature = _modernIdentifier(variant_name) + " = " + value end if
    _addSymbol(project, file, "enum_variant", variant_name, qualified_name + "." + variant_name, enum_sym.id, namespace_name, variant_pos, variant_signature, node.name, [], [], "", variant_doc)
  end for
  return enum_sym
end function

/// Performs the '_walkDeclarations' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _walkDeclarations(project, file, body, namespace_name)
  if typeof(body) != "array" or len(body) == 0 then return end if
  prefix = _scope(file.package_name, namespace_name)
  for i = 0 to len(body) - 1
    node = body[i]
    kind = tools.ast_kind(node)
    if kind == "NamespaceDecl" or kind == "Import" then continue end if
    if kind == "NamespaceDef" then
      child_namespace = _qualified(namespace_name, node.name)
      doc = comments.documentationBefore(file.docs, file.processed_source, node._pos)
      namespace_qname = _scope(file.package_name, child_namespace)
      namespace_signature = "namespace " + node.name
      if util.isModernSource(file.path) then namespace_signature = modern_text.header(file, node._pos) end if
      _addSymbol(project, file, "namespace", node.name, namespace_qname, "", child_namespace, node._pos, namespace_signature, "", [], [], "", doc)
      _walkDeclarations(project, file, node.body, child_namespace)
    else if kind == "FunctionDef" then _addFunction(project, file, node, "function", prefix, namespace_name, "")
    else if kind == "StructDef" then _addStruct(project, file, node, prefix, namespace_name)
    else if kind == "InterfaceDef" then _addInterface(project, file, node, prefix, namespace_name)
    else if kind == "EnumDef" then _addEnum(project, file, node, prefix, namespace_name)
    else if kind == "ExternFunctionDef" then _addExternFunction(project, file, node, prefix, namespace_name)
    else if kind == "ConstDecl" then
      doc_const = comments.documentationBefore(file.docs, file.processed_source, node._pos)
      signature_const = "const " + node.name
      if tools.ast_kind(node.expr) == "VoidLit" then
        if util.isModernSource(file.path) then signature_const = signature_const + " = null"
        else signature_const = signature_const + " = void"
        end if
      else
        const_value = expressionText(node.expr, util.isModernSource(file.path))
        if typeof(const_value) == "string" then
          signature_const = signature_const + " = " + const_value
        else
          signature_const = signature_const + " = ..."
        end if
      end if
      if util.isModernSource(file.path) then signature_const = modern_text.header(file, node._pos, false, false) end if
      _addSymbol(project, file, "constant", node.name, _qualified(prefix, node.name), "", namespace_name, node._pos, signature_const, "", [], [], "", doc_const)
    else if kind == "Assign" or kind == "SynchronizedDecl" then
      doc_global = comments.documentationBefore(file.docs, file.processed_source, node._pos)
      global_name = node.name
      signature_global = global_name
      declared_type = ""
      global_modifiers = []
      if kind == "SynchronizedDecl" then signature_global = "synchronized " + global_name
      else
        if tools.ast_kind(node.expr) == "TypeGuard" and node.expr.binding_write == 1 then
          signature_global = "var " + global_name
          global_modifiers = ["var"]
        end if
        declared_type = _typeName(node.declared_type, node.declared_optional)
        if declared_type != "" then signature_global = signature_global + " as " + declared_type end if
      end if
      if util.isModernSource(file.path) then signature_global = modern_text.header(file, node._pos, true, false) end if
      _addSymbol(project, file, "global", global_name, _qualified(prefix, global_name), "", namespace_name, node._pos, signature_global, declared_type, global_modifiers, [], "", doc_global)
    end if
  end for
end function

/// Indexes qualified symbol names by kind for call and inheritance resolution.
/// @internal
function _nameIndex(symbols)
  index = tools.fastmap_new(2048)
  if len(symbols) == 0 then return index end if
  for i = 0 to len(symbols) - 1
    sym = symbols[i]
    key = sym.kind + ":" + sym.qualified_name
    entry = tools.fastmap_get(index, key, 0)
    if typeof(entry) == "array" then
      index = tools.fastmap_set(index, key, [entry[0], entry[1] + 1])
    else
      index = tools.fastmap_set(index, key, [sym.id, 1])
    end if
  end for
  return index
end function

/// Resolves one unambiguous candidate using the indexed symbol names.
/// @internal
function _resolveUnique(index, candidates, allowed_kinds)
  found = ""
  count = 0
  if len(candidates) == 0 then return "" end if
  for ci = 0 to len(candidates) - 1
    candidate = candidates[ci]
    for ki = 0 to len(allowed_kinds) - 1
      entry = tools.fastmap_get(index, allowed_kinds[ki] + ":" + candidate, 0)
      if typeof(entry) == "array" then
        found = entry[0]
        count = count + entry[1]
      end if
    end for
  end for
  if count == 1 then return found end if
  return ""
end function

/// Performs the '_aliasTargetPackage' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _aliasTargetPackage(project, file_id, alias)
  file = _fileById(project, file_id)
  if typeof(file) != "struct" then return "" end if
  if len(file.imports) == 0 then return "" end if
  for i = 0 to len(file.imports) - 1
    item = file.imports[i]
    if item.alias == alias and item.target_file_id != "" then
      target = _fileById(project, item.target_file_id)
      if typeof(target) == "struct" then return target.package_name end if
    end if
  end for
  return ""
end function

/// Performs the '_resolveCalls' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _resolveCalls(project, name_index)
  function_kinds = ["function", "nested_function", "method", "static_method", "operator", "interface_method", "extern_function"]
  if len(project.call_references) == 0 then return end if
  for i = 0 to len(project.call_references) - 1
    ref = project.call_references[i]
    raw = ref.raw_target
    candidates = []
    caller = _symbolById(project, ref.caller_id)
    if typeof(caller) == "struct" and strings.startsWith(raw, "this.") then
      method_name = strings.substr(raw, 5, len(raw) - 5)
      container = _symbolById(project, caller.container_id)
      if typeof(container) == "struct" then candidates = candidates + [container.qualified_name + "." + method_name] end if
    end if
    dot = strings.indexOf(raw, ".", 0)
    if typeof(dot) == "int" and dot > 0 then
      first = strings.substr(raw, 0, dot)
      remainder = strings.substr(raw, dot + 1, len(raw) - dot - 1)
      alias_package = _aliasTargetPackage(project, ref.file_id, first)
      if alias_package != "" then candidates = candidates + [alias_package + "." + remainder] end if
    end if
    if ref.namespace_name != "" then candidates = candidates + [_scope(ref.package_name, ref.namespace_name) + "." + raw] end if
    if ref.package_name != "" then candidates = candidates + [ref.package_name + "." + raw] end if
    candidates = candidates + [raw]
    target_id = _resolveUnique(name_index, candidates, function_kinds)
    certainty = "exact"
    if ref.dynamic then certainty = "dynamic" end if
    if target_id != "" then
      project.relations = tools.arr_vec_push(project.relations, model.RelationDoc(ref.caller_id, target_id, "calls", certainty, raw))
    else if strings.contains(raw, ".") and not strings.startsWith(raw, "std.") then
      project.relations = tools.arr_vec_push(project.relations, model.RelationDoc(ref.caller_id, "", "calls", "unresolved", raw))
    end if
  end for
end function

/// Performs the '_resolveTypeRelations' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _resolveTypeRelations(project, name_index)
  type_kinds = ["struct", "class", "extern_struct", "interface", "enum"]
  if len(project.relations) == 0 then return end if
  for i = 0 to len(project.relations) - 1
    relation = project.relations[i]
    if (relation.kind != "implements" and relation.kind != "extends") or relation.to_id != "" then continue end if
    source = _symbolById(project, relation.from_id)
    candidates = [relation.label]
    if typeof(source) == "struct" and source.namespace_name != "" then candidates = candidates + [_scope(source.package_name, source.namespace_name) + "." + relation.label] end if
    if typeof(source) == "struct" and source.package_name != "" then candidates = candidates + [source.package_name + "." + relation.label] end if
    relation.to_id = _resolveUnique(name_index, candidates, type_kinds)
    if relation.to_id == "" then relation.certainty = "unresolved" end if
  end for
end function

/// Performs the '_validateCoverage' step in MiniDoc's symbol-analysis pipeline.
/// @internal
function _validateCoverage(project)
  required = ["function", "method", "static_method", "operator", "interface_method", "struct", "class", "extern_struct", "interface", "enum", "extern_function"]
  if len(project.symbols) == 0 then return end if
  for i = 0 to len(project.symbols) - 1
    covered_sym = project.symbols[i]
    if util.containsString(required, covered_sym.kind) and covered_sym.summary == "" and covered_sym.internal == false then
      file = _fileById(project, covered_sym.file_id)
      if typeof(file) != "struct" or util.isProjectSource(file.path, project.config.entry, project.config.source_roots) == false then continue end if
      _diagnostic(project, "warning", "MD2201", file, covered_sym.position, "public symbol has no documentation: " + covered_sym.qualified_name)
    end if
  end for
end function

/// Report duplicate lifecycle hooks within one source-file suite.
/// @internal
function _validateTestFixtureUniqueness(project)
  if len(project.symbols) < 2 then return end if
  roles = ["beforeall", "afterall", "beforeeach", "aftereach"]
  for i = 0 to len(project.symbols) - 1
    current = project.symbols[i]
    if len(current.tags) == 0 then continue end if
    for ri = 0 to len(roles) - 1
      role = roles[ri]
      current_has_role = false
      for ti = 0 to len(current.tags) - 1
        if current.tags[ti].name == role then current_has_role = true break end if
      end for
      if not current_has_role then continue end if
      if i == 0 then continue end if
      for j = 0 to i - 1
        previous = project.symbols[j]
        if previous.file_id != current.file_id or len(previous.tags) == 0 then continue end if
        for pti = 0 to len(previous.tags) - 1
          if previous.tags[pti].name == role then
            file = _fileById(project, current.file_id)
            if typeof(file) == "struct" then _diagnostic(project, "warning", "MD2308", file, current.position, "duplicate @" + role + " in one std.test source suite") end if
            break
          end if
        end for
      end for
    end for
  end for
end function

/// Returns whether a declaration belongs to the configured summary-quality scope.
/// @internal
function _summaryQualityEligible(project, doc_symbol)
  if _warningScopeIncludes(project.config.summary_quality_warnings, doc_symbol.internal) == false then return false end if
  if strings.trim(doc_symbol.summary) == "" then return false end if
  file = _fileById(project, doc_symbol.file_id)
  if typeof(file) != "struct" then return false end if
  return util.isProjectSource(file.path, project.config.entry, project.config.source_roots)
end function

/// Reports generic and excessively reused documentation summaries.
/// @internal
function _validateSummaryQuality(project)
  if project.config.summary_quality_warnings == "off" or len(project.symbols) == 0 then return end if
  groups = tools.fastmap_new(2048)
  for i = 0 to len(project.symbols) - 1
    quality_sym = project.symbols[i]
    if _summaryQualityEligible(project, quality_sym) == false then continue end if
    normalized = strings.toLowerAscii(strings.trim(quality_sym.summary))
    quality_file = _fileById(project, quality_sym.file_id)
    if strings.contains(normalized, "behavior for the active subsystem") then
      _diagnostic(project, "warning", "MD2202", quality_file, quality_sym.position, "documentation summary is generic: " + quality_sym.qualified_name)
    end if
    group = tools.fastmap_get(groups, normalized, 0)
    if typeof(group) == "array" then groups = tools.fastmap_set(groups, normalized, [group[0] + 1, group[1]])
    else groups = tools.fastmap_set(groups, normalized, [1, quality_sym])
    end if
  end for
  items = tools.fastmap_items(groups)
  if len(items) == 0 then return end if
  for i = 0 to len(items) - 1
    group = items[i][1]
    if group[0] < project.config.duplicate_summary_threshold then continue end if
    first_sym = group[1]
    first_file = _fileById(project, first_sym.file_id)
    _diagnostic(project, "warning", "MD2203", first_file, first_sym.position, "documentation summary is reused by " + group[0] + " declarations: " + first_sym.summary)
  end for
end function

/// Enriches a loaded project with declarations, calls, type relations, and documentation diagnostics.
/// @param project Project model populated by the source loader.
/// @since 0.1.0
function analyze(project)
  project.diagnostics = tools.arr_vec_from_array(project.diagnostics, 256)
  // Build symbols without copying the full array for every declaration. The
  // index also keeps duplicate and parent lookups constant-time while walking.
  project.symbols = tools.arr_vec_from_array(project.symbols, 1024)
  project.symbol_index = tools.fastmap_new(2048)
  project.call_references = tools.arr_vec_from_array(project.call_references, 1024)
  project.relations = tools.arr_vec_from_array(project.relations, 1024)
  if len(project.files) > 0 then
    for i = 0 to len(project.files) - 1
      file = project.files[i]
      _walkDeclarations(project, file, file.program, "")
    end for
  end if
  project.symbols = tools.arr_vec_finish(project.symbols)
  project.call_references = tools.arr_vec_finish(project.call_references)
  name_index = _nameIndex(project.symbols)
  _resolveCalls(project, name_index)
  project.relations = tools.arr_vec_finish(project.relations)
  _resolveTypeRelations(project, name_index)
  _validateTestFixtureUniqueness(project)
  _validateCoverage(project)
  _validateSummaryQuality(project)
  // The public model keeps the ordered array; the transient lookup index must
  // not retain a second reference to every symbol after analysis.
  project.symbol_index = 0
  project.diagnostics = tools.arr_vec_finish(project.diagnostics)
  return project
end function
