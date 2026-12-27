# Session file ownership

Updated 2026-12-23. Each session edits only the files it owns. To touch a file another session owns, message that session first. Entries marked **to start** have no session yet. Entries marked **unconfirmed** come from messages between sessions, not from the session itself, and each owner should confirm them.

Plan: each session works in its own git worktree and branch, then merges. Until that is in place, this list is the only guard against overlap in the shared checkout.

## Sessions

| Session | Owns |
|---|---|
| Engine core (**to start**) | Block, crankcase, covers and the core of `scripts/model/engine/engine_model.gd`. Until it starts, the valvetrain and oil-cooling sessions keep their sections of that file. |
| Valvetrains & Ignition (`local_6a7dcc2b-ceac-45b7-8881-2e229362c8a0`) | `scripts/model/engine/valvetrain_parts.gd`, `scripts/model/engine/valvetrain_hardware.gd`, the valve and cam sections of `engine_model.gd` (**unconfirmed**), valve seat flow data in `assets/engines/*.json` (**unconfirmed**), `scripts/model/engine/ignition_hardware.gd` (moved from the main session) |
| Oil system and cooling (`local_7e815640-fcdf-4269-a6a1-6cbede7a95cf`) | New oil and cooling parts, the oil pan and cooling sections of `engine_model.gd`, `docs/lubrication_thermal_sources.md` |
| Clutch & Transmission (`local_0a266418-1bbd-495c-a31f-c7c4f057abdb`) | `scripts/model/bike/clutch.gd`, `scripts/model/bike/clutch_release.gd` (**unconfirmed**), the clutch cable routes (**unconfirmed**) |
| Tyre & Suspension (`local_21c3d59f-57bc-47cd-a9ee-978127444d47`) | Physics work. Chain and sprocket: `scripts/model/bike/drivetrain.gd`, `sprocket.gd`, `chain_link.gd`, `transmission_casting.gd`, and the outer face of `chassis.gd` (**unconfirmed**, the audit awaits the user's answer in that session) |
| Chassis (`local_1a12afe1-c086-4723-a7ef-1b73676711af`) | `scripts/model/bike/frames.gd`, `scripts/model/bike/rear_suspension.gd` (`foot_front`, **unconfirmed**), fork legs |
| Forced Induction (`local_ae2d487e-e85b-4afa-b533-9bab3cd780fa`) | `scripts/model/engine/boost_hardware.gd`, `scripts/model/engine/boost_attach.gd`, the H2R blower code (**unconfirmed**), native intake files |
| Exhaust (`local_eecd0aea-ec3e-4da0-b0a0-79d9c72b1d2f`) | Exhaust pipes and layout, `scripts/model/pipe/exhaust_clearance.gd` (**unconfirmed**), the three panel files named to it by Forced Induction (**unconfirmed**) |
| Brakes & wheels (**to start**) | `scripts/model/bike/brakes.gd`, `scripts/model/bike/calipers.gd`, brake hoses and master cylinders, wheels and rims |
| Fuel & intake (**to start**) | `scripts/model/engine/air_cleaner.gd`, airbox, fuel line and tank outlet |
| Electrical (**to start**) | Wiring, battery, ignition coils and their leads. These are the only parts allowed to move with a dynamo or generator. |
| Bodywork (R1M session, started 2026-12-27) | Tank shell, seat, fairings and the headlight; `assets/models/yamaha_yzf_r1m/bodywork.glb`, its build script, test and reference notes |
| Verification (**to start**) | Reference overlays and rule checks across every session: floating parts, unpowered motion, measurements and scale. Writes the reports, edits no geometry. |
| Main session | Coordination only. It no longer owns `ignition_hardware.gd`, which moved to Valvetrains & Ignition. |

## Shared files

These files have more than one owner. Edit only the section you own, and message the other owner before you start.

- `scripts/model/engine/engine_model.gd`: Engine core (to start) owns the core. Valvetrains & Ignition owns the valve and cam sections. Oil system and cooling owns the oil and cooling sections.
- `scripts/model/bike/chassis.gd`: Chassis owns the frame calls. Tyre & Suspension owns the outer face (**unconfirmed**).
- `scripts/model/bike/drivetrain.gd`: Tyre & Suspension owns the chain. Clutch & Transmission may touch it too (**unconfirmed**).

## Rules

- Commit or stash your own files before you ask another session to build on them.
- Do not revert another session's uncommitted changes. Ask its owner first.
- The worktree plan replaces this list once each session has its own branch.
