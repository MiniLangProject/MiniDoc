# MiniDoc 0.5.1

This maintenance release updates the embedded MiniLang frontend to 1.3.49 and fixes four issues found while documenting Classic and Modern projects.

- Keep documentation attached to Classic methods with visibility modifiers.
- Render unnamed native parameters with their original types and match documentation by position (arg1, arg2, ...).
- Index same-named local callbacks in separate branches independently while retaining duplicate declaration diagnostics.
- Stabilize fractional SVG coordinates across compiler versions.

Older Classic projects using newly reserved identifiers such as binary or override may still require an older frontend. Check diagnostics before relying on coverage totals.

The Linux and Windows x64 archives include the executable, documentation and build provenance. Verify the archive with its matching SHA-256 file.

## Verification

The Classic regression suite, 64 Modern syntax checks and the Modern metrics suite passed on Windows x64 and Linux x64 (Ubuntu under WSL). Self-documentation on Windows covered 71 of 71 items with zero warnings.
