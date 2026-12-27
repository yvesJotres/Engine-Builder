# Dyno garage references

| Part | Sourced values | Reference and scope |
|---|---|---|
| Steel garage shell | 20 × 20 ft footprint and 10 ft eaves. Two 8 × 7 ft front doors and one 9 × 8 ft side door. | [Engineered Metal Buildings 20×20×10 Vertical Roof Steel Garage](https://www.engineeredmetalbuildings.com/shop/20x20x10-vertical-roof-metal-garage/). The [exterior photo](reference_images/garage/emb-garage-reference.jpg) supports a pitched roof, roll-up closures, horizontal siding and dark lower cladding. |
| Roof pitch | 3:12, a published option for this building type. Derived rise is 2.5 ft over the 10 ft half span. | [Keen’s standard metal garage roof](https://keensbuildings.com/metal-garages/24x20x10-metal-garage/). This is an authored choice for the simulated bay. The pitch of the photographed EMB building remains unverified. |
| LED wrap | 120.4 × 14.0 × 6.6 cm enclosure. | [Lithonia FMLWL 48 specification, pages 1–2](https://s1.img-b.com/lightingdirect.com/mediabase/specifications/lithonia_lighting/1866436/lithonia-lighting-fmlwl-lnk-48-alo4-8sww2-specification-sheet.pdf#page=2). The product drawing supports the long diffuser and flush mount. |
| Workbench | 72 × 23 × 40 in at the pictured configuration. | [Husky HTC1000004](https://www.homedepot.com/p/306659735). The [dimensioned image](reference_images/garage/bench-reference.jpg) supports the wood top, four steel legs, apron and side stretchers. |
| Tool cabinet | 42 × 22 in body, 41¼ in total height and 5 in casters. | [U.S. General Series 3 58723](https://www.harborfreight.com/tool-storage-organization/u-s-general-tool-storage/roller-cabinets/42-in-x-22-in-roll-cab-series-3-red-58723.html). The [three-quarter photo](reference_images/garage/tool-cabinet-reference.jpg) supports the red case, two full-width drawers and split lower banks. |

**ESTIMATE**. Door and fixture placement, fine trim and the simplified furniture proportions are artistic approximations. The garage is an original interior using those footprint and part anchors. The reference photograph does not establish the actual interior lining, wall thickness, framing or electrical runs. Those construction details are unverified. The walk door, window, tracks, fasteners and cabinet side handle are currently unbuilt.

The workshop HDR from [Poly Haven](https://polyhaven.com/a/workshop) supplies fallback reflections under CC0. The camera sees rendered walls, fixtures and furniture. Forward+ High adds a mirrored floor viewport, screen-space reflections, fog and dust. Low and OpenGL use the same room geometry and simpler reflections. Street mode hides the garage and clears its camera bounds.

Capture the bay with `godot --path . -s tools/diagnostics/garage_preview.gd -- <absolute-output-prefix> honda_cbr1000rrr_sp room`. The optional room argument adds wide, front and overhead views.

## Dyno platform, drums and fan

| Geometry | Previous | Current reference and fit |
|---|---|---|
| Pit deck | Cutouts in the concrete floor | **SOURCED** 2,085 mm pit cover width, 1,372.5 mm cover length, 54 mm end guard height and 460–470 mm frame depth from the [Dynojet DynoWare RT pre-installation guide, pp. 16–17](https://www.dynojet.com/amfile/file/download/file/211/category/262/#page=20). See the [dimensioned drawing](reference_images/garage/dyno/dyno-21.png). |
| Drums | 50 mm diameter × 50 mm wide at the game's scene scale | **SOURCED** 457.2 mm diameter × 508 mm wide from the same manual, p. 16. The visible crowns are at floor height, on the front and rear wheel centerlines. |
| Cooling fan | 90 × 90 × 12 mm box and two crossed bars at the game's scene scale | **SOURCED** 764.5 × 736.6 × 236.2 mm overall width, height and depth, and nominal 609.6 mm swept diameter from the [XPOWER FD-650DC sheet](https://fergusonprod.a.bigcontent.io/v1/static/9055068_6944885_specification). The [front and side photographs](reference_images/garage/dyno/fan-1.png) and [detail photographs](reference_images/garage/dyno/fan-2.png) show the three blades, round shroud, concentric guards, stand and transport wheels. |

The game's front roller duplicates the rear drum geometry. The referenced 200iP/250iP uses a front wheel carriage. The game deck extends the reference cover length by the rendered wheelbase so both drum openings fit. Both drums use road speed to animate their surfaces. The fan sits just beyond the front deck edge and blows toward the motorcycle.

**ESTIMATE**. The dual-drum deck layout, plate thickness, 8 mm slot gaps and fan placement are game geometry. The 656 mm fan shroud diameter and stand proportions come from the product photos scaled to the published envelope. Blade pitch, guard wire diameter and stand tubing are simplified. The photos do not establish manufacturing tolerances. The under-deck drive and bearings, deck vents and anchoring, and the fan's controls and wiring remain unbuilt.

Desktop checks used the CBR1000RR-R SP in front, side, overhead and rear three-quarter views, plus a fan view with translucent guards. Product photo overlays registered the front view at the hub using the published fan width and the side view using the published height. The shroud and pivot align within the limits of those photos. The simplified stand differs around the lower bends and wheel mounts. The Dynojet drawing was used for its dimensioned cover and drum features. A full assembly overlay would compare different layouts.

The geometry probe measured 8 mm between the drum envelope and each slot edge, 12.8 mm from drum bottom to pit floor, and a 299.4 mm blade sweep radius within the 328 mm shroud radius. Blade tips and guard clearance were checked over the full rotation envelope. The headless dyno load test passed.
