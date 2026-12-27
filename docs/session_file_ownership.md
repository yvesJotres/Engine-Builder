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

Checked 2026-12-27 15:36. If this looks old, check `git status` and ask the holder.

| Session | Task | Holds |
|---|---|---|
| Oil system and cooling `local_7e815640-fcdf-4269-a6a1-6cbede7a95cf` | Committed `dbd8212` | Nothing |
| R1M bodywork `local_5da703c6-cae6-4d0e-8994-d9968a039412` | Separating the R1M brake hoses | `scripts/model/bike/brakes.gd`, `scripts/model/bike/parts/rear_r1m.gd` |
| Exhaust `local_eecd0aea-ec3e-4da0-b0a0-79d9c72b1d2f` | Bugatti header ports done, uncommitted | Nothing |
| Valvetrains & Ignition `local_6a7dcc2b-ceac-45b7-8881-2e229362c8a0` | R1M cylinder head | `scripts/model/engine/head_r1m.gd` (new), `scripts/model/engine/valvetrain_hardware.gd`, `scripts/model/engine/engine_model.gd`, `scripts/model/engine/engine_r1m.gd`, `ignition_hardware.gd`, `ignition_wiring.gd`, `combustion_visuals.gd`, `intake_model.gd` |
| Bodywork (analysis) `local_26cb0716-eda5-4a77-84ce-7ebcc2655f7d` | Done: CBR150R seat rails, reported to Chassis | Nothing. `frames.gd` returns to Chassis |
| Physics `local_08ab0bb6-6896-4c87-bd8a-93cc470fd5e3` | ZX-25R SE stall | `scripts/sim/engine_sim.gd`, `assets/engines/kawasaki_zx25r_se.json`, `scripts/ecu/ecu.gd` and its native twin in `gdextension/` |
| 3D Geometry `local_3070caff-4964-4be9-bd74-d2f4a117928b` | Shading and sharp edges, all parts | `scripts/model/parts/revolved_mesh.gd` and a new helper beside it, `side_cover.gd`, `gearbox_model.gd`, `scripts/model/bike/parts/meshes.gd`. Chassis said yes, shading only: `chassis.gd`, `swingarm.gd`, `rear_suspension.gd`. `scripts/app/main.gd`. Mesh commit lines only: `part_appearance.gd`, `car_model.gd`, `forks.gd`, `rim.gd`, `tyre.gd`, `belt.gd`, `chain_link.gd`, `sprocket.gd`, `front_r1m.gd`, `footrest_r1m.gd`, `transmission_casting.gd`, `reciprocating_parts.gd`. After Valvetrains releases them: `engine_model.gd`, `engine_r1m.gd` |
| Chassis `local_1a12afe1-c086-4723-a7ef-1b73676711af` | Committed `68c7fcd` (pivot step, intake test). Brake lines wait for R1M bodywork | Nothing. Still to commit: its lines in `brakes.gd`, `parts/rear_r1m.gd` |

## Commit queue (`feat/boxer-six`)

One at a time. The next session starts when the one before reports its commit hash or gives up its turn.

Queue open. To take the next turn, get the user's yes in your own session, then add your line here.

- Chassis: done for now (`68c7fcd`). Its brake lines in `brakes.gd` and `rear_r1m.gd` join the queue again when R1M bodywork releases those files.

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
