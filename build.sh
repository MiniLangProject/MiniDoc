#!/usr/bin/env bash
#
# Copyright 2026 Nils Kopal
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
# http://www.apache.org/licenses/LICENSE-2.0

set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
compiler="${MINILANG_COMPILER:-$root/../MiniLangCompilerML/build/mlc_linux_x64}"
output="$root/build"
heap_reserve="${MINIDOC_HEAP_RESERVE:-16g}"
heap_commit="${MINIDOC_HEAP_COMMIT:-32m}"
mkdir -p "$output"

"$compiler" "$root/src/main.ml" "$output/minidoc" \
  --target linux-x64 -I "$root/src" -I "$root/../MiniLangCompilerML" \
  --heap-reserve "$heap_reserve" --heap-commit "$heap_commit" --heap-shrink
chmod +x "$output/minidoc"
for suite in runtests modern_syntax modern_metrics; do
  test_binary="$output/minidoc_${suite}_tests"
  if [[ "$suite" == "runtests" ]]; then test_binary="$output/minidoc_tests"; fi
  "$compiler" "$root/tests/$suite.ml" "$test_binary" \
    --target linux-x64 -I "$root/src" -I "$root/../MiniLangCompilerML"
  chmod +x "$test_binary"
  "$test_binary" "$root"
done

echo "MiniDoc build completed: $output"
