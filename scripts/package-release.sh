#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Packages existing release binaries and documentation locally.
# Supply the final published GitHub commit IDs, after publishing both sources:
#   scripts/package-release.sh <MiniDoc-commit> <MiniLangCompilerML-commit>
# Requires Bash and Python 3 (standard library only).

set -euo pipefail

if [[ $# -ne 2 ]]; then
  printf 'Usage: %s <final-MiniDoc-GitHub-SHA> <final-compiler-GitHub-SHA>\n' "$0" >&2
  exit 2
fi

minidoc_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"

python3 - "$minidoc_root" "$1" "$2" <<'PY'
from __future__ import annotations

import gzip
import hashlib
import io
import re
import stat
import struct
import sys
import tarfile
import tempfile
import zipfile
from pathlib import Path


def fail(message: str) -> None:
    raise SystemExit(f"Release packaging error: {message}")


root = Path(sys.argv[1])
minidoc_commit = sys.argv[2].lower()
compiler_commit = sys.argv[3].lower()
for name, revision in (("MiniDoc", minidoc_commit), ("compiler", compiler_commit)):
    if re.fullmatch(r"[0-9a-f]{40}", revision) is None:
        fail(f"{name} revision must be the complete 40-character GitHub commit SHA")

version = "0.5.0"
compiler_version = "1.3.21"
app_source = root / "src/minidoc/app.ml"
if not app_source.is_file():
    fail(f"missing source version file: {app_source}")
source_version = re.search(
    r'^const VERSION = "([^"]+)"', app_source.read_text(encoding="utf-8"), re.MULTILINE
)
if source_version is None or source_version.group(1) != version:
    fail(f"src/minidoc/app.ml must declare MiniDoc {version}")

linux_path = root / "build/minidoc"
windows_path = root / "build/minidoc_windows_x64.exe"
if not windows_path.is_file():
    windows_path = root / "build/minidoc.exe"
documents = {
    "README.md": root / "README.md",
    "LICENSE": root / "LICENSE",
    "CHANGELOG.md": root / "CHANGELOG.md",
    "docs/ML2.md": root / "docs/ML2.md",
    "docs/verification/MODERN_SYNTAX_2026-12-08.md": root / "docs/verification/MODERN_SYNTAX_2026-12-08.md",
}
for path in [linux_path, windows_path, *documents.values()]:
    if not path.is_file():
        fail(f"missing release input: {path}")

linux_binary = linux_path.read_bytes()
windows_binary = windows_path.read_bytes()
if (
    len(linux_binary) < 20
    or linux_binary[:6] != b"\x7fELF\x02\x01"
    or struct.unpack_from("<H", linux_binary, 18)[0] != 62
):
    fail(f"{linux_path.name} must be a little-endian Linux x64 ELF binary")
if len(windows_binary) < 64 or windows_binary[:2] != b"MZ":
    fail(f"{windows_path.name} must be a Windows x64 PE binary")
pe_offset = struct.unpack_from("<I", windows_binary, 60)[0]
if (
    pe_offset + 26 > len(windows_binary)
    or windows_binary[pe_offset : pe_offset + 4] != b"PE\0\0"
    or struct.unpack_from("<H", windows_binary, pe_offset + 4)[0] != 0x8664
    or struct.unpack_from("<H", windows_binary, pe_offset + 24)[0] != 0x20B
):
    fail(f"{windows_path.name} must be a Windows x64 PE32+ binary")

linux_hash = hashlib.sha256(linux_binary).hexdigest()
windows_hash = hashlib.sha256(windows_binary).hexdigest()
build_info = f"""MiniDoc release: {version}
MiniDoc repository: https://github.com/MiniLangProject/MiniDoc
MiniDoc final GitHub commit: {minidoc_commit}

Compiler/frontend/standard-library version: {compiler_version}
Compiler repository: https://github.com/MiniLangProject/MiniLangCompilerML
Compiler final GitHub commit: {compiler_commit}

Release binary SHA-256 checksums:
{linux_hash}  minidoc (linux-x64)
{windows_hash}  minidoc.exe (windows-x64)

Validation details: see docs/verification/MODERN_SYNTAX_2026-12-08.md.
Windows execution: not performed; the Windows binary was cross-compiled.
Archive timestamps and permissions are normalized for reproducible packaging.
""".encode("utf-8")

common = {name: path.read_bytes() for name, path in documents.items()}
common["BUILD_INFO.txt"] = build_info
linux_files = {**common, "minidoc": linux_binary}
windows_files = {**common, "minidoc.exe": windows_binary}
linux_name = f"MiniDoc-{version}-linux-x64.tar.gz"
windows_name = f"MiniDoc-{version}-windows-x64.zip"
dist = root / "dist"
dist.mkdir(parents=True, exist_ok=True)

# Build complete temporary files before replacing any existing local assets.
with tempfile.TemporaryDirectory(prefix="minidoc-release-", dir=dist) as temporary:
    staging = Path(temporary)
    linux_archive = staging / linux_name
    with linux_archive.open("wb") as raw:
        with gzip.GzipFile(filename="", mode="wb", fileobj=raw, mtime=0) as compressed:
            with tarfile.open(fileobj=compressed, mode="w", format=tarfile.USTAR_FORMAT) as archive:
                for name, contents in sorted(linux_files.items()):
                    member = tarfile.TarInfo(name)
                    member.size = len(contents)
                    member.mode = 0o755 if name == "minidoc" else 0o644
                    member.mtime = 0
                    member.uid = member.gid = 0
                    member.uname = member.gname = ""
                    archive.addfile(member, io.BytesIO(contents))

    windows_archive = staging / windows_name
    with zipfile.ZipFile(windows_archive, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        for name, contents in sorted(windows_files.items()):
            member = zipfile.ZipInfo(name, date_time=(1980, 1, 1, 0, 0, 0))
            member.create_system = 3
            member.compress_type = zipfile.ZIP_DEFLATED
            mode = 0o755 if name == "minidoc.exe" else 0o644
            member.external_attr = (stat.S_IFREG | mode) << 16
            archive.writestr(member, contents)

    asset_names = [linux_name, windows_name]
    for name in list(asset_names):
        digest = hashlib.sha256((staging / name).read_bytes()).hexdigest()
        checksum_name = name + ".sha256"
        (staging / checksum_name).write_text(f"{digest}  {name}\n", encoding="ascii")
        asset_names.append(checksum_name)

    for name in asset_names:
        (staging / name).chmod(0o644)
        (staging / name).replace(dist / name)
        print(dist / name)
PY
