# 23 — Exhaust placement anchors (collector + muffler)

Task t_05f22338. Owner: physics. Status: implemented, gate green (8/8), default path byte-identical.

Yves ruling: *"I want to be able to place the collector, and the muffler myself, then the connection to the head
or inbetween will be procedural."* This doc is the MODEL half: the anchor schema, the procedural routing to the
anchors, the per-leg routing verdict, and how the gas-exchange/acoustic stack reads the result. The interactive
placement editor is the builder follow-on (t_3342ec92); it consumes the API in §7, it does not invent a second schema.

## 1. Coordinate frame and units

Anchors are **engine-local metres**, origin at the **crank centre**, axes parallel to the scene axes:
`+y` up, `+z` toward the front wheel, `+x` to the bike's right. The layout converts to scene units with
`ExhaustLayout.M = Units.M_TO_SCENE = 5` scene units / metre.

The dyno/test frame (identical to `tests/integration/dyno/dyno_regression_test.gd` and the sweep tool) is:
crank `(0, 2, 0)`, `Ground.Y = -2.0`, rear axle `(0, 3, -5.95)`. An anchor `position_m` is added to the crank
centre and scaled by `M`; it is **not** a scene-absolute coordinate.

## 2. Schema (`EngineSpec.exhaust_anchors`, registered in `scripts/presets/schema.json`)

```jsonc
"exhaust_anchors": {
  "collector": {
    "position_m": [x, y, z],        // required, metres engine-local
    "outlet_axis": [x, y, z],       // optional flow direction; default (0, 0, -1)
    "part": "stock"                 // optional; only "stock" exists for the collector
  },
  "muffler": {
    "position_m": [x, y, z],        // required
    "axis": [x, y, z],              // optional inlet->outlet flow direction; default (0, MUFFLER_RISE, -1) normalized
    "part": "stock" | "sport" | "short"   // optional can geometry; default = spec.muffler_style
  }
}
```

- **Absent / `{}` = today's automatic layout, byte-identical** (hard regression requirement, §5).
- Each anchor is independent: you may place the collector only, the muffler only, or both.
- `position_m` is the part's placement point (collector centre / muffler inlet). Omitted axis keeps the default
  direction; a supplied axis is normalized and used as the flow axis.
- **Part identity** picks the can geometry (scene units, illustrative aftermarket proportions — not OEM measurements):
  - `stock`: `MUFFLER_LEN = 3.8` (0.76 m), `MUFFLER_R = 0.55` (110 mm), overridden by `spec.muffler_length_mm` /
    `spec.muffler_diameter_mm` when nonzero (the per-bike ESTIMATE axes from t_09aa4923).
  - `sport`: length 3.0 (0.60 m), radius 0.46 (92 mm).
  - `short`: length 1.9 (0.38 m), radius 0.42 (84 mm).
  - An **unknown part is an error, not a silent substitution**: the error is recorded and stock dimensions are kept.

## 3. Routing (`ExhaustLayout.build`)

The existing spline-template routing solver is reused unchanged; anchors move the endpoints it routes to:

1. Primaries route head-port → **placed collector inlet** (the template's port-exit hook and merge shape are kept).
2. The 4-2-1 secondaries merge toward the placed collector; the anchored merge point is
   `(lerp(gx, collector.x, 0.5), collector.y + 0.1, collector.z + 0.6)` (scene units).
3. Collector **outlet axis** comes from the anchor (default rearward).
4. Collector outlet → catalyst → mid pipe → **placed muffler inlet**, muffler body along the anchor axis.

Anchors suppress **only the heuristics that conflict with a placed part** — e.g. the automatic lateral collector
shift (the tyre-clearance nudge) is guarded by `if not anchored_col`, so a placed collector is never nudged off its
anchor. Everything else (pipe radii, loss coefficients, hook shapes, catalyst dimensions) is unchanged.

**No teleport, no silent reroute.** The parts sit exactly where the anchor says. If a placement is geometrically
bad, the leg is *reported* (§4), not reshaped to hide the problem.

## 4. The routing verdict (`layout.anchor_report`)

```jsonc
{
  "ok": bool,                       // false if any leg fails or any anchor errored
  "errors": [String],               // parse/part errors (malformed anchor, unknown part)
  "legs": {
    "<pipe name>": {
      "bend":      { "ok": bool, "min_radius_m": float, "required_m": float },
      "ground":    { "ok": bool, "clearance_m": float },
      "rear_tyre": { "ok": bool, "penetration_m": float }
    }
  }
}
```

`anchor_report == {}` when no anchor was supplied (the automatic path carries no verdict).

### Bend gate — RELATIVE to the automatic design

The routing solver is a fixed spline template with **no bend constraint**; its junction hooks (port exit, primary
merge, catalyst exit, can inlet) and the short twin primaries bend at **0.26–1.3 × tube diameter** even in the
shipped automatic layout (measured across V4 + twin). An absolute manufacturing floor would therefore flag the
accepted design itself, and *no* placement could pass. The honest gate is a **regression constraint**:

> An anchored leg fails bend only if its tightest routed-span radius is smaller than the automatic leg's
> (0.1 % slack for float32 summation noise).

To make that comparison meaningful, `_bend_check` guards the **routed span between fittings**, not the fittings:

- **Junction hooks excluded** at *both* ends of every leg: samples within `BEND_JUNCTION_HOOK` arc-length of either
  end are skipped. Generalises `ExhaustClearance.PORT_STUB` (3 cm, primary start only) to both ends of all legs.
- **Straightness ceiling**: triplets whose circumradius exceeds `STRAIGHT_RADIUS_M` are treated as straight
  (filters float32 noise on nominally straight legs — a straight muffler otherwise reports a ~12 km circumradius).
- Bend radius is the circumradius of consecutive sample triplets, `R = abc / 4A`.

The reference layout is built once per anchored build by `spec.duplicate()` with `exhaust_anchors = {}` and a
recursive `build` (depth exactly one — the reference has empty anchors). `EngineSpec` is a `Resource`, so
`duplicate()` is available; the duplicate is shallow but `build` only reads it.

### Ground and rear-tyre gates — ABSOLUTE

- `ground`: every sample must stay above `Ground.Y` (clearance > 0). A collector placed under the floor fails.
- `rear_tyre`: no sample may penetrate the rear-tyre disc envelope (penetration ≤ 0). The disc model is the same
  one `ExhaustClearance.check` uses (`_discs`), so the layout verdict and the scene-node clearance check agree.

### ESTIMATE constants (derivation + tolerance)

| constant | value | basis |
|---|---|---|
| `MIN_BEND_CLR_FACTOR` | 1.5 × tube **diameter** | **ESTIMATE / advisory only.** Mandrel-bent thin-wall exhaust tube is routinely bent at 1D CLR (burnsstainless.com bend guidance); 1.5D keeps outer-wall thinning and kink risk conservative on the tight side of a hand-routed spline. Reported as manufacturing context; it is **not** the pass/fail gate (the relative gate is). Tolerance: practice range 1–2D. |
| `BEND_JUNCTION_HOOK` | 0.60 scene = 6 cm | **ESTIMATE.** Measured hook extents on the V4 + twin templates: port-exit <3 cm, primary merge ~5 cm, mid-pipe cat-exit 2.3 cm, can-inlet 5.1 cm. 6 cm covers the largest observed hook with margin. Tolerance: ±1 cm. |
| `STRAIGHT_RADIUS_M` | 50 m | **ESTIMATE.** Gives <0.6 mm sagitta over a 0.5 m chord (<1° deviation) — straight for manufacturing purposes. Filters float32 noise. |

No fudge factors enter the geometry: these constants only classify/report bends, they never reshape a pipe.

## 5. Byte-identity guarantee (the hard regression requirement)

Two mechanisms keep the anchor-free path bit-for-bit unchanged:

1. **"Anchored" means validly placed, not "an anchor dict was supplied."** The flags derive from successful
   `_anchor_position` parsing (`col_pos != null`), not from dict-nonempty. A malformed anchor therefore keeps
   *every* automatic heuristic — including the float64 merge arithmetic and the lateral shift — and stays
   byte-identical. (Reading the flags off dict-nonempty let a broken anchor suppress the lateral shift and switch
   the merge to float32, a 1-ULP drift; fixed.)
2. The report gate keys off dict-nonempty separately, so a **supplied-but-malformed** anchor still owes its errors
   in `anchor_report` while keeping automatic geometry.

**Proof:** `tools/diagnostics/exhaust_layout_dump.gd` fingerprints all 25 shipped presets (per-pipe points/radii at
`%.17f`, SHA-256). Pre-edit baseline vs post-edit dump: **identical, 0 diffs**, re-verified after every refinement.
Fixture: `tests/unit/exhaust/fixtures/default_layout_hashes.json`. The unit gate re-checks this every run, plus a
malformed-anchor build against the anchor-free build (byte-identical).

## 6. Physics consumption + parity

- **Gas exchange / acoustics:** the routed `layout.pipes` (lengths, merge points, radii, losses) feed the existing
  1D solver (`ExhaustGas`) and the quasi-steady `Backpressure` model unchanged — one solver, two outputs. Anchors
  change the geometry the solver reads; they add no parallel maths.
- **GD/native parity:** the native twin consumes `layout.to_native_dict()` — the same pipe list. **No C++ change**
  was needed; parity is structural. The unit gate runs 900 steps on the anchored V4 (4-cyl) and twin (2-cyl):
  11026 samples each, `tail_volume_flow` / `port_pressure` / `take_flow` all within rel 1e-5 / abs 1e-6.

## 7. API for the placement editor (builder t_3342ec92)

Consume, do not fork:

- Write placements into `EngineSpec.exhaust_anchors` (the §2 schema) and persist into the preset JSON.
- Re-route preview: `ExhaustLayout.build(spec, ports, crank, ground_y, axle, port_directions, rear_axle_span, car)`
  returns a fresh layout on every move; draw `layout.pipes`. No restart needed to re-route.
- Impossible-placement feedback: read `layout.anchor_report` — `ok`, `errors[]`, and per-leg `legs[name][check]`.
  Show the failed leg + check; do not silently fix.
- Restore-default: set `exhaust_anchors = {}` → byte-identical automatic layout (§5).
- Round-trip: place → save → reload must reproduce geometry; the fixture serializer (`%.17f` + SHA-256) is the
  identity oracle.

## 8. Validation sweep (scope item 4)

`tools/diagnostics/exhaust_anchor_sweep.gd` → `reports/exhaust_anchors/sweep.{json,md}`. Gate dyno protocol
(dt = 1/2400, 16 held revs/point, wheel hp = crank hp × DRIVE_EFFICIENCY, fresh sim per curve). Four placements
(auto / sane / extreme / long_high) × V4 (4-2-1 test bed, 10 rpm points, no measured sheet) + CBR250RR MC14 twin
(52 reference points). Backpressure = `Backpressure.mean_gauge_pa` at mdot 0.05 kg/s, T 900 K.

| preset | placement | length m | backpressure Pa | report ok | top-rpm Δhp vs auto |
|---|---|---|---|---|---|
| V4 | auto | 3.441 | 1778 | true | — |
| V4 | sane | 3.644 | 1824 | true | −0.07 |
| V4 | extreme | 6.196 | 2931 | **false** (8 ground legs + mid-pipe bend/ground) | −1.73 |
| V4 | long_high | 3.917 | 2133 (+20.0 %) | true | −0.52 |
| twin | auto | 1.953 | 6346 | true | — |
| twin | sane | 2.277 | 7299 | true | −0.02 |
| twin | extreme | 4.268 | 14048 | **false** (4 ground legs + mid-pipe bend/ground) | −0.14 |
| twin | long_high | 2.484 | 8317 (+31.0 %) | true | −0.02 (max −0.065 @ 12177) |

**Directional verdict (not fitted):** a deliberately long, high route measurably raises backpressure on both bikes
(+20 % V4, +31 % twin) and produces a negative power effect that grows with rpm. The effect is larger on the V4
test bed (−0.52 hp top, −1.73 hp extreme) and small on the 250 cc twin (−0.02 hp top, −0.065 hp max) — consistent
with its smaller displacement/exhaust flow; it is a real negative, not zero (coupling present). The extreme
placement fails named legs on both bikes and the parts stay at the anchor (no teleport). Sane placements route
clean (`ok = true`) with negligible power change, as expected for placements close to the automatic design.

## 9. Known pre-existing conflict (NOT introduced by this card)

`tests/unit/model/pipe/exhaust_report_test.gd` fails on `honda_cbr1000rrr_sp`: canister 86.6 mm outside its 90–130 mm
sanity band. The 86.6 mm is t_09aa4923's factory-derived G3 ESTIMATE (system volume 0.62 × stock → diameter × √0.62,
±5 mm), already reflected in the committed `docs/EXHAUST_GEOMETRY.md`; the test's 90 mm floor predates that
calibration (last test commit c76d61f). This is a stale-band-vs-derived-data conflict, independent of anchors
(byte-identity proves the geometry is unchanged). **Not fudged here** — raising the diameter to 90 to green the test
would violate physics-over-fudge. Flagged to @steve to name the owner: widen the muffler band floor to ~80 mm
(covers 86.6 ± 5) or re-derive. 11/12 serial exhaust suites green; this one pre-existing failure reported honestly.

## 10. Sources

- Mandrel bend CLR practice: burnsstainless.com bend guidance (1D CLR routine; 1.5D conservative ESTIMATE).
- Circumradius `R = abc / 4A`: standard triangle circumradius from side lengths and area.
- Darcy–Weisbach + Borda–Carnot loss model: `scripts/exhaust/backpressure.gd` (existing, geometry-driven).
- Tyre disc envelope: `scripts/model/pipe/exhaust_clearance.gd` `_discs` (existing).
- Dyno protocol: `tests/integration/dyno/dyno_regression_test.gd`.
- Per-bike can ESTIMATE axes: t_09aa4923 (`docs/engine_physics` calibration, preset rev 2).
