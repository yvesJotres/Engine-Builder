# Job handover — Engine Builder starter

## Status

The ZX-25R SE now has a simulated starter rotor, relay delay, one-way clutch
and dynamic starter sound. The main scene opens its audio gate on a button
press even at zero rpm. The rotor can overrun the crank and spin down after
the engine catches. Other presets retain their previous torque model and use
the shared sound layer with an estimated motor speed.

## Changes

- `scripts/sim/starter_motor.gd` models the motor torque-speed line and
  angular momentum transfer. `scripts/sim/engine_sim.gd` integrates it for
  sequential starts.
- `scripts/audio/layers/starter_layer.gd` generates relay clicks, brush
  impacts, housing resonance and gear chatter. Sound context carries rotor
  speed, contact state and clutch load from the simulation.
- `scripts/app/main.gd` opens the audio gate at button press.
- Audio Lab supports delayed ignition and button release for crank tests.

## Validation

Starter layer, ZX-25R response, stall/restart latency, sound levels, audio
gate and game idle tests passed. The game idle test also logged existing
pause-menu child-parent errors. The main scene was rendered at 60 fps with
Fast physics. On the shorter stock recording, 38% and 42% of energy in
the measured cranking window fell in 800–1,800 Hz and 1,800–3,700 Hz.
The game measured 40% in each band. These measurements use 150–320 ms
after the button press or first audible click.

The starter gearing, relay timing and resonances are estimates. The
simulation does not yet have factory motor measurements. The longer stock
crank remains unexplained.

## Listening files

Under `tools/diagnostics/out/audio/zx25r_se_physics/` find

- `starter_comparison.wav` and `starter_comparison_spectrogram.png`
  contain stock, previous game and updated game at 0, 3.5 and 7 seconds.
- `starter_extended.wav` and `starter_extended_spectrogram.png` contain
  a delayed-ignition start and an ignition-off crank with release.

The comparison excerpts are individually peak-normalized. Diagnostic
outputs are ignored by Git and remain in the local workspace.

## Remaining work

1. Verify sound and performance on the phone when wireless debugging is
   available. The latest `adb devices -l` check listed no devices.
2. Investigate the unrelated pause-menu duplicate-parent errors in
   `scripts/ui/pause_menu.gd`.
3. Validate other presets and the full regression gate before release.
   Earlier work left cross-bike dyno and Honda golden-trace failures.
4. Obtain measured starter gearing and motor characteristics if available.

No commit or release was made in the starter work. Preserve the existing
working tree and unrelated edits when continuing.
