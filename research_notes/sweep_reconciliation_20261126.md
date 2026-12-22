# Sweep reconciliation, 2026-11-26 (card t_26f86c66, clone of t_0bf4e18f)

Owner of this report: `@qa` (reports only; fixes nothing). Rulings on every row below belong to `@steve`.

## 1. What was run

```
cd "D:/Projects/Engine Builder" && cmd.exe /c run_test.bat --all
```

- HEAD: `145cec2` "audio: build cache-miss AudioStreamWAV off the main thread (t_34481bf0)", branch `feat/pipe-solver-engine-geometry`
- Tree: dirty. Uncommitted at sweep time: `scripts/ui/hud.gd`, `scripts/tutorial/tutorial.gd`,
  `tests/visual/ui/state_guidance_layout_test.gd` (all three pass), plus new untracked
  `tests/integration/game/tutorial_touch_copy_test.gd` (passes). Nothing else under `scripts/` is modified.
- Wall clock 14:18:29 to 14:31:56 (807 s), uncapped: every script that was selected ran to completion.
  Slowest test `integration/dyno/batch_dyno_test.gd` at 385.8 s.
- Per-test logs: `C:/Users/Yves Caesario/AppData/Roaming/Godot/app_userdata/Engine Builder/test_logs/20261126-141831-p45148/`
- Command log: `C:\Users\Yves Caesario\AppData\Local\hermes\profiles\qa\cache\scratch\sweep_full.log`

Pasted summary from the run:

```
RESULT: 14 of 295 failed
...
GATE: FAILED
```

Counts: 295 scripts started, 281 ok, 14 FAIL, 0 TIMEOUT. The 295 is 290 `*_test.gd` scripts plus 5
hand-run scripts the runner also picks up (`integration/dyno/dyno_bugatti.gd`, `integration/dyno/dyno_cbr250rr.gd`,
`unit/ecu/ir_check.gd`, `unit/ecu/spark_check.gd`, `unit/test_engine.gd`).

Scope note (not a failure): `tests/test_runner.gd:32` scans only `tests/unit`, `tests/integration`, `tests/visual/ui`,
so the four `tests/visual/render/*_test.gd` (including `audio_gate_test.gd`) are outside the full sweep by design.
That is test infra (`@builder`); `@steve` may want a card if the audio gate should be swept.

## 2. The 14 reds, mapped

No red is WIP-tainted: every failing test file and every source file under test is committed at `145cec2`.
The four dirty files above are UI/tutorial and all pass.

| # | Test | Quoted reason (from its log) | Cause (proven where stated) | Seat | Proposed fix |
|---|---|---|---|---|---|
| 1 | `unit/drivetrain/clip_test.gd` | `FAIL new clip 15 mm: Engine/OilPan inside Exhaust/Pipe_secondary2 (36 vertices)` (13 more pairs, 2 to 13 mm) | The CBR1000RR-R's exhaust pipes intersect the engine's `OilPan` at 14 pairs not present in `tests/fixtures/clip_baseline.json`; the test is a ratchet (`clip_test.gd:5-9`), so these appeared after the 2026-11-21 baseline `91837d5`. Pipes: `scripts/model/pipe/exhaust.gd`; pan: `scripts/model/engine/engine_model.gd:474` | builder | Re-route the secondary/primary pipes clear of the pan, then regenerate the baseline **only after** the clips are gone |
| 2 | `unit/drivetrain/drive_test.gd` | `FAIL the rear sprocket is much larger than the front (0.76 vs 0.31)` | Assertion `rear_r > front_r * 2.5` at `drive_test.gd:33` compares **pitch radii**, which are `P / (2 sin(pi/N))` (`drivetrain.gd:177`) and sublinear in teeth. For the Fireblade's `final_drive` 2.500 (`assets/engines/honda_cbr1000rrr_sp.json:65`) the tooth pair is searched to that ratio (`drivetrain.gd:338-348`), and the maximum pitch-radius ratio over any such pair is 2.4940 (24T/60T), 2.4865 at 16T/40T. The check cannot pass at any tooth count | builder (owns `tests/unit/drivetrain` over `scripts/model/bike/drivetrain.gd`) | Fix the assertion, not the model: compare teeth counts (or `final_drive`) and keep a separate sanity bound on pitch radius |
| 3 | `unit/drivetrain/gearbox_case_fit_test.gd` | `FAIL ducati_panigale_v4: /root/@Node3D@888/Pipe_primary1 passes through the gearbox case (25 triangles)` (4 pipes, `RESULT: FAIL (20 presets)`) | Panigale primary pipe routing intersects the gearbox case mesh; geometry, not a number | builder | Move the primary pipes at the Panigale's V angle clear of the case |
| 4 | `unit/engine/bike_normal_test.gd` | `honda_cbr250rr_mc14: torque peak is where the manual puts it \| 5888 rpm vs 10500 \| ... \| MANUAL \| FAIL`; also `idle is steady 1505 to 1983 rpm (32% wide)`, `peak power 38.0 hp ... vs 44.4`, `clutch upshift recovers 1.71 s` | Engine accuracy against measured references: idle stability, torque-peak rpm, peak power, upshift recovery all off | physics | Parked with the accuracy wall (same wall as the Fireblade calibration); no fix card without new measured data or a gate ruling |
| 5 | `unit/engine/engine_cover_view_test.gd` | `SCRIPT ERROR: Assertion failed.` at `_init (res://tests/unit/engine/engine_cover_view_test.gd:25)` | Bare assert `model._covers.size() == 1 + 4 * spec.cylinders` (`engine_cover_view_test.gd:25`). `_covers` now also receives alternator cover, oil pan, 12 sump ribs, barrel, base gasket, head, gaskets, rocker covers (`engine_model.gd:271,279,307,481,486,573,577,580,583,586,797,815,818,826`), so the old count formula can never hold | builder | Either replace the count with the intended invariant or count the parts the test actually means; the bare `assert` also hides the values, so give it a message |
| 6 | `unit/engine/mc51_oil_parts_test.gd` | `SCRIPT ERROR: Assertion failed.` at `check_preset (res://tests/unit/engine/mc51_oil_parts_test.gd:49)`, three times (one per preset) | Bare assert `absf(pan_bounds.end.y - case_bounds.position.y) < 0.00001`: the `OilPan` top and the `CrankcaseCover` bottom no longer meet. Pan top is `_crank_y - case_radius` (`engine_model.gd:474`), the case is built from `_make_case_shell(...)` at `engine_model.gd:270-271` with the rounded `_case_profile` (`engine_model.gd:458-465`, last touched `61c175c`). Which side moved is not isolated | builder | Bisect the two sites above and re-seat the pan on the case's real bottom; add a message to the assert |
| 7 | `unit/engine/two_stroke_idle_test.gd` | `FAIL yamaha_rd350 holds its idle inside 1105..1495 for the whole hold (range 1598..8905)`; `FAIL yamaha_rd350 settles on its idle_target_rpm (1853, want 1105..1495)` | Two-stroke idle control diverges over the hold; numerics | physics | Parked with the accuracy wall |
| 8 | `unit/model/materials_test.gd` | `FAIL bike modules still carry their own colours: drivetrain.gd, gearbox_model.gd` (`RESULT: 1 of 73 failed`) | Colour literals survive in the bike modules: `drivetrain.gd:309` `BikeMaterials.make(Color(0.12, 0.13, 0.15), 0.35)`; `gearbox_model.gd:173`, `:212`, `:259` | builder | Move those literals onto `scripts/model/materials.gd` names |
| 9 | `unit/model/pipe/exhaust_clearance_test.gd` | `FAIL honda_cbr250rr: the exhaust clears the bike, worst is muffler -> AxleRear 14 mm` (same for `_2020` and `_sp_qs`) | Muffler sits too close to the rear axle capsule on all three CBR250RR presets; 7-pipe models fail, 11-pipe models pass | builder | Move the canister/tailpipe clear of the rear axle |
| 10 | `unit/sim/clutch_margin_test.gd` | `SCRIPT ERROR: Parse Error: Cannot find member "CLUTCH_SAFETY_FACTOR" in base "EngineSim".` | The test (`clutch_margin_test.gd:32-33`) still multiplies by a constant the sim no longer has: `engine_sim.gd:47` defines only `CLUTCH_NM_PER_CC`, and `clutch_capacity()` (`engine_sim.gd:1248`) takes `maxf(CLUTCH_MU*CLUTCH_SPRING_N*CLUTCH_MEAN_R*CLUTCH_FACES, displacement_cc * CLUTCH_NM_PER_CC)`. The test cannot run at all | physics | Decide the intended capacity law, then update the test to the current API (this is a test-side fix; the engine code parses clean) |
| 11 | `unit/sim/golden_trace_test.gd` | `FAIL honda_cbr150r row 0 field torque: -38.844532485 vs 17.788641417` (rpm, fuel, intake_pa and later rows diverge too) | Golden fixture `tests/fixtures/sim_golden_trace.json` was last regenerated 2026-11-12 (`d2cd57a`); `scripts/sim/engine_sim.gd` has moved since (last `271c83d`, 2026-11-22). The GDScript trace no longer matches the fixture, and the torque sign at closed throttle is the clearest break | physics | Decide whether the new trace is correct, then regenerate the fixture with `tools/diagnostics/sim_golden_trace.gd` in the same card that justifies the change. Never regenerate to make the gate green |
| 12 | `integration/dyno/dyno_cbr250rr.gd` | `FAIL power at 12,500 rpm is within 3% of 28 kW (27.08 kW)` | Calibration against the measured CBR250RR curve, 3.3% low at the top end | physics | Parked (accuracy wall) |
| 13 | `integration/dyno/dyno_regression_test.gd` | `FAIL honda_cbr250rr_2020: mean \|error\| 13.4% within 5%`, `worst point +52.3%`; `kawasaki_ninja_300` mean 12.2%, worst +68.5%; `honda_cbr1000rrr_sp` mean 22.1%, worst +49.2%; `yamaha_yzf_r1m` mean 23.2%, worst -36.1% | Dyno regression across four presets; same accuracy wall as the parked Fireblade calibration | physics | Parked |
| 14 | `integration/game/gear_clash_audio_test.gd` | `FAIL the clash stream exists`, `FAIL the clash is played once on the press`, `FAIL the engagement click is heard (plays: 0)` | **New red.** This test passed in the 2026-11-24 11:10 sweep. `scripts/app/gear_event_audio.gd:62-80` now returns `null` on a cache miss and defers the build to `WorkerThreadPool` ("the caller must tolerate a dropped voice on the very first occurrence"), landed in `145cec2` 2026-11-25 00:13. So the first clash/click of a session is silently dropped | builder (`scripts/app/gear_event_audio.gd`); the audio character itself is `@physics`'s gate | Either pre-build the streams so the first press is audible, or get a ruling that dropping the first voice is intended and change the test with it. Do not leave the two disagreeing |

Seat totals: builder 8 (1, 2, 3, 5, 6, 8, 9, 14), physics 6 (4, 7, 10, 11, 12, 13).
Parked accuracy wall: 4, 7, 12, 13. Broken-as-written tests: 10 (parse error), 2 (impossible inequality), 5 and 6 (bare asserts).
Regression since the 2026-11-24 sweep: 14 only.

## 3. Delta against the 2026-11-24 11:10 sweep (`20261124-111035-p167232`)

- `unit/drivetrain/swingarm_test.gd`: PASS now (`ok 0.9s`), as ruled by `@steve` and fixed in `e1fb5c5`. Not counted.
- `integration/game/gear_clash_audio_test.gd`: PASS then, FAIL now. Cause and owner above (row 14).
- Every other red is unchanged, same assertion text as 2026-11-24.

## 4. Repeat of the 2026-11-24 cap

That run started 295 scripts inside a 570 s cap and never started 6; this run started all 295 and finished in 807 s.
The suite now needs the full uncapped window: `batch_dyno_test.gd` alone is 385.8 s.
