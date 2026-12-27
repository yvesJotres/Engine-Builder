# High-resolution overlay workbench

`tools/diagnostics/overlay_fit_tool.py` is the camera-fit and point-pick workbench for the 3D geometry
workflow. It reads the declared original photograph, solves the camera from 3D-2D pairs, and projects the
model's own centre-lines back onto the full-resolution image.

## Reference rule

The tool refuses an image smaller than **1200 x 800** unless `--allow-low-res` is passed explicitly. An
allowed low-resolution pass is stamped `UNVERIFIED` on the overlay and in the report; it is a method test,
not a measured overlay. The tool never upscales an image. Every output records the source path, pixel size,
SHA-256 and source URL.

Do not use a browser screenshot, a thumbnail, a normalized chat attachment or an upscaled preview as a
reference. The 2017 press originals in `docs/reference_images/exhaust/yamaha_yzf_r6/yamaha_press/` are
3000 x 2000. The Upgarage 2023 BN6 assembly photos are full-size originals at 1280 x 960 and now pass the
lowered gate; they are the highest-resolution **correct BN6** photographs found so far. The KFM BN6 header
photos are 820 x 550 and remain rejected. Two high-resolution header images found by image search were
deliberately rejected after variant checking: a 2048 x 1536 Baboon image that is a **1998-1999 R1 4XV** header,
and a 2048 x 1536 Bike Part Out header that is a **2008-2016 13S-14610** part. Neither is the 2017 BN6.
The high-resolution 2017-2020 service manual (Yamaha LIT-11616-30-60) is now at
`docs/reference_images/exhaust/yamaha_yzf_r6/manuals/17-20_R6_SERVICE_MANUAL.pdf`; pages 5-9 and 5-10
(rendered at 300 dpi) are the accepted header/catalyst reference. They show arrangement and shape but carry
no labelled primary centre-line dimensions.

## Workflow

1. Put the original image on disk and give its source URL.
2. Export a model reference file with named 3D points and centre-lines. For the R6 exhaust:
   `godot --headless --path . -s tools/diagnostics/export_r6_reference_model.gd`.
3. Pick the image positions of at least six 3D points whose model positions are independent of the
   feature being checked. The reference file has port centres, can centres, the can rear outlet, box
   points, the two locating dampers, lambda bosses, hangers and both axle centres.
4. Click the points in `pick`; then `fit`. Per-point residuals identify a wrong pair; the point list can
   be corrected and the camera re-solved.
5. Treat the fitted overlay as the check, not the colour render by itself.

Commands:

```powershell
python tools/diagnostics/overlay_fit_tool.py pick `
  --image docs/reference_images/exhaust/yamaha_yzf_r6/yamaha_press/R6_2017_04.jpg `
  --model tools/diagnostics/out/r6_reference_model.json `
  --correspondences tools/diagnostics/out/r6_04_pairs.json

python tools/diagnostics/overlay_fit_tool.py fit `
  --image docs/reference_images/exhaust/yamaha_yzf_r6/yamaha_press/R6_2017_04.jpg `
  --model tools/diagnostics/out/r6_reference_model.json `
  --correspondences tools/diagnostics/out/r6_04_pairs.json `
  --out docs/reference_images/exhaust/yamaha_yzf_r6/checks/r6_04_fit.png `
  --source-url "https://www.asphaltandrubber.com/bikes/2017-yamaha-yzf-r6-photos/"
```

Picker controls: left click assigns the selected 3D point, wheel zooms, right-drag pans, Ctrl+S saves the
pairs, and the solve button writes the full-resolution overlay and a JSON report.

## Camera model and limits

The fit solves a pinhole camera with one radial term (principal point at image centre, square pixels) by
default. A normalised DLT seed is followed by a robust nonlinear refinement; a multi-focal EPNP seed is used
as a fallback. It needs at least six pairs and is weakest when the 3D points are nearly coplanar or nearly
collinear; those conditions are warned about in the report. Pass `--projection orthographic` for an
axonometric/isometric service drawing; it fits an affine+orthographic camera and is the appropriate projection
for the Yamaha service-manual illustrations. This is not a photogrammetric bundle adjustment: the image itself
must be an original, and the 3D coordinates must be separately measured.

A self-test with a known synthetic 3000 x 2000 camera recovered the focal length and produced 0.000 px
residuals.

The 300 dpi service-manual page 5-10 was also fitted in orthographic mode from the four port centres and the
two catalyst-box inlets (RMS 14.8 px). The drawing is an exploded axonometric, not a dimensioned engineering
view: the model's common primary centre-lines do not follow the drawn header pipes. That overlay is a work
reference for rebuilding the primaries, not a final match.
