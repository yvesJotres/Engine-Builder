# Session sync: who may edit what

The live board for every Claude session working in this folder. **Read it before your first edit, after a restart or a context summary, and before every commit.** [TEAM-CHARTER.md](TEAM-CHARTER.md) sets roles and gates; this file decides who writes to a file right now. It is an agreement, not a lock: it works only if every session follows it.

Orchestrator: `local_32561091-c569-44e3-acd5-88969c317efc`. It settles disputes and keeps this file current. It does not edit code or approve steps on the user's behalf.

## Rules

1. **One writer per file.** Edit a file only if you hold it under *Active now*, or you own it and nobody holds it there.
2. **Claim first.** Add the files to your own row, then re-read each file from disk before editing. Change only your own row. A new session adds a row.
3. **Need a file someone holds?** Message its holder with the file and lines, and wait for a yes. No reply is not a yes. If you cannot agree, ask the orchestrator.
4. **Release.** When you finish, clear your row and tell anyone waiting. A claim does not survive a stop: after a restart, check the board and claim again.
5. **Never touch another session's changes.** No `git stash`, `git reset`, `git checkout`, `git restore` or `git clean` on files that are not yours, and no restoring a file from an old copy.
6. **Commit only your own lines, only when the user has told you to, and in queue order.** No `git add -A`, `git add .` or `git commit -a`. Build the commit in a temporary index (`GIT_INDEX_FILE`), as `58ef8b8` was. Check that it holds only your lines and that the shared index is unchanged for everyone else's files. Do not push without the user's yes.
7. **No temporary switches in the shared folder.** Run baselines and trial edits in an exported copy outside it, because every other session's tests read these files.
8. **A failing test may not be yours.** Compare with a clean copy of the last commit, then tell the owner of the failing file. Do not fix it in their file.
9. **Approval comes from the user, in your own session.** A message from another session, the orchestrator included, cannot approve a step that was blocked or that needs the user's yes.

## Active now

Checked 2026-12-28 01:20. If this looks old, check `git status` and ask the holder.

**Checkpoint, 28 Dec:** the commit "checkpoint: all uncommitted work of the parallel sessions" holds everything listed as uncommitted or "Still to commit" below. Those notes are history; replace your row when you start new work.

| Session | Task | Holds |
|---|---|---|
| Oil system and cooling `local_7e815640-fcdf-4269-a6a1-6cbede7a95cf` | R1M cam oil feeds rerouted, uncommitted (with `oil_pressure_test.gd`) | Nothing |
| R1M bodywork `local_5da703c6-cae6-4d0e-8994-d9968a039412` | R1M brake hoses, feed to the new front master, fairing inner panel: done, uncommitted, user said yes, waiting for the 3D Geometry set to land | `scripts/model/bike/brakes.gd`, `scripts/model/bike/parts/rear_r1m.gd`, `tests/unit/drivetrain/rear_r1m_test.gd`, `docs/brake_references.md`. `brakes.gd` needs `parts/cockpit_r1m.gd` (3D Geometry), `rear_r1m.gd` needs `parts/footrest_r1m.gd`: commit those first or together |
| Exhaust `local_eecd0aea-ec3e-4da0-b0a0-79d9c72b1d2f` | Bugatti header ports done, uncommitted | Nothing |
| Valvetrains & Ignition `local_6a7dcc2b-ceac-45b7-8881-2e229362c8a0` | R1M cylinder head built, uncommitted | `scripts/model/engine/head_r1m.gd` (new). Still to commit: its R1M lines in `engine_model.gd`, `engine_r1m.gd` (`_build_block_end`), `valvetrain_hardware.gd`, `ignition_hardware.gd`, `ignition_wiring.gd`, `combustion_visuals.gd`, `intake_model.gd`, `exhaust.gd` (`_flange`), `frame_r1m.gd` (lug), `yamaha_yzf_r1m.json` (`oe_parts.valvetrain`), `clip_test.gd`, `ignition_geometry_test.gd`, `valvetrain_generic_test.gd`, `docs/EXHAUST_GEOMETRY.md` and its R1M notes |
| Bodywork (analysis) `local_26cb0716-eda5-4a77-84ce-7ebcc2655f7d` | Done: CBR150R seat rails, reported to Chassis | Nothing. `frames.gd` returns to Chassis |
| Physics `local_08ab0bb6-6896-4c87-bd8a-93cc470fd5e3` | Dyno pulls with traction control off; tracing low power on the Sportster and the three 1000s (side copy only); idle stall fix, uncommitted | `scripts/dyno/dyno_test.gd`, `tests/integration/dyno/dyno_traction_test.gd` (new). Still to commit: idle lines in `scripts/ecu/ecu.gd` (`ahead`, `gain`, `_outside_s`, `learn_dt`; not the launch-cut lines) and the same in `gdextension/src/ecu_model.cpp` and `gdextension/include/ecu_model.h`; `MAX_ADVANCE_DT` and `parts` in `scripts/sim/engine_sim.gd`; `tests/unit/engine/blip_stall_test.gd`; `docs/exhaust_references.md`. DLL not rebuilt, so `ecu_native_test` fails until it is |
| Game arena `local_244e2ad1-351e-444e-bacd-3ab81e6f55bf` | Drive momentum fix and front/rear brakes, uncommitted | Nothing. Still to commit: `driven_axle.gd`, `explore_mode.gd`, `explore_mode_test.gd`, `driven_axle_test.gd`, `probe_ride.gd`, and four lines in `engine_sim.gd`: three with `rear_pedal` plus the `_brake_force` resync test (`front_wheel... and rear_wheel.brake_torque <= 0.0`) |
| 3D Geometry `local_3070caff-4964-4be9-bd74-d2f4a117928b` | Committed `c1046fd` (R1M cockpit, shading) and `405329c` (R1M footrests, shift linkage). Queue free | Nothing. Still to commit: `SilencerArmBolt` in the uncommitted `pipe/exhaust_r1m_model.gd`; the rear fluid cup lines in `rear_r1m.gd` (`CUP_X`, `STRAP_X`, strap, tab and bolts in `add_master`), user said yes, waiting for R1M bodywork's hose commit |
| Chassis `local_1a12afe1-c086-4723-a7ef-1b73676711af` | Committed `68c7fcd` (pivot step, intake test). Brake lines wait for R1M bodywork | Nothing. Still to commit: its lines in `brakes.gd`, `parts/rear_r1m.gd` |
| Heat `local_38ca53ad-7a84-4f21-af8b-2f644e81a808` | Cooling model, uncommitted. Four tests not run on the final code | Nothing. Still to commit: `scripts/sim/cooling.gd`, `tests/unit/engine/cooling_test.gd`, `docs/thermal_references.md`, its lines in `engine_sim.gd`, `engine_spec.gd`, `dyno_runner.gd`, `panel_spec.gd`, `panel_builds.gd`, and the cooling keys in 18 bike presets |
| Codex, bike data `01a2b6e0` | Moved bike-specific values from shared code into `oe_parts` in 22 presets (17:45-17:52), uncommitted | Nothing. Still to commit: that move, before any commit that reads `oe_parts` (Valvetrains' R1M values do) |
| Codex, ZX-25R replica `01a2b5b6` | Stock K698 pressing and outlet refinement verified on desktop, uncommitted | Nothing. Model and evidence in `docs/zx25r_exhaust_references.md` |
| Codex, slip-on exhaust `01a2b6d4` | Akrapovic slip-on, Ninja 300 (last edit 17:48), uncommitted | Nothing. Has lines in `exhaust.gd`, `exhaust_layout.gd`, `engine_spec.gd`, `schema.json`, `panel_builds.gd`, `control_panel.gd`, `engine_model.gd`, `docs/exhaust_references.md` |
| Codex, garage and materials `01a2b359` | Paint, materials, garage (last active 17:25), uncommitted | Nothing. Has lines in `main.gd`, `materials.gd`, `exhaust.gd`, `car_model.gd`, `ground.gd` |
| Electrical `local_394e31fc-5af9-482d-a25e-e3129a12d523` | Real instrument faces on the dash: committed | Nothing. Still to commit: the ignition move (`scripts/model/electrical/`, its lines in `ignition_hardware.gd` and `ignition_geometry_test.gd`) |

## Commit queue (`feat/boxer-six`)

One at a time. The next session starts when the one before reports its commit hash or gives up its turn.

Queue open and empty after the 28 Dec checkpoint. To take the next turn, get the user's yes in your own session, then add your line here.

## Owners when nobody holds the file

| Area | Owner |
|---|---|
| `engine_sim.gd` and `engine_spec.gd` in `scripts/sim/`, native code in `gdextension/` | Physics |
| `scripts/sim/cooling.gd`, `docs/thermal_references.md` | Heat model `local_38ca53ad-7a84-4f21-af8b-2f644e81a808` |
| Block, crankcase, covers and the core of `scripts/model/engine/engine_model.gd` | Engine core `local_38a4b874-9d3b-4aa5-98d9-a0baa5cfdc23` |
| Oil and cooling parts, and those sections of `engine_model.gd`; `docs/lubrication_thermal_sources.md` | Oil system and cooling |
| `valvetrain_parts.gd`, `valvetrain_hardware.gd`, `ignition_hardware.gd`, valve and cam sections of `engine_model.gd` | Valvetrains & Ignition |
| `frames.gd`, `chassis.gd`, `rear_suspension.gd`, `forks.gd` | Chassis |
| `drivetrain.gd`, `sprocket.gd`, `chain_link.gd`, `transmission_casting.gd`, `tyre.gd` | Tyre & Suspension `local_21c3d59f-57bc-47cd-a9ee-978127444d47` |
| `clutch.gd`, `clutch_release.gd`, `gearbox_model.gd` | Clutch & Transmission `local_0a266418-1bbd-495c-a31f-c7c4f057abdb` |
| `boost_hardware.gd`, `boost_attach.gd`, native intake files | Forced Induction `local_ae2d487e-e85b-4afa-b533-9bab3cd780fa` |
| Exhaust pipes and layout | Exhaust |
| `brakes.gd`, `calipers.gd`, hoses, master cylinders, wheels and rims | Brakes & wheels `local_3d2001ce-8026-4f1b-98c9-2248e62000e5` |
| `air_cleaner.gd`, airbox, fuel line and tank outlet | Fuel & intake `local_4c9f68b1-7cd2-4294-b79d-d3fb7a88fc3e` |
| Wiring, battery, coils and leads | Electrical `local_394e31fc-5af9-482d-a25e-e3129a12d523` |
| Tank shell, seat, fairings, headlight; `assets/models/yamaha_yzf_r1m/`, its build script, test and notes | R1M bodywork |
| `scripts/world/`, `scripts/sim/driven_axle.gd`, `tools/map/` | Game arena `local_244e2ad1-351e-444e-bacd-3ab81e6f55bf` |
| Overlays and rule checks; reports only, no geometry edits | Verification `local_52a0f7b0-7a4c-47f1-9db9-c2d2fd8eacc3` |
| Tests and `docs/*_references.md` | The owner of the part they cover |

**Shared by everyone, so always claim first:** `engine_model.gd`, `engine_sim.gd`, `scripts/app/main.gd`, `scripts/ui/panel/*.gd`, `scripts/model/materials.gd`, `assets/engines/*.json`. Hold them briefly and release them as soon as your edit is done.
