// SPDX-License-Identifier: Apache-2.0
//! A Classic module consumed by Modern code.
package sample.legacy
import "modern_helper.ml2" as helper
/// Returns the supplied integer.
/// @param value Input value.
/// @returns The input value.
function identity(value as int) returns int
  return value
end function
