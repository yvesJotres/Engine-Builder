# AGENTS.md

**Before your first edit and before any commit, read [docs/session_file_ownership.md](docs/session_file_ownership.md) and add your row.** Several Claude and Codex sessions share this folder.

See [GEMINI.md](file:///d:/Projects/Engine%20Builder/GEMINI.md) for full project rules, Godot executable paths, auto-patch publishing workflows, and device debugging policies.

## Required references for all 3D geometry

- Before creating or changing any 3D part, inspect a real-world reference for that part. This applies to procedural meshes, authored assets, hidden internals, mounts, fasteners, cables and moving connections across all presets.
- Use OEM diagrams, service manuals, real photographs or clear reference video frames to establish shape, placement and connections. Check that the source applies to the intended model and variant. Share geometry only where the references support a common design.
- Use verified dimensions from specifications, dimensioned drawings, scans or measurements. Derive fit from those dimensions and record the inputs. A photograph alone does not establish exact scale. Never invent missing dimensions or use existing game estimates as verified measurements.
- Record the source link or file, page or timestamp, applicable variants, supported features, derived dimensions and unresolved gaps in the relevant project reference notes (`docs/*_references.md`). Label each figure SOURCED or ESTIMATE with its citation. If evidence is missing, flag the gap and leave that detail unchanged or unbuilt while continuing supported work.
- Follow the 3D geometry workflow in [TEAM-CHARTER.md](docs/TEAM-CHARTER.md#L103): a preset dimension that is still an ESTIMATE after one sourcing attempt stops for Yves to decide.
- Compare the result with the references from multiple angles. Checked means at least front, side, top and rear three-quarter views, for every preset that shares the geometry. For assemblies, inspect opaque and transparent views and check attachment points, alignment, clearances and moving parts through their travel. Report what was verified and what remains uncertain.
