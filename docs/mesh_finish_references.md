# Surface finish: smooth skins and broken edges

How `scripts/model/parts/mesh_finish.gd`, `soft_box.gd`, `soft_cylinder.gd` and `revolved_mesh.gd` finish a part. It applies to every
preset. Nothing here moves a part or makes it larger: edges are only cut inward.

| Item | Value | Status |
|---|---|---|
| Faces that count as one curved skin | up to 40 degrees apart, so a 45 degree edge cut stays a flat cut; 60 on wheel spokes; 70 on spring wire | Drawing rule, not a dimension |
| Edge break, boxes | 2 mm at most, 12 % of the thinnest side | ESTIMATE |
| Edge break, block, head and cam cover castings | as boxes: 2 mm | ESTIMATE |
| Edge break, timing case | 1 mm | ESTIMATE |
| Edge break, cylinder rims | 1 mm at most, 15 % of the radius or length | ESTIMATE |
| Edge break, turned parts | 1 mm at most, 15 % of the shorter neighbouring face; faces under 2 mm keep their corner | ESTIMATE |
| Cast radius on wheel spokes | 18 % of the spoke's thinner side | ESTIMATE |

The estimates have no source yet. A part with a measured chamfer or radius should be built with it, as the R1M castings are.

## Left sharp on purpose

Radiator and cooler fins, alternator windings, piston rings and their grooves, gear and sprocket teeth, tread cuts, brake disc holes and
rims, gaskets, sheet metal and fairing panel edges, bolt heads (flat sides), cylinder bores and valve seats.
