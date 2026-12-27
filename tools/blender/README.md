# R6 exhaust Blender workbench

Blender 4.3.2 is installed outside the repo at:

    D:\Tools\Blender\blender-4.3.2-windows-x64\blender.exe

The first pass exports the current Godot procedural R6 exhaust and opens it against the KFM BN6
reference. It is a working scene, not a final overlay.

## Commands

Export the game geometry:

    godot --headless --path . -s res://tools/diagnostics/export_r6_exhaust_glb.gd

Build the Blender scene and KFM overlay:

    "D:\Tools\Blender\blender-4.3.2-windows-x64\blender.exe" -b --factory-startup `
        -P tools\blender\build_r6_exhaust_scene.py

Outputs:

- `tools/blender/out/r6_exhaust_current.glb` — current procedural R6 exhaust, 131 meshes
- `tools/blender/r6_exhaust_kfm.blend` — working scene, KFM camera and reference background
- `tools/blender/out/r6_kfm_blender_overlay.png` — KFM camera render over the reference

Create the static authored geometry:

    "D:\Tools\Blender\blender-4.3.2-windows-x64\blender.exe" -b --factory-startup `
        -P tools\blender\make_r6_exhaust_static.py

That produces:

- `assets/models/yamaha_yzf_r6/exhaust_static.glb` — one joined static mesh, `R6ExhaustStatic`, current geometry
- `tools/blender/r6_exhaust_static.blend` — the static Blender scene

The static mesh is 29,110 vertices / 46,808 triangles / 47 materials and is current (0.85-forward)
geometry. It is not wired into the game. The better perspective for the hand match is the BN6
flange-plane fit: four port centres plus the four visible flange bolt holes, RMS 8.9 px at focal
5303 px (`tools/diagnostics/out/r6_bn6_flange_fit_085.png`). The KFM box-top camera remains a
working view, not a verified match.

The GLB import axis is Godot (X across, Y up, Z forward) -> Blender (X, -Z, Y); the camera script
applies the same conversion to the fitted camera.

## Current limitations

The KFM camera is the 7-point fit (`tools/diagnostics/out/r6_kfm_bn6_fit_036.json`, focal 24599.999 px).
The fit's k1 term is not applied. The box-top anchor is still an estimate and the current overlay
shows the primaries/box off; this is the starting point for editing the mesh in Blender.
