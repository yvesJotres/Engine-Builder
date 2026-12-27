# Grid, unroll and coloured-overlay workflow

User-provided examples from Claude Opus 5.6's work are saved in
`docs/reference_images/method/claude_opus_5_6/`. They are 2015 YZF-R1/R1M examples (side
grid, catalyst-box close-up, reference contact sheet, engine teardown, exhaust-header
photos and a coloured engine overlay), not 2017 YZF-R6 pages. They are retained as a
**method reference**; they are not R6 measurements.

The workflow they demonstrate:

1. **Grid the reference** with a labelled pixel grid and read feature coordinates.
   The grid is a reading aid. A known scale anchor (wheelbase, exhaust-port pitch, can
   diameter or a dimensioned fastener) still converts pixels to millimetres.

2. **Unroll / straighten the curved or circular reference.** Lay the pipe centre-line
   (or a circular/annular feature) out as a straight strip, put the grid on that strip,
   and measure the length, taper, bands and features there. Model the part from the
   straight pattern and bend it back into the reference shape afterwards. A straight
   strip is a modelling aid, not proof that the curved part is correct.

3. **Overlay the coloured 3D parts on the reference.** Render the 3D part with one flat
   colour per functional group, register it to the photo on the same anchors as the
   orthographic overlay, and composite it semi-transparently. The colours show which
   modelled part covers which reference feature; hidden or invented geometry is visible
   immediately.

Tools in this project:

| Tool | Use |
|---|---|
| `tools/diagnostics/grid_reference.py` | Add a labelled grid/crop to a reference image. |
| `tools/diagnostics/unwrap_reference.py` | Unroll a circular/annular region (`cylinder`) or straighten a pipe around a centre-line (`curve`). |
| `tools/diagnostics/overlay_r6_colored.gd` | Orthographic side render of the R6 exhaust with flat colours by functional group. |
| `tools/diagnostics/colored_overlay.py` | Register a white-background coloured render to a reference photo and composite it semi-transparently. |
| `tools/diagnostics/overlay_fit_tool.py` | High-resolution camera-fit and point-pick workbench; rejects images below 1200x800 and records SHA-256/source provenance. |
| `tools/diagnostics/export_r6_reference_model.gd` | Export R6 reference points and centre-lines for the workbench. |

R6 colour groups in `overlay_r6_colored.gd`: red headers, orange secondaries, blue
catalyst box, purple EXUP/collector, green silencer, yellow mounts, pink sensors.

R6 checks made with the workflow:

- Grids: `docs/reference_images/exhaust/yamaha_yzf_r6/checks/r6_bn6_header_one_grid.png`,
  `r6_bn6_header_main_grid.png`, `r6_bn6_assembly_00_grid.png`,
  `r6_bn6_headers_06_grid.png`.
- Coloured overlay: `r6_2017_colored_overlay.png` from the 2017 right-side press photo;
  the flat-colour render is `r6_exhaust_colored_side.png`.

Caution: the R6 primary-pipe reference gap remains. The grids and the coloured overlay
show where the common primaries diverge, but they do not by themselves supply a measured
2017 R6 primary centre-line.

**Reference resolution.** Use only the downloaded original image. The workbench rejects
anything below 1200x800 by default and never upscales; browser screenshots, chat
attachments and previews are not references. `docs/overlay_workbench.md` records the
workflow, camera model, provenance stamp and the reset gap. The R6 press originals are
3000x2000; the Upgarage 2023 BN6 originals are 1280x960 and pass; the KFM 820x550
header photos still fail. High-resolution R1 and 13S headers found by image search were
rejected as wrong variants. The high-resolution 2017-2020 Yamaha service manual
(`LIT-11616-30-60`, pages 5-9/5-10) has been obtained and is the accepted header/catalyst
shape reference; it has no labelled primary centre-line dimensions.
