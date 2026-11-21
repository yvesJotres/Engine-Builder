# 18 — Spatial audio falloff: the law Godot applies, and the ceiling subtlety

Owner: physics. Code: `scripts/audio/spatial_falloff.gd`. Gate: `tests/unit/controls/spatial_audio_test.gd`.
Written 2026-11-20 alongside the fix for task t_424c8f2a (seat check followed `user://last_engine.cfg`).

## The model

A mono source at distance `d` from the listener, calibrated at `unit_size` (the distance where the 1/r term reads
0 dB), heard through Godot's `AudioStreamPlayer3D` with `ATTENUATION_INVERSE_DISTANCE`:

```
free_field(d) = -20*log10(d / unit_size)                      # pressure 1/r, not intensity 1/r^2
capped        = min(max_db, free_field(d) + volume_db)        # the ceiling caps the SUM
cull(d)       = max(0, 1 - d / max_distance)                  # the mixer's linear fade to silence
gain_linear   = db_to_linear(capped) * cull(d)
```

Relative to the player's own `volume_db`, the distance gain in dB is
`min(free_field(d), max_db - volume_db) + linear_to_db(cull(d))`, plus the equal-power pan law
`PAN_LAW_DB = -3.01` dB per channel for a mono source (measured, gated in the test).

`max_distance` is kept at `CULL_FACTOR = 100` x `unit_size`: the cull then sits 40 dB below the reference, so the
fade costs well under half a decibel anywhere the sound is still audible. It is a mixer cull, not an acoustic law.

## Source (engine, not assumption)

Godot `4.7.2-stable`, `scene/3d/audio_stream_player_3d.cpp`, `AudioStreamPlayer3D::_get_attenuation_db`:

```cpp
case ATTENUATION_INVERSE_DISTANCE: {
    att = Math::linear_to_db(1.0 / ((p_distance / unit_size) + CMP_EPSILON));
} break;
...
att += internal->volume_db;      // volume is added BEFORE the clamp
if (att > max_db) {
    att = max_db;                // the ceiling caps volume_db + attenuation together
}
```

and the listener mix loop:

```cpp
float multiplier = Math::db_to_linear(_get_attenuation_db(dist));
if (max_distance > 0) {
    multiplier *= MAX(0, 1.0 - (dist / max_distance));
}
```

Retrieved from `https://raw.githubusercontent.com/godotengine/godot/4.7.2-stable/scene/3d/audio_stream_player_3d.cpp`
(2026-11-20). The `CMP_EPSILON` in the 1/r term is numerically irrelevant at scene distances.

## The subtlety that broke the seat check

The ceiling caps `volume_db + attenuation`, **not attenuation alone**. At `volume_db = 0` the two readings
coincide; at negative drive they differ by exactly the free-field boost the player keeps until the sum reaches
`max_db`. Every calibrated player in this project except the clank runs at `volume_db = 0`, so the
attenuation-only form the model used to carry measured correct everywhere — except on the clank, which is driven
at `CLANK_GAIN_DB + CLANK_PAN_DB = -4.99 dB`.

Measured discrimination (bare scene, one 3D player + one 2D reference + capture bus, 1 kHz tone;
Model A = attenuation-only cap, Model B = total cap; raw = measured vs the 2D reference, pan included):

| d (units) | max_db | volume_db | raw dB | A dB | B dB |
|---|---|---|---|---|---|
| 14.17 | 0.00 | 0.00 | -3.093 | -3.093 | -3.093 |
| 14.17 | 0.00 | -4.99 | -7.588 | -8.082 | **-7.588** |
| 14.17 | -4.99 | 0.00 | -8.082 | -8.082 | -8.082 |
| 14.17 | -4.99 | -4.99 | -8.082 | -13.072 | **-8.082** |
| 14.17 | -8.00 | -4.99 | -11.093 | -16.082 | **-11.093** |
| 1.00 | 0.00 | -4.99 | -3.016 | -8.006 | **-3.016** |
| 1.00 | -8.00 | -4.99 | -11.016 | -16.006 | **-11.016** |
| 30.00 | -4.99 | -4.99 | -14.196 | -14.196 | -14.196 |

All 14 measured rows matched B; A diverged on 6, by up to 4.99 dB. Far field (last row) both agree: the cap does
not bind there.

On the pinned default bike (`honda_cbr150r`, seat distance 14.2075 units, clank driven at -4.99 dB):

```
seat_db measured +0.3887 | old model -0.0827 | total-cap model +0.3888
orbit30: dist 31.6369 measured -6.6672 model -6.6672
```

The model now matches the measurement to 0.0001 dB at the seat and exactly at 30 units.

## Why the old test followed last_engine.cfg

The seat assertion compares the real clank against `gain_db(seat_distance, ...)`. The seat distance is the
camera-to-throttle-housing distance, which belongs to the bike that main boots — and main boots whatever
`user://last_engine.cfg` remembers. Inside `unit_size = 15` the clank keeps its free-field boost
`-20*log10(d/15)`, so the measured-minus-old-model deviation was exactly that boost:

- `kawasaki_zx25r`: seat inside 15 units, deviation +0.41 dB > 0.35 tolerance → FAIL.
- `kawasaki_ninja_300`: seat 14.64 units, boost +0.21 dB < 0.35 → PASS.
- `honda_cbr150r` (the app default): seat 14.21 units, boost +0.47 dB → the old test would FAIL even on the
  default bike. It only ever passed because the remembered bike happened to sit far enough out.

Two fixes, both in the gate:

1. **The model is corrected** (`spatial_falloff.gd`): `attenuation_db` and `gain_db` take the player's
   `volume_db` (default 0, so every existing caller is unchanged) and cap the sum, per the engine source above.
   The seat/orbit expectations now pass the clank's actual drive level.
2. **The test pins the preset**: `spatial_audio_test.gd` writes `last_preset = honda_cbr150r` (the dropdown's
   fallback, `control_panel.gd`) before main boots and restores the machine's own cfg afterwards. The assertion
   speaks one bike regardless of what the last session closed on. A new regression section measures the total-cap
   law at -6 dB drive in four regimes (boost kept, sum clamped, negative ceiling, far field) where the old and new
   readings differ by up to 6 dB — a regression cannot hide inside the 0.35 dB tolerance.

## Parallel user:// isolation

`tests/test_runner.gd` now gives every child its own `user://`: before each `OS.create_process` it points
`APPDATA` at a per-test scratch dir under `OS.get_temp_dir()/eb_test_iso_<runner pid>/` and restores it after the
spawn. Godot 4.7 has no user-data-dir flag and ignores `--application/config/name=` overrides (both probed), but
on Windows the user-data dir derives from `APPDATA`, and `OS.create_process` inherits the parent environment at
spawn (probed end to end). This removes the race where a sibling booting `main.tscn` overwrote
`last_engine_restore_test`'s fixture mid-run ("cylinders 2, want 4"). The scratch root is removed at the end of
the sweep.
