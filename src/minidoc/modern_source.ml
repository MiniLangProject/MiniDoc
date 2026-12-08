/*
Copyright 2026 Nils Kopal

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

http://www.apache.org/licenses/LICENSE-2.0
*/

//! Preserves Modern declaration spelling and locates members in compiler tokens.

package minidoc.modern_source

import std.string as strings
import mlc.minilang_parser as parser
import mlc.tools as tools
import minidoc.util as util

/// Reads one value from a caller-owned token arena without changing parser state.
/// @internal
function _value(tokens, index)
  value_id = parser._token_u32_read(tokens.value_ids, index)
  if value_id <= 0 then return parser._token_fixed_value(tokens.kinds[index]) end if
  return tools.arr_vec_get(tokens.texts, value_id - 1, "")
end function

/// Finds a positioned declaration token without rescanning preceding declarations.
/// @internal
function _firstToken(tokens, start_pos)
  low = 0
  high = tokens.count
  while low < high
    middle = (low + high) >> 1
    if parser._token_u32_read(tokens.positions, middle) < start_pos then low = middle + 1
    else high = middle
    end if
  end while
  return low
end function

/// Checks declaration keywords without depending on optional source whitespace.
/// @param file Parsed Modern file with positioned compiler tokens.
/// @param start_pos Start of a declaration.
/// @param words Expected leading token values.
/// @internal
function hasPrefix(file, start_pos, words)
  tokens = file.modern_tokens
  if typeof(tokens) != "struct" or typeof(try(tokens.kinds)) != "bytes" then return false end if
  first = _firstToken(tokens, start_pos)
  if first + len(words) > tokens.count then return false end if
  for index = 0 to len(words) - 1
    if _value(tokens, first + index) != words[index] then return false end if
  end for
  return true
end function

/// Collapses header whitespace and comments while preserving literal spelling.
/// @internal
function _compact(source)
  result = ""
  cursor = 0
  pending_space = false
  in_string = false
  escaped = false
  while cursor < len(source)
    ch = source[cursor]
    if in_string then
      if ch == "\r" and cursor + 1 < len(source) and source[cursor + 1] == "\n" then cursor = cursor + 1 ch = "\n" end if
      if ch == "\n" then result = result + "\\n"
      else if ch == "\r" then result = result + "\\r"
      else if ch == "\t" then result = result + "\\t"
      else if ch == "\0" then result = result + "\\0"
      else result = result + ch
      end if
      if escaped then escaped = false
      else if ch == "\\" then escaped = true
      else if ch == "\"" then in_string = false
      end if
      cursor = cursor + 1
      continue
    end if
    if util.isWhitespaceChar(ch) then pending_space = true cursor = cursor + 1 continue end if
    if ch == "/" and cursor + 1 < len(source) and source[cursor + 1] == "/" then
      cursor = cursor + 2
      while cursor < len(source) and source[cursor] != "\n"
        cursor = cursor + 1
      end while
      pending_space = true
      continue
    end if
    if ch == "/" and cursor + 1 < len(source) and source[cursor + 1] == "*" then
      cursor = cursor + 2
      while cursor < len(source)
        if source[cursor] == "*" and cursor + 1 < len(source) and source[cursor + 1] == "/" then cursor = cursor + 2 break end if
        cursor = cursor + 1
      end while
      pending_space = true
      continue
    end if
    if pending_space and result != "" then result = result + " " end if
    pending_space = false
    result = result + ch
    if ch == "\"" then in_string = true escaped = false end if
    cursor = cursor + 1
  end while
  return strings.trim(result)
end function

/// Preserves a Modern enum variant without evaluating or inventing its value.
/// @param file Parsed Modern file with positioned compiler tokens.
/// @param start_pos Positioned enum variant name.
/// @internal
function enumVariantHeader(file, start_pos)
  tokens = file.modern_tokens
  if typeof(tokens) != "struct" or typeof(try(tokens.kinds)) != "bytes" then return "" end if
  first = _firstToken(tokens, start_pos)
  if first >= tokens.count then return "" end if
  parentheses = 0
  brackets = 0
  braces = 0
  end_pos = len(file.processed_source)
  for index = first to tokens.count - 1
    kind = parser._token_kind_name(tokens.kinds[index])
    value = _value(tokens, index)
    position = parser._token_u32_read(tokens.positions, index)
    if kind == "EOF" then end_pos = position break end if
    if parentheses == 0 and brackets == 0 and braces == 0 and (kind == "COMMA" or (kind == "OP" and value == "}")) then end_pos = position break end if
    if kind == "LPAREN" then parentheses = parentheses + 1 end if
    if kind == "RPAREN" then parentheses = parentheses - 1 end if
    if kind == "LBRACK" then brackets = brackets + 1 end if
    if kind == "RBRACK" then brackets = brackets - 1 end if
    if kind == "OP" and value == "{" then braces = braces + 1 end if
    if kind == "OP" and value == "}" then braces = braces - 1 end if
  end for
  return _compact(strings.substr(file.processed_source, start_pos, end_pos - start_pos))
end function

/// Returns an original Modern header, excluding its body or statement delimiter.
/// @param file Parsed file with its original positioned Modern tokens.
/// @param start_pos Start of the declaration in the original source.
/// @param binding_only Stop before a binding's initializer when true.
/// @param body_header Stop at a declaration body when true.
/// @internal
function header(file, start_pos, binding_only = false, body_header = true)
  tokens = file.modern_tokens
  source = file.processed_source
  if typeof(tokens) != "struct" or typeof(try(tokens.kinds)) != "bytes" then return "" end if
  end_pos = len(source)
  parentheses = 0
  brackets = 0
  braces = 0
  first = _firstToken(tokens, start_pos)
  if first >= tokens.count then return "" end if
  for index = first to tokens.count - 1
    position = parser._token_u32_read(tokens.positions, index)
    if position < start_pos then continue end if
    kind = parser._token_kind_name(tokens.kinds[index])
    value = _value(tokens, index)
    if kind == "EOF" then end_pos = position break end if
    if parentheses == 0 and brackets == 0 and braces == 0 then
      if kind == "SEMI" or (body_header and kind == "OP" and value == "{") or (binding_only and kind == "OP" and value == "=") then end_pos = position break end if
    end if
    if kind == "LPAREN" then parentheses = parentheses + 1 end if
    if kind == "RPAREN" then parentheses = parentheses - 1 end if
    if kind == "LBRACK" then brackets = brackets + 1 end if
    if kind == "RBRACK" then brackets = brackets - 1 end if
    if kind == "OP" and value == "{" then braces = braces + 1 end if
    if kind == "OP" and value == "}" then braces = braces - 1 end if
  end for
  return _compact(strings.substr(source, start_pos, end_pos - start_pos))
end function

/// Reads parameter defaults in their original Modern spelling, before lowering.
/// @param file Parsed Modern file with positioned compiler tokens.
/// @param start_pos Start of a callable declaration.
/// @internal
function parameterDefaults(file, start_pos)
  result = []
  tokens = file.modern_tokens
  if typeof(tokens) != "struct" or typeof(try(tokens.kinds)) != "bytes" then return result end if
  first = _firstToken(tokens, start_pos)
  if first >= tokens.count then return result end if
  parentheses = 0
  brackets = 0
  braces = 0
  started = false
  parameter_name = ""
  default_start = -1
  for index = first to tokens.count - 1
    kind = parser._token_kind_name(tokens.kinds[index])
    value = _value(tokens, index)
    position = parser._token_u32_read(tokens.positions, index)
    if kind == "EOF" then break end if
    if started == false then
      if kind == "LPAREN" then started = true parentheses = 1 end if
      continue
    end if
    if parentheses == 1 and brackets == 0 and braces == 0 then
      if kind == "COMMA" or kind == "RPAREN" then
        if default_start >= 0 then result = result + [[parameter_name, _compact(strings.substr(file.processed_source, default_start, position - default_start))]] end if
        if kind == "RPAREN" then break end if
        parameter_name = ""
        default_start = -1
        continue
      end if
      if default_start < 0 and kind == "IDENT" then parameter_name = value end if
      if default_start < 0 and kind == "OP" and value == "=" then default_start = position + 1 end if
    end if
    if kind == "LPAREN" then parentheses = parentheses + 1 end if
    if kind == "RPAREN" then parentheses = parentheses - 1 end if
    if kind == "LBRACK" then brackets = brackets + 1 end if
    if kind == "RBRACK" then brackets = brackets - 1 end if
    if kind == "OP" and value == "{" then braces = braces + 1 end if
    if kind == "OP" and value == "}" then braces = braces - 1 end if
  end for
  return result
end function

/// Locates field or enum declarations without matching names inside literals.
/// @param file Parsed Modern source file.
/// @param start_pos Start of the owning type declaration.
/// @param enum_mode Locate comma-separated enum variants instead of typed fields.
/// @internal
function memberPositions(file, start_pos, enum_mode = false)
  result = []
  tokens = file.modern_tokens
  if typeof(tokens) != "struct" or typeof(try(tokens.kinds)) != "bytes" then return result end if
  depth = 0
  parentheses = 0
  brackets = 0
  declaration_start = -1
  last_name = ""
  assigned = false
  method = false
  first = _firstToken(tokens, start_pos)
  if first >= tokens.count then return result end if
  for index = first to tokens.count - 1
    position = parser._token_u32_read(tokens.positions, index)
    if position < start_pos then continue end if
    kind = parser._token_kind_name(tokens.kinds[index])
    value = _value(tokens, index)
    if kind == "OP" and value == "{" then depth = depth + 1 continue end if
    if kind == "OP" and value == "}" then
      depth = depth - 1
      if depth == 0 then break end if
      if depth == 1 and not assigned then declaration_start = -1 last_name = "" method = false end if
      continue
    end if
    if depth != 1 then continue end if
    if declaration_start < 0 and kind != "SEMI" then
      declaration_start = position
      if enum_mode and kind == "IDENT" then result = result + [[value, position]] end if
    end if
    if kind == "LPAREN" then
      if parentheses == 0 and brackets == 0 and assigned == false then method = true end if
      parentheses = parentheses + 1
    end if
    if kind == "RPAREN" then parentheses = parentheses - 1 end if
    if kind == "LBRACK" then brackets = brackets + 1 end if
    if kind == "RBRACK" then brackets = brackets - 1 end if
    if parentheses != 0 or brackets != 0 then continue end if
    if kind == "IDENT" and assigned == false then last_name = value end if
    if not enum_mode and not method and not assigned and last_name != "" and (kind == "SEMI" or (kind == "OP" and value == "=")) then
      result = result + [[last_name, declaration_start]]
      assigned = true
    end if
    if kind == "SEMI" or (enum_mode and kind == "COMMA") then
      declaration_start = -1
      last_name = ""
      assigned = false
      method = false
    end if
  end for
  return result
end function

/// Selects a source member position from the owning type's lexical index.
/// @param positions Name/position pairs returned by memberPositions.
/// @param name Semantic field or variant name, without identifier escaping.
/// @param fallback Position to retain if an incomplete source has no match.
/// @internal
function memberPosition(positions, name, fallback)
  for each item in positions
    if item[0] == name then return item[1] end if
  end for
  return fallback
end function
