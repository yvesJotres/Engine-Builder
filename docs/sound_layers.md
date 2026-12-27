# Sound layers: physical basis and status

## Live exhaust rendering (2026-12-18)

The game feeds the mass flow and energy from every exhaust valve to the native one-dimensional gas solver.
It advances pressure, velocity and temperature through the current pipe layout each gas step. The solver
samples total outlet volume flow at 44.1 kHz. After filtering out standing flow, the mixer estimates
pressure at 1.8 m from the change in flow using `p = rho * dQ/dt / (4 pi r)`. Local lip noise depends on
outlet area and flow. Backfire energy enters the pipes once. The mixer adds the intake, starter, mechanical
and other procedural layers. The dashboard reads source pressure before digital playback gain.

The starter has its own playback gain of 0.95. Engine gain rises from 1 to 14 when combustion catches
and eases to 4.5 during fuel cut. An 18 ms smoothing time avoids gain jumps. Compression based on the
running engine's mean square limits sustained loud signals without letting the starter suppress the engine.
After tone adjustment and DC rejection, the soft ceiling of 0.68 leaves room for +3 dB near the camera.
These playback estimates apply across presets and do not affect the gas solver.

Every engine breathes against the waves in its own pipes, and the sound is what leaves the same pipes. The solver
keeps running with sound muted, because it also sets the torque.
The WAV export uses the same geometry and signal path with a fixed 3,600 Hz physics clock.

The main thread feeds Godot's generator in blocks of up to 512 frames. Desktop playback starts with
2,560 frames of silence (58.0 ms), plus the audio backend's own latency. The headless Dummy driver gets
another 4,096 frames for its larger reads. Catch-up work is capped at 2,048 samples and a 4 ms budget checked
between blocks. The input queue tolerates one missed block. Beyond 4,096 frames it drops older input and counts it in `dropped_frames`.
Performance depends on the machine and physics rate.

The [stock ZX-25R SE comparison](zx25r_se_stock_sound.md) measures the live gas path against two phone recordings.
Use `py -3.12 tools/diagnostics/audio_lab/check_stock_sound.py --live` on Windows to include a real-time mixer capture.

The old IR picker and blend are retired. Playback ignores legacy preset and tuning fields. Recording-derived
filters and the transfer-matrix model remain available for historical comparisons only. Earlier measurements
below describe the signal path in use on their dates and do not establish accuracy for the live gas model.

## Exhaust pulse texture against the phone recordings (2026-12-17)

The original idle had an audible tick on every exhaust pulse. Its average spectrum could look close while the
noise between pulses almost disappeared. The table measures that gap at 2,400 physics steps/s, 44.1 kHz audio,
live solver, panel defaults. **Swing** is the difference between the 95th and 20th percentiles of 1–6 kHz power
in 88-sample windows, in dB. **Spectral error** is the RMS level difference in five octave bands from 125 Hz
through 4 kHz, each clip relative to its loudest band. These measurements exclude absolute phone loudness.

| Recording | Real swing | Original | Revised | Spectral error, original → revised |
|---|---:|---:|---:|---:|
| Ninja 300 exhaust idle | 9.9 | 17.0 | 10.0 | 2.2 → 2.3 dB |
| Ninja 300 engine idle | 7.7 | 8.2 | 8.2 | 2.3 → 2.3 dB |
| Ninja 300 light rev | 9.5 | 19.9 | 15.1 | 2.0 → 1.7 dB |
| CBR150R K45R idle | 15.3 | 30.3 | 17.1 | 4.3 → 3.0 dB |
| CBR150R K45R second take | 16.4 | 30.3 | 17.1 | 6.7 → 5.2 dB |

### What changed

- Removing the edge alone increased Ninja idle swing to 21.5 dB. Removing rasp gave 18.4 dB.
  The old noise amplitude was proportional to instantaneous signed flow. Now `ExhaustSound.excite()`
  averages squared flow with an estimated 8 ms time constant, then multiplies the existing colored noise by
  the square root of that power. The deterministic flow and edge stay separate. Fresh samples are required
  for noise, and a stall clears the state. The seven matched RPM logs were byte-identical across the edit.
- The CBR's original 0.2 rasp setting left swing at 21.8 dB after this change. At 0.4 it fell to 17.1 dB.
  At 0.6 the high band lost too much impact (raw kurtosis 7.7 versus 12.9 in Cbr). The K45R audio preset
  therefore uses 0.4. Saved user settings still take precedence. The two existing FIR files are unchanged.
- The 64-tap script fallback previously took the nearly silent beginning of both 2,048-tap recording-derived
  filters. Both peak at tap 1,024. The fallback now centers on the strongest tap and normalizes just that
  window. It loses delay and tail detail. Native playback still convolves the full 2,048 taps.
- A 5 Hz high-pass after the soft clip and effects removes offset introduced by the mix. All seven matched
  six-second renders passed `tools/wav_spectrogram.py`. Extra six-second R1M idle (2,400 steps/s) and K45R
  idle (1,200 steps/s) had mean samples of −0.000135 and −0.000136, over the 0.0001 absolute limit.
  The same tests at 12 s gave −0.000043 and −0.000057. No peak clipped.

### Reproduction and remaining differences

Use `tools/diagnostics/audio_lab/render_sound.gd` with `panel=1 physics_hz=2400 solver=live seconds=6`.
For the exhaust idle and light rev use `preset=kawasaki_ninja_300 mic_exhaust=0.5 mic_engine=0.95`.
Use `profile=idle` or `profile=follow` with the track from `eval_match.sh`. For the engine idle
replace the mic distances with `mic=engine_side`. For the single use `preset=honda_cbr150r_k45r` and the same
exhaust distances, an estimate because the phone position is unknown. Run from the project root with the
recordings in `reference_sounds/my_recordings` and the four renders named as below.

```powershell
py -3.12 tools/diagnostics/audio_lab/match_report.py --idle-ex ninja.wav --idle-eng engine.wav --rev rev.wav --cbr-idle cbr.wav
```

The existing composite score in `similarity.py` improved on Ninja exhaust idle (68.6 → 80.5), engine idle
(69.6 → 70.2), Cbr (63.2 → 83.9) and Cbr2 (73.3 → 78.5). It fell on light rev (80.0 → 71.0).
The light-rev recording has occasional strong bursts, including one at 0.31 s. Its whole-window raw high-band
kurtosis is 17.8, versus 16.1 originally and 9.5 now. Most individual pulses are much smoother. The source
of those bursts is uncertain. These scores describe the signals, not a listener's rating of realism.

Next checks, in order:

1. Isolate the short spikes that still depend on the solver rate. At 28,800 steps/s, K45R idle raw high-band
   kurtosis fell from 83.6 to 48.0, still far above both recordings (12.9 and 17.7). Compare the raw blowdown,
   post-IR signal and mechanical bus at equal RPM before adding more brightness.
2. Separate engine radiation from tailpipe noise with fixed-position recordings. Cbr and Cbr2 are still
   4.6 and 9.0 dB stronger than the revised render in the 1–2 kHz octave. Both have idle peaks near 1.17 kHz.
   The Vario's 26–30 s segment has only 8.0 dB of swing, so its texture is a poor substitute for the CBR.
3. Keep key-on sound separate from crank-driven layers. The two CBR takes have tones at 3,144 and 3,152 Hz
   before the engine starts, with harmonics near 6.3 and 9.45 kHz. Check their timing against the ignition
   switch. For loaded and high-RPM sound, collect a synchronized rev and throttle trace with fixed mic gain.
   These idle and light-rev comparisons cannot validate the top end.

## Layers

| Layer | Physical source | Formula / behaviour | Status |
|---|---|---|---|
| Valvetrain | Poppet valve seat impact and cam-chain rattle | Each valve event at its real intake/exhaust open and close angle, per cylinder, from `SoundContext.cylinder_phase_deg`, is an impulse into three damped resonators (the head's modes), so the sound is linear in the events. The impulse size is the valve's speed through the 0.050 inch checking lift (from the engine's own lift curve), which goes with rpm, times the valves seating together; it rises with rpm up to the redline. Chain rattle remains a separate noise texture. | Resonator frequencies (1.5, 2.45, 4 kHz) and ring time (1 ms) are estimates; the absolute level is one anchor constant (`ANCHOR`), matched to the previous model's rms at 12000 rpm on the ZX-25R, not derived. The rise of impact with valve speed is physical reasoning, not checked against a recording. Per-bike chain tension is not measured |
| Mechanical | Reciprocating inertia shake, block structure mode, primary gear mesh, 2nd-order torsional harmonic | Shake: each cylinder's `m r w^2 (cos t + (r/l) cos 2t)` from `EngineSpec.reciprocating_kg()`, stroke and rod ratio, summed at the cylinders' own crank offsets, so the engine's balance (inline-4: 2nd order only) and the rpm-squared growth come from the geometry; it does not follow load or fuel, so it stays on the overrun. It drives the fixed 400 Hz structure mode. Mesh `rpm/60 * primary_crank_teeth`, a tone plus its 2nd harmonic, with a load floor. The old rpm^0.7 white-noise rumble was removed (2026-12-20): it had no physical source and was the hiss heard on a closed-throttle overrun. | ZX25R uses 30T (87/30); other tooth counts are defaults. The radiated level per newton (`RUMBLE_GAIN`, `RUMBLE_RESONANCE_GAIN`) is anchored so the ZX-25R's mean level over 4,000-16,000 rpm equals the old rumble's, not measured. The 400 Hz mode and the whine load floor are by-ear estimates. A V engine's bank angle is not resolved (one axis) |
| Driveline | Gearbox mesh, chain link impacts, gear-change clunk, dry-clutch rattle | Gear mesh `(rpm/primary_ratio)/60 * gearbox_input_teeth`; chain `wheel_rps * rear_sprocket_teeth`; rattle only when `dry_clutch`. | Tooth counts and clutch type are defaults unless the preset sets them |
| Turbo | Compressor blade-pass tone, wastegate flutter, diverter blow-off | `compressor_speed_rpm/60 * turbo_blade_count`; boost sets the level. Only for a turbo, not a blower. | Uses the simulated shaft speed; map-less engines use a documented fallback |
| Supercharger | Roots lobe mesh or centrifugal impeller blade pass, plus drive-gear mesh | Roots `rpm/60 * drive_ratio * lobes`; centrifugal `rpm/60 * drive_ratio * blades`; gear tone. A partial fades out between 0.40 and 0.45 of the sample rate, so none folds back as a false tone. | H2R is centrifugal, one 9.2 ratio and 12 blades (Kawasaki press kit); no wastegate/blow-off |
| Starter | Relay, brush impacts, housing resonance and gear chatter | Segment rate follows the rotor speed referred to the crank times reduction and segment count, divided by 60. The one-way clutch load drives gear vibration on sequential starts. | The ZX-25R SE uses the rotor model. Other presets approximate speed from crank rpm capped at free speed. |
| Dynamo | Alternator rotor pole/slot passing | `rpm/60 * alternator_drive_ratio * alternator_poles` | Default is crank-mounted 1:1, 12 poles; per-bike poles are estimates |
| Knock | Bore-direction combustion resonance | `f1 = 900000 / (PI * 0.5 * bore_mm)` Hz; `f2 = 1.58 * f1`; per-engine override. | 50 mm ZX25R ~11.46 kHz; 81 mm Panigale ~7.07 kHz |
| Electric compressor | Electric compressor blade pass | `compressor_speed_rpm/60 * compressor_blade_count` in `EngineSound`; load-based pitch is only a fallback. | Uses the simulated shaft speed |

## Per-engine fields

`EngineSpec` adds `primary_crank_teeth`, `gearbox_input_teeth`, `rear_sprocket_teeth`,
`alternator_drive_ratio`, `alternator_poles`, `starter_reduction`, `starter_segments`,
`turbo_blade_count`, `compressor_blade_count`, `supercharger_type`, `supercharger_drive_ratio`,
`supercharger_rated_rpm`, `supercharger_lobes`,
`supercharger_blades`, `supercharger_gear_teeth`, `dry_clutch` and
`knock_frequency_hz`. They are optional; defaults preserve the old sound except where a formula was
clearly wrong.

## Sources

- Gear-mesh frequency is tooth count times shaft speed: [OSTI, planetary gear vibration](https://www.osti.gov/biblio/7368821).
- Knock frequency baseline `900/(pi * 0.5 * bore_mm)` kHz: [HP Academy](https://www.hpacademy.com/forum/webinar-questions/show/083-understanding-knock-1), [JP2006022648A](https://patents.google.com/patent/JP2006022648A/en).
- Turbo blade-pass order: [US8696316](https://patentimages.storage.googleapis.com/b2/50/9f/1e2e8c8dae27a2/US8696316.pdf).
- Alternator pole/slot order: [US6424073](https://patentimages.storage.googleapis.com/45/ae/02/c8ef223f17a21a/US6424073.pdf).
- Valve event timing comes from the EngineSpec cam fields, the same ones the cylinder model uses.


## Exhaust verification

`tests/unit/audio/live_tail_test.gd` isolates the simulated tail. It checks sample counts, combustion,
geometry, both coupling modes, a two-stroke and silence without flow. `tests/unit/audio/ir_picker_test.gd`
checks sample equality with and without legacy IR settings. Use `tools/diagnostics/audio_lab/live_capture.gd`
to check the real-time mixer for missed reads and discarded frames.

## Known estimates

The following are not measured for each bike and should be replaced when service data is available:
primary and gearbox tooth counts, rear sprocket teeth, alternator poles, starter reduction and segment
count, turbo blade count, H2R supercharger drive ratios, and the layer mix gains. The mix is still tuned on
the R1M; per-layer reference recordings are needed before changing the gains further.

## Intake sound: the throttle sits between the runner and the mouth (2026-11-16)

The intake sound comes from `Cylinder.runner_q` (the air column in each runner, an inertia A/L against the runner's own gas volume, area x length), summed over the cylinders by
`EngineSim._emit_intake`, low-passed at 1,400 Hz and mixed in (`EngineSound._intake_sample`). That flow is physics, but it is the flow on the VALVE side of the
throttle. The sound is radiated at the intake mouth, and a closed throttle passes almost none of that pulsation out.

Found on the Yamaha R1M (render with `tools/diagnostics/audio_lab/audio_lab.py render --profile cycle --physics-hz 2400`): steady tones at ~620 Hz and its multiples,
fixed in frequency, present at cranking, absent while the throttle is open at high rpm and back as soon as it is closed (a decel from the limiter, a release and hit
again). Cause: with the throttle closed the runner and port ring as an undamped-at-small-amplitude resonator (only a quadratic loss) at +-0.2 kg/s, more than wide open
(+-0.07 kg/s), and the sound played that ring at full level whatever the throttle. At 6,000 rpm the closed/open swing ratio is 5.5 on the CBR1000RR-R SP, 2.9 on the R1M and 2.7
on the H2R (the large-runner bikes) and 0.2 to 0.8 on every other four-stroke preset (`tools/diagnostics/intake_ring_survey.gd`).

Fix: `EngineSim.intake_mouth_coupling` scales the played intake flow by the open area of the throttle plates and the idle bypass over the throttle bore (the manifold
model's own 1 - cos law): 1 wide open (the open-throttle sound is unchanged), 0.109 at 30 percent, about 0.0025 closed (-52 dB). `tests/unit/audio/intake_mouth_test.gd`.

Not fixed: the closed-throttle runner ring itself (is a +-0.2 kg/s swing at 626 Hz real? the runner has no linear damping and its upstream end is a lumped
manifold, not an open mouth), the 23-tooth crank-pinion whine (`MechanicalLayer`, an estimated tooth count, a pure tone that is audible at idle and sweeps with rpm),
and a faint constant band near 4.7 kHz in the render that is present without the intake too.

## Real-recording comparison: Ninja 300 idle (2026-11-16)

A phone recording of a real Ninja 300 idle (reference_sounds/my_recordings, AAC, automatic gain, so shape and timing only, never level) against the sim
(`tools/diagnostics/audio_lab/compare_real.py`, render at 2,400 physics steps/s). Idle speed (1,490 rpm sim, 1,330 to 1,490 real) and the uneven 180/540 degree firing
pairs (20 ms apart) match. Differences found:

- A steady tone at 575 Hz, 15.9 dB over its neighbours in the sim, absent in the recording. It is the primary-gear whine (23.05 x crank speed; the preset has no
  `primary_crank_teeth`, so the default 23 teeth applies), not the intake: it survives with the intake and the exhaust each switched off and falls to 7 dB when the
  mechanical layer is muted. Fixed: `MechanicalLayer.WHINE_IDLE_FLOOR` 0.2 to 0.05 (whine follows tooth load; the floor is an estimate, labelled in the code), tone now 7.2 dB over
  its neighbours (the rest is the exhaust's own firing comb). `tests/unit/audio/mechanical_layer_test.gd` (idle whine at least 20 dB under full load).
- Reworked: `ExhaustIr` resonances now use the hot-gas sound speed per pipe kind (`GAS_C`, estimates; sqrt(gamma R T) with the exhaust solver's gamma and R, 343 m/s before),
  a quarter-wave tube with odd harmonics at 1/n (the valve end is closed, the outlet open; the whole-path term was c/(2L) over every cylinder's pipes added together before), and one
  representative valve-to-outlet path. Decay times and strengths (0.18, 0.12, 30 and 40 ms) are still estimates. `ExhaustIr.resonances()`, tested in `exhaust_ir_test.gd`. Effect on the
  Ninja 300 idle: small (energy below 100 Hz 82.7 to 80.7 percent, level 0.1503 to 0.1512 rms), so the recorded base impulse response and the source pulse, not these resonances, set the bass-heavy balance.
- Recording conditions (owner): mic 0.5 m from the outlet, aftermarket FULL system, not stock. Not a like-for-like comparison with the sim's stock Ninja 300 layout, and a close mic favours the
  exhaust over the gear whine, so the whine fix rests on the tooth-load argument more than on this clip. Rendering the closest variants the sim has (`audio_lab.py render --spec muffler_style:sport`
  or `short`, a new override option) barely moves the balance: energy below 100 Hz 80.7 percent stock, 76.9 sport, 76.3 short, against 14.1 in the recording. So the exhaust as modelled is not what
  makes the sim bass-heavy; the likeliest remaining cause is the phone microphone's low-frequency cut (unmeasured). `EngineSpec.catalytic_converter = false` now builds an aftermarket full system without the catalyst (the mid pipe runs straight on from the
  collector over the same distance; `tests/unit/exhaust/catalyst_option_test.gd`). Rendered with the sport can (`--spec catalytic_converter:false,muffler_style:sport`) the Ninja 300 idle is
  76.7 percent below 100 Hz, the same as with the catalyst (76.9), so the catalyst does not explain the gap either.
- Not changed, for the owner: the sim's pulse is a smooth, large, low-frequency swing where the recording has a ringing burst at 150 to 250 Hz, and it carries more energy
  below 100 Hz. `ExhaustSound` radiates the flow (the 55 percent "edge" term is a one-sample difference, about 1 percent of the flow at 100 Hz, close to ATG's `dF_F_mix`
  default of 0.01); a free-field outlet radiates the flow's rate of change. A phone microphone also cuts the deep bass, so the bass gap alone proves nothing.
- Not changed: energy above 1 kHz is 78 percent exhaust path, 12 percent intake, 10 percent layers in the idle render; the recording is AAC with a cut near 10 kHz.
- Not changed: cycle-to-cycle variation of the burst period and peak: 1.4 and 1.6 percent in the sim against 3.6 and 3.5 percent in the recording (which includes its own rpm drift).

## The cricket tone: step-rate chatter in the flow (2026-11-16)

At the game's step rates the Fireblade (and any bike) idled with a steady tone at half the emitted step rate (2.4 kHz at 2,400 steps/s, with a 7.2 kHz companion),
chirping at the firing rate (40 Hz at 1,200 rpm, four cylinders), like a cricket. `EngineSim._emit_blowdown` and `_emit_intake` held each step's flow constant for its
samples (a staircase) and the cylinder's exhaust flow alternates from one emitted step to the next while a valve is open (a period-2 chatter in the explicit
valve-flow update, present at every step rate; it moves up with the rate, so the audio lab's default 28,800 steps/s puts it at 14.4 kHz where it cannot be heard).
Fix in the audio feed only: a notch at exactly half the emission rate (`_nyquist_notch`, zero there, unity gain at DC, about 150 Hz wide at 4,800 emitted steps/s) and a linear
ramp between steps in place of the hold. Tone frames above 600 Hz in the 10 s Fireblade idle: 95 to 6; overall level unchanged (-15.2 dBFS); a faint band near 2.4 kHz remains.
Not fixed: the chatter in the solver itself. `tests/unit/audio/blowdown_hold_test.gd`. Tool: `tools/diagnostics/audio_lab/tone_track.py`.

## Ninja 300 against the owner's recordings (2026-11-17)

Reference: three phone recordings of an aftermarket full-system Ninja 300 (`reference_sounds/my_recordings/ninja-300-idle-exhaust.ogg`, `-idle-engine.ogg`, `-light-rev.ogg`) and the older 31 s memo. Idle is 1,395 to 1,450 rpm; the clips only cover 1,400 to 1,900 rpm, so nothing here constrains the sound above that.

- **Fixed resonances.** The rpm-averaged envelope of the memo and of the light-rev clip (a week apart) both peak at about 153, 210, 300, 460 and 610 to 680 Hz, with 153, 301, 460 and 611 Hz on n x 153 Hz. The sim had none: loss coefficients (scaled to 0), the catalyst and muffler variants, the exhaust opening ramp and the solver cell size (0.24 m to 0.06 m, native) were each tested and none moved the balance. It was not established whether the series is the exhaust or the recording environment.
- **Measured exhaust IR.** `assets/ir/ninja300_fullsystem_ir.wav`, set as `exhaust_ir_path` in the Ninja 300 preset, built by `tools/diagnostics/audio_lab/build_ir_from_recording.py` as the ratio of the real envelope to the sim's raw body (identity-IR render), as a linear-phase FIR of 2,048 taps (a fixed 23 ms delay of the exhaust). The first version was minimum phase and sounded dull: light-rev low-band (40 to 1000 Hz) kurtosis fell to 0.54 against 2.65 in the recording (raw body 2.68, old chain 2.35); the linear-phase IR gives 3.16, high-band kurtosis 13.6 (real 14.8), energy 15 / 79 / 6 percent (real 14 / 78 / 8), crest 3.8 (real 4.9). Shorter linear-phase filters (1,024 taps, 12 ms) give kurtosis 3.61 and shares 22 / 73 / 5; 4,096 taps (46 ms) give 2.42 and 22 / 72 / 6. At idle the sim's 1 to 6 kHz content is still clickier than the recording (kurtosis 13.8 against 2.3 at the exhaust mic, 3.6 against 1.0 at the engine mic) and the high-band pulse decays in about 1.7 ms against 3.9 ms; not changed. A measured IR now plays wet only, with a unit-energy gain (`EngineSound._ir_measured`, `_ir_gain`). Light rev, energy 45 to 100 / 100 to 300 / 300 to 1000 Hz: real 14 / 78 / 8 percent, before 65 / 31 / 3, after 28 / 64 / 7. One aftermarket system through one phone and one room; checked only at 1,400 to 1,900 rpm.
- **Microphone position.** `EngineSound.set_mic(exhaust_m, engine_m)` scales each source by 1/r against the 1.1 m the mix is tuned at (`SpatialFalloff`); `render_sound.gd mic=engine_side` takes the outlet distance from the pipe layout (0.81 m) and the engine at 0.15 m.
- **Layer source levels.** Reverted (2026-11-17, later): raising `GAIN_VALVETRAIN` to 0.30 and `GAIN_MECHANICAL` to 1.6 was fitted under a 1/r microphone law, which the two recordings contradict (see the section below); `layer_bank.gd` is back to 0.05 and 0.5.
- **Not modelled.** The engine-borne 40 to 300 Hz energy (about 31 percent of the engine-side clip) has no source in the sim. The sim's idle also has crisp firing harmonics up to 1.5 kHz where the recording is smooth (cycle-to-cycle variation 1.4 against 3.6 percent), and the real idle has an extra weaker pulse about 15 ms after the main one.

## Tuning the sound live (2026-11-17)

The Sound tab of the control panel is the live tuning surface; every control applies immediately (`main.gd _on_panel_changed` calls `EngineSound.apply_levels`). It now has 13 controls:

- The eight level controls (valvetrain, mechanical, gear whine, driveline, turbo, knock, rasp, intake), now 0 to 2 like `EngineSpec` (the panel capped them at 1.0, so none could be raised past the tuned level). They multiply the tuned layer gains.
- `Mic: exhaust` and `Mic: engine` (m): the microphone distance from the tailpipe mouth and from the engine, 1/r against the 1.1 m the mix is tuned at; 0 keeps the normal listener. `0.15` on the engine is a mic held against it.
- `Exhaust IR` (0 to 1): how much of a bike's measured exhaust response plays (Ninja 300 only today); 0 is the plain pulse.
- `Low tone` / `High tone` (dB): low shelf below 200 Hz and high shelf above 2 kHz (`scripts/audio/sound_tone.gd`, 6 dB per octave).

The values are saved per preset in `user://sound_tuning.json` (`scripts/audio/sound_tuning.gd`) and put back when that preset is chosen or the app restarts; a preset with every control at its default has no entry. The audio lab reads the same file: `render_sound.gd preset=kawasaki_ninja_300 tuning=1 out=...` renders what was tuned by ear, and `spec=key:value` overrides still win over it.

Panel defaults against the lab: the panel's Sound controls default to valvetrain 0.4, mechanical 0.5, gear whine 0.3, driveline 0.2, turbo 0.3, knock 0.2, rasp 0.2, intake 0.15, while `EngineSpec` and so every audio-lab render default to 1.0. The Ninja 300 idle at the panel defaults is 5 to 8 dB duller between 1 and 4 kHz than the lab render (rasp 0.2 alone: -4.1, -3.3 and -3.6 dB in the 1, 2 and 4 kHz octaves), so the lab renders were not what the game plays unless `spec=` set the panel values. Not changed: the owner chooses the defaults.

## Ninja 300 sound match, second pass (2026-11-17)

`tools/diagnostics/audio_lab/match_report.py` measures a sim render against the three real clips the same way each time (octave profile, energy shares, pulse kurtosis, 150 Hz resonance prominence, and `dist`: the RMS octave-level difference in dB from 125 Hz to 4 kHz, loudness excluded). `eval_match.sh NAME "key:value,..."` renders the three conditions (exhaust-side idle and light rev with the outlet 0.5 m and the engine 0.95 m from the mic; engine-side idle with `mic=engine_side`) and prints the report. `render_sound.gd panel=1` sets every sound control to the panel's default, which is what the game plays (EngineSpec's 1.0 is not), then the preset's own `snd_*` values; `tuning=1` and `spec=` still win.

What was wrong and what was changed:

- Earlier renders used EngineSpec's 1.0 sound levels, the game uses the panel's (valvetrain 0.4, mechanical 0.5, rasp 0.2, intake 0.15 ...). At the panel defaults the Ninja idle was 5 to 8 dB duller above 1 kHz and its high band was far spikier (kurtosis 77 against 2.3): rasp 0.2 removes the noise that makes the real high end noise-like.
- Engine-borne sound falls faster than 1/r. The recordings (mic 0.15 m from the engine, and about 1 m away at the exhaust) differ in engine-borne 1 to 4 kHz level by at least 25 to 29 dB; 1/r gives 16 dB, so `EngineSound.ENGINE_MIC_EXPONENT` = 2.0 (an estimate: the distances were not measured). The exhaust stays 1/r.
- The measured exhaust IR is built from two targets (`build_ir_from_recording.py`, env `IR_HF_REAL`, `IR_HF_SIM`, `IR_CROSS_LO/HI`, `IR_ANCHOR_LO/HI`, `IR_HIGH_START/END`, `IR_SMOOTH`, `IR_MAX_GAIN`): the rpm-averaged memo below 300 Hz (resonances), the exhaust-side idle clip above 500 Hz, joined on the shared 125 to 250 Hz band, corrected up to 9.5 kHz. The memo alone gave the high end +9 to +11 dB brighter than the exhaust-side clips because it is a closer, brighter recording. The shipped file was built with `IR_SMOOTH=5 IR_MAX_GAIN=30 IR_ANCHOR_LO=125 IR_ANCHOR_HI=250 IR_CROSS_LO=300 IR_CROSS_HI=500 IR_HIGH_START=7500 IR_HIGH_END=9500`, the idle body rendered with rasp 1.0.
- The Ninja 300 preset carries `snd_rasp` 1.0 and `snd_valvetrain` 1.2 (the schema now allows every `snd_*` value in a preset); other bikes keep the panel defaults.

Mean octave distance over the three clips, panel defaults at the clips' mic geometry: 5.6 dB (1/r, original IR) to 5.0 (1/r^2 engine) to 1.9 (IR with the high-end target, rasp 1.0, valvetrain 1.2); idle exhaust 2.5, light rev 1.8, engine side 1.4. At the game's default listener (no mic distances): idle 2.6, light rev 1.6.

Still different: idle high-band kurtosis 13.2 (real 2.3), engine-side low-band kurtosis 2.84 (real 0.42: the engine-borne 40 to 300 Hz noise has no source), the 150 Hz resonance 3 to 9 dB weaker, light-rev crest 3.8 (real 5.1), no extra pulse 15 ms after the main one, idle governor 1,343 against 1,395 rpm.

Test runner: `tests/test_runner.gd` classified a test as failed only on markers such as `RESULT: FAIL` or ` FAIL` (leading space), so a `check()` line printed as `FAIL <what>` at the start of a line passed unnoticed; `
FAIL ` is now a marker. The twelve tests with that ending all pass.

### Similarity in percent (2026-11-17)

`python tools/diagnostics/audio_lab/similarity.py` (definitions in its header). Each number is 0 to 100, loudness excluded: `overlap` (share of spectral energy in the same 1/6-octave bands), `within3` (share of 1/3-octave bands within 3 dB of the real level), `texture` (min/max of the pulse kurtosis, 40 Hz to 1 kHz and 1 to 6 kHz), and for idle `pitch` and `cycle` (cycle period; correlation of the cycle-averaged pulse envelope). `core` = mean of overlap, within3 and the two textures.

| core, percent | idle, exhaust mic | light rev | idle, engine mic | mean |
|---|---|---|---|---|
| shipped | 66 | 84 | 57 | 69 |
| original (panel defaults, no measured IR) | 37 | 40 | 61 | 46 |
| other bikes through the same chain (floor) | 22 to 23 | not run | 43 to 58 | |
| real first half against second half (ceiling) | 88 | 70 | 86 | 81 |

Spectrum only (mean of overlap and within3): shipped 72 / 71 / 60 (mean 67), original 23 / 28 / 45 (mean 31). Idle with timing added (pitch 100 and 96, cycle 73 and 89): 73 at the exhaust mic, 69 at the engine mic. Cautions: the engine-side core did not improve (57 against 61) because its spectrum got closer (overlap 41 to 63) while the pulse-sharpness statistics got further (texture low 92 to 59); the high-band texture is unstable (two halves of the same real rev clip agree on it 19 percent), so the rev's 84 is mostly its spectrum (71); the metrics are not perceptual, and the mic distances behind the render conditions are estimates.

### Structure-borne calibration (2026-11-23, t_545e667e)

Built on the capped-CCV variability baseline (t_ad4aa02f). Re-measured the CURRENT
baseline first (it had moved off the shipped 69): **65.9 / 82.9 / 65.3, mean 71.4**.
Added a structure-borne combustion-noise layer (`scripts/audio/layers/structure_layer.gd`,
doc 25) feeding the engine-mic bus only; bank gain 1.0. Determinism verified
(two idle-eng renders bit-identical). After:

| core, percent | idle, exhaust mic | light rev | idle, engine mic | mean |
|---|---|---|---|---|
| current baseline (capped CCV) | 65.9 | 82.9 | 65.3 | 71.4 |
| + structure-borne layer | 65.9 | 83.0 | 67.6 | 72.2 |
| real first half against second half (ceiling) | 88 | 70 | 86 | 81 |

Engine-mic texture_low 67.0 → 93.1; 40–1000 Hz raw kurtosis 5.02 → 3.64 (real 3.23).
Exhaust mic and rev unchanged (the layer is engine-bus only). Audio gate: peaks
≤ −3.65 dBFS, |DC| ≤ 0.002; audio suite 0/22 failed, r1_runner bit-exact, test_engine
0 failures, 0 SCRIPT ERROR.

Remaining gap to 81 is structural, not a gain: (1) the real engine-mic's 41% energy
at 160 Hz is header radiation the sim's single tailpipe point source never delivers
to the engine mic (overlap caps ~55); (2) idle exhaust-mic texture_high 31 (1–6 kHz
raw kurtosis 17 vs real 5.3) — the radiation edge term (55% sample-difference) is
clicky and the body low-pass is a gentle 1-pole; softening it is a shared-filter
change that needs a Ninja IR rebuild (the +13 dB at 150 Hz line is still unproven).
Both are filed as follow-up, not forced here. `win3` is unstable and was not tuned on.

### Retired exhaust IR picker (2026-11-17)

The Sound tab previously had an `Exhaust IR` picker: `Automatic (from the pipes)` or any WAV in `res://assets/ir` (`scripts/audio/ir_library.gd` lists them; drop a 16-bit 44.1 kHz WAV there and it appears). The choice writes `EngineSpec.exhaust_ir_path` and takes effect while the engine runs (`EngineSound.apply_levels` reloads the IR when the path changes); a chosen IR plays wet only with the unit-energy gain, Automatic keeps the old mix. The preset's own `exhaust_ir_path` is what the picker shows on loading it. The choice is kept per preset with the other Sound values (`sound_tuning.gd`, key `exhaust_ir_path`).

Bug found and fixed while adding it: the tuning was saved on every panel change, including the ones fired while the panel was built and a preset was loading, so a Ninja 300 entry holding the panel defaults was written and then restored over the preset's own `snd_rasp`, `snd_valvetrain` and IR. It is now saved only when `ControlPanel.sound_changed()` says a Sound control differs from the baseline the preset (and any saved tuning) set, and "tuned" is measured against the preset's own values, not the panel defaults. Tests: `tests/unit/audio/ir_picker_test.gd`, `sound_tuning_panel_test.gd`.

## The Cbr, Cbr2 and Vario recordings (2026-11-18)

`reference_sounds/my_recordings/Cbr.m4a_mpeg_mono44100.wav` (38.9 s), `Cbr2...` (47.5 s), `Vario...` (38.9 s). Each is a start-up: a quiet stretch with clicks and handling noise (0 to 15.3 s, 0 to 40 s, 0 to 22.5 s), then the engine running. Mic position, and which bike is which, are not recorded; the owner described Cbr and Cbr2 as a CBR150R K45R with a stock pipe.

- **Engine speed** (period of the 50 to 400 Hz envelope, rpm = 120 / period for a single): steady idle Cbr 1,587, Cbr2 1,643, Vario 1,569 rpm (the K45R preset's 1,200 is an estimate, and the sim settles at 1,113). Throttle blips to about 2,500 to 3,500 rpm in Cbr (about ten of them from 22 s), up to about 4,000 in Vario; no clip goes anywhere near high rpm, so none says anything about the exhaust at high speed. A harmonic-comb tracker gave 9,000 to 13,000 rpm for all three because it locked onto the broad 60 to 130 Hz band: not used.
- **Spectrum at idle** (octave bands from 63 Hz, dB re the loudest): Cbr 0 / -4.0 / -16.3 / -26.0 / -22.4 / -27.6 / -29.6, Cbr2 0 / -1.9 / -12.1 / -22.8 / -18.9 / -24.3 / -26.2, Vario 0 / -7.7 / -13.2 / -13.1 / -16.5 / -20.2 / -23.0 (centroids 155, 196 and 332 Hz). The two CBR clips have spiky pulses (kurtosis 5.3 and 7.1 in 40 Hz to 1 kHz); the Vario's high band is noise-like (1.4).
- **The narrow lines.** With the engine off, all three clips have narrow lines near 145 (144.7 in Cbr and in Vario), 162, 200, 242, 462, 570 to 615 Hz, about 55 dB below full scale. The Ninja 300 clips' quiet tail has the same set (141, 200, 246, 296, 450, 567, 614 Hz). With the engine running at idle (39 to 42 dB above that floor) none of the new clips shows narrow lines (prominence under 8 dB), where the Ninja's running clips show them at 11 to 26 dB. So the series is not a general feature of these recordings, and an ambient level 40 dB under the engine cannot explain the Ninja's 26 dB prominence; but the coincidence of frequencies is unexplained, and the Ninja IR's +13 dB at 150 Hz stays unproven as exhaust until the Ninja is recorded with the engine off in the same place.
- Regular clicks every 0.86 s (70 a minute) from 29.5 to 39.5 s in Cbr2 before the engine catches: starter cranking at about 140 rpm or an indicator relay; not decided.

Actions in each take, with the owner's own labels (2026-11-18, later; this replaces two earlier versions of this paragraph that mislabelled the Vario). Each take is a sequence of actions. The owner's account: the high-pitched "weeee" is the bike's sound when the key is turned to ignition (key on); in the Vario the first 8 s are the throttle-slam sound being shown, the engine is started at 22 s, 26 to 27 s is "the exhaust sound", and it is switched off at 35 s.

- Key-on whine: a tone of about 3.1 kHz with harmonics at 6.2 and 9.4 kHz and a ladder of lines spaced about 145 Hz at 1 to 1.6 kHz (Vario 1,163, 1,303, 1,448, 1,593 Hz), steady in pitch, 2.0 to 3.8 s long, 21 to 28 dB under the idle (about -34 to -41 dBFS). Cbr 11.1 to 14.9 s; Cbr2 three times (9.6 to 11.5, 17.4 to 19.4, 22.2 to 24.1 s); Vario 12.6 to 15.5 s. The sim has no sound for it.
- Cbr: throttle slams (broadband clicks, centroid 8 to 12 kHz, peaks near full scale) every 1.0 to 1.6 s from 1.9 to 8.4 s, one more at 11.8 s; key on 11.1 to 14.9 s; start 15.4 s (starter-like clicks), catching to 16.4 s; idle 1,600 rpm (10 to 90 percent 1,542 to 1,638) from 16.4 s; about sixteen throttle blips from 22.4 to 37.7 s, 0.3 to 0.9 s each to 2,500 to 3,500 rpm (highest about 3,540 at 33 and 37 s), idle between them.
- Cbr2: clicks and the key-on whine three times up to 24 s; 29.5 to 39.5 s ten regular click bars every 0.86 s (not identified); start at 40.2 s, catching to 41.3 s; idle 1,632 rpm to the end (7 s); no revs.
- Vario: throttle slams (thumps, centroid 6 to 8 kHz) every 1.4 s from 2.1 s; clicks 10 to 17 s; key-on whine 12.6 to 15.5 s; a diffuse noise swell 17.5 to 22 s (not identified: the pulse tracker read 4,000 to 5,500 rpm there, which was this swell, not the engine); the engine starts at 22.5 s (a sharp edge); idle 1,572 rpm 24.4 to 29.2 s; blips to about 3,000 rpm at 29.5 and 31.5 s; from 27 s the sound is 90 percent below 300 Hz and 6 to 8 dB louder than at 23 to 26 s, which fits the phone being moved to the exhaust at about 26 to 27 s; engine off at 34.1 s (level 18 dB lower, then clicks).

The narrow lines near 145, 200, 242, 462 and 570 to 615 Hz that I called ambient (engine-off windows only excluded clicks louder than -34 dBFS, and the key-on whine is quieter) are not all ambient: in the Vario the 144.7 Hz line is present only during the whine (prominence 21 dB) and gone from the engine-off windows without it, while in Cbr 145.3, 200, 242 and 445 Hz remain with the whine excluded and in Cbr2 a weaker set (161, 244, 294, 320, 581 Hz) does. So these lines come partly from the bike's own key-on electrics (fuel pump) and partly from something else; whether the Ninja's series is exhaust, pump or environment is still not decided.

### The start-up sequence against the sim (2026-11-18)

Real (three takes, from the starter engaging to idle): the level jumps at the starter (Cbr 15.3 s, Cbr2 40.0 s, Vario 22.5 s); the first firing pulses follow 0.4 to 0.8 s later (Cbr 15.78 s, Cbr2 40.75 s, Vario 22.91 s) already at about 1,500 to 1,800 rpm (the Vario at about 1,900 to 2,000 for about a second, then 1,590); no flare above that, no undershoot, and idle within 0.5 to 1.5 s of the first pulse.

Sim, K45R preset (`tools/diagnostics/probe_startup.gd`, `startup_metrics.gd`): the first rpm above FIRE_RPM comes 0.03 s after the starter (20 N.m per 150 cc), the engine flares to 3,270 to 3,370 rpm at 0.7 to 0.8 s, falls to about 1,070 to 1,190 rpm and is back within 8 percent of the 1,640 target at about 4.0 s. Tested and not the cause: the starter after the catch (releasing it at 0.45 s gives an identical run, its help fades to zero at 900 rpm), the ECU start boost (START_BOOST_LOG 0: identical), the ECU idle loop (switched off: the flare is 3,420 rpm and the engine settles at 2,600 rpm), the idle air scale (0.25 to 0.55: the flare stays at 2,950 to 3,170 rpm; 0.55 gives a natural idle of about 1,600 rpm but the start then undershoots to 257 rpm). A weaker starter does not slow the catch: at 10, 6 and 4 N.m the engine does not start. What is left is the catch itself: the engine fires while the manifold is still at 75 to 100 kPa and flares on that charge, about ten times earlier after the starter than the recordings show. A change would be to the shared starter, manifold and ECU start model, not to a preset; not made.

### Start-up rework attempt (not shipped)

Tools: `tools/diagnostics/start_baseline.gd` (every preset, or `crank=<N.m>` / `dry=1` cranking traces; `FLY=<x>` scales the flywheel) and `start_map.gd` (manifold pressure and idle air through a start).

Baseline: every preset fires 0.00 to 0.05 s after the starter engages (real takes: 0.4 to 0.8 s). A dry K45R cranks at about 870 rpm (a real single: roughly 250 to 400). Starter torque of 3 to 10 N.m cannot get a 150 cc engine over compression.

Tried: replace the 400 rpm firing gate with a crank-sync gate (the ECU fires after 1,440 deg of crank turn: one cycle to find the stroke, one to draw in the first charge). First firing moved to 0.30 to 0.36 s and the flare shrank on several bikes (Bugatti 2,370 to 1,899 rpm, Aalampour 2,790 to 2,204, AMG 1,861 to 1,488), but the Kawasaki ZX-25R (and SE) then flared to 3,050 rpm, undershot to 600 rpm and stalled (the idle air valve opened too late). A sync angle of 720, 1,080 or 1,800 deg did not cure it. Reverted: the code is as before.
Other levers that did nothing: cranking spark retard (0 to 5 deg up to 2,000 rpm: peak unchanged at about 3,070), the ECU start boost, the idle air scale. A heavier flywheel does cut the flare (K45R, flywheel x2: 3,052 to 2,571 rpm; x4: 2,250), and the K45R's 2.5 kg is an estimate, so the flare is tied to the inertia calibration from the Cbr blips.
Open: the ZX-25R idle loop falls over after a 3,000 rpm flare (idle air 148x at the catch); a start rework needs that loop fixed first (the ECU also has a native mirror in `ecu_model.cpp`).

Idle-loop follow-up (also not shipped). With the sync gate on, the ZX-25R stall is not integrator windup of the spark trim: freezing the spark integral outside the band (AIR_BAND, declared in ecu.gd but unused) changed nothing; freezing the idle-air integral outside the band stopped the stall (ZX-25R settled 3.4 s) but left most other presets sitting 1.4 to 1.5 times above their target (CBR250RR 2,100 against 1,400, Aalampour 1,760 against 1,200, none settled), because a frozen integral cannot pull the valve in. The flare-then-undershoot is the PI loop's damping against a small-inertia engine; it needs a proper loop design (valve slew rate, gains per bike) tested on all presets, not a band. ECU and engine_sim were restored to their previous state.

### K45R stock-pipe IR (2026-11-18)

`assets/ir/honda_cbr150r_k45r_stock_ir.wav`, set as `exhaust_ir_path` in `honda_cbr150r_k45r.json`. Built with `build_ir_from_recording.py` (`IR_SMOOTH=5 IR_MAX_GAIN=30 IR_HIGH_START=7500 IR_HIGH_END=9500`) from the owner's Cbr idle (16.9 to 22.2 s) against the sim's idle body with an identity IR (K45R, rasp default, mic 0.5 m exhaust / 0.95 m engine). The mic spot of the recordings is unknown. Checked with `audio_lab/k45r_similarity.py` on Cbr2 idle, a take it was not built from: core similarity 47 percent with the automatic IR, 64 with this one (ceiling, Cbr against Cbr2: 68). On its own build clip it scores 65. An IR built from Cbr2 scores 72 on Cbr2 but 57 on Cbr, and one built from both clips together 71 and 58, so the Cbr build generalises best. High-band texture stays low (17 to 23 against 73 between the two real takes): the sim's idle 1 to 6 kHz is still clickier than the recordings. Idle only (1,600 rpm); the blips to 3,500 rpm are not checked. `panel_preset_fields_test` now points `SoundTuning.PATH` at an empty file: the owner's saved tuning (Ninja's IR picked for K45R) made it fail.


## Overrun level (2026-12-20)

`EngineSound` used to drop its output gain from 14 to 4.5 (-10 dB) the moment the ECU flagged a fuel cut. The sim already loses the
combustion pulses on a fuel cut, so the gain step counted that loss twice. Measured against the rpm-tracked free-rev decel in stock
clip B (18.7-20.6 s), level relative to the last firing at the same rpm on the way down:

| rpm | 15k | 13k | 11k | 9k | 7k | 5k | 3k |
|---|---|---|---|---|---|---|---|
| Stock B | -2.3 | -5.5 | -12.0 | -17.2 | -16.3 | -19.9 | -19.9 |
| ZX-25R, with the gain step | -16.4 | -17.8 | -19.5 | -22.6 | -24.3 | -25.3 | -22.4 |
| ZX-25R, gain step removed | -7.4 | -8.5 | -10.1 | -13.0 | -14.6 | -15.5 | -12.7 |
| ZX-25R SE, gain step removed | -4.9 | -6.4 | -6.8 | -1.2 | -0.6 | -1.9 | -3.8 |

The step is removed. The SE still rebounds at 9k-5k: that is its `exhaust_reversion_wave` correction, whose weight
`1 - pulse_strength(firing Hz)` (engine_sim.gd) was set at wide open throttle, where the reverse valve flow peaks near 4 g/s; on a
closed-throttle overrun it peaks near 50 g/s. With the correction off the SE falls monotonically (-4.9 ... -12.8 dB). Open.
Stock clips A and B are the same recordings the Chebyshev pulse terms and the valvetrain gain were estimated from, so they are not
an independent check; only the rpm-tracked decel shape above is new.

### Pipe resolution, valve pressure and the heat handover (2026-12-21)

The same recorded valve flow replayed through `ExhaustGas` at finer cells (ZX-25R SE, tail dQ/dt, overrun relative to firing at 9k/7k/5k rpm):
0.24 m -26.5/-18.7/-11.8 dB, 0.015 m -4.7/-7.6/-9.5, 0.00375 m -3.6/-7.2/-9.9. The shipped 0.24 m grid hides most of the overrun. The ratio
settles near 1.5 cm; the absolute level does not (firing still gains about 4 dB per halving).

- Letting the valve see the pipe pressure and temperature moves the ratio by about 2 dB at 1.5 cm, mostly louder. It is not the cause of the loud overrun.
- `GasProperties` counts enthalpy from 300 K and the pipe gas from 0 K, so 300 K gas reached the pipe at 69 K. `Cylinder.pipe_power()` converts it
  (`valve_enthalpy_test`). Correct at 300 K; hot gas stays within 10 % because the pipe's specific heat is constant.
- At 0.24 m the conversion makes the SE's overrun louder below 9k rpm (-6.3/-2.0/-0.3 dB at 9k/7k/5k, was -10.8/-11.2/-8.5): the cold gas had been hiding it.
- Jet mixing noise is zero at zero speed (`ExhaustSound`, the 2.0 floor is gone).

The pipe scheme's resolution is settled and packing is in (`docs/exhaust_wave_validation.md`). Open: what is really inside each stock silencer. The two-stroke counts from 0 K already.

### Ninja 300 reference, physics only (2026-12-21)

No recorded impulse response. Same three clips as 2026-11-17, preset as shipped (stock header, 28 mm insert). Diagnosis only; no game code changed.

Corrections to the notes above:

- The 150 Hz hump is not a fixed resonance. Over 96 windows (1,333 to 1,565 rpm) it moves 0.102 Hz per rpm; rpm-locked would be 0.105. It is the third multiple of the 180 degree
  pair spacing. The humps near 207, 301 and 450 Hz move much less than rpm-locked and may be partly resonant.
- The "engine-off" tail of the light-rev clip is the engine idling at about 1,420 rpm (cycle correlation 0.94), so its lines are not evidence of an ambient source.

| idle, exhaust mic, dB re loudest octave | 63 | 125 | 250 | 500 | 1k | 2k | 4k | third pulse |
|---|---|---|---|---|---|---|---|---|
| recording | -13 | 0 | -9 | -29 | -41 | -44 | -47 | 0.43 |
| sim, free idle (about 21 kPa) | -5 | 0 | -8 | -28 | -53 | -56 | -58 | 0.69 |
| sim held at 1,400 rpm, 54 kPa (braked test, not an idle) | -8 | 0 | -10 | -27 | -48 | -60 | -64 | 0.36 |

- **Idle vacuum.** The sim idles at 21 kPa absolute, so gas rushes into the cylinder when the exhaust valve opens (16 g/s in, 7 g/s out). The 54 kPa row is not a target: holding 1,400 rpm there
  took a 9 Nm brake (3.85 bar MEP), so a free idle cannot sit at that pressure. A Kawasaki service page lists 29.7 kPa of vacuum at idle (depth below atmosphere, model not named), but that is a damped gauge right behind
  each throttle, where the pressure swings, so it is not comparable to the plenum mean. Extra loss moves the idle little: 1 bar MEP is worth about 12 kPa.
- **Leftover-gas heat was counted twice (fixed 2026-12-21, script and native).** The burnt gas already mixes with the fresh charge during the intake stroke, but intake closing added its heat again, about 200 K in the test
  case. That step is gone, and gas that overlap pushes into the port now comes back at its own temperature, not the manifold's (`residual_heat_test`). Ninja idle goes from 20.8 to 22.5 kPa; peak power moves by about 1% or less on
  nearly every preset; the idle sound score does not move (0.9 dB before and after).
- **Exhaust came back cold (fixed 2026-12-21).** Without the pipe solver, gas pulled back in past the exhaust valve was 300 K air counted as burnt gas, dense enough to leave the ZX-25R's cylinder at 253 K when the valve
  closed. It now returns at the temperature the cylinder last pushed out (`Cylinder.port_gas_temp`), in the engine and in the sound's volume flow (`exhaust_return_heat_test`). Burnt share at idle: ZX-25R 0.59 to 0.43,
  CBR1000RR-R 0.71 to 0.56, Ninja 0.45 to 0.32. No port heat loss is modelled; the pipe solver with 600 K walls gives 0.47, 0.58 and 0.35. Idle vacuum gets slightly deeper (Ninja 22.5 to 21.3 kPa) and the Ninja's
  125 Hz to 1 kHz sound error grows from 0.9 to 2.9 dB.
- **Slower burn (2026-12-21, script and native).** A charge full of burnt gas now burns slower: `Cylinder.burn_scale` multiplies the burn length by viscosity^(1/3) x (1/flame speed)^(2/3) (Hires, Tabaczynski and Novak,
  SAE 780232), with the Metghalchi and Keck flame speed. Dilution was only measured to 20%; above that it is extrapolated, and it is steep (x1.5 at 20%, x3.5 at 40%, x7 at the 45% clamp). Burnt share at idle: ZX-25R 0.43
  to 0.33, CBR1000RR-R 0.56 to 0.38, Ninja 0.32 to 0.25; the R1M is still at 0.45. Overlap gas was also counted twice; fixed at the same time.
- **Metered start on every four-stroke.** `sequential_start` (cam sync, metered cranking air, speed lead) is now the default. With the slower burn the CBR1000RR-R stalls after the start flare without it: the idle valve shuts too far,
  burnt gas passes 45% and the burn dies. Without it the ZX-25R also failed one hot restart and the TRX520 failed 6 of 9. The W17 opts out (it idles at 5,000 rpm).
- **Cost and open faults.** Ninja 125 Hz to 1 kHz sound error 2.9 to 4.4 dB. The SE's start peaks near 2,330 rpm where the recording holds about 2,550 (`zx25r_se_response_test`). The blank engine can stall with 4 to 5 degrees of
  retard (`ignition_offset_test`) and the CBR150R burns late 2 s into a start (`two_stroke_combustion_test`). The R1M's burn centre at idle is about 110 degrees after top dead centre, where a real engine would misfire: the misfire
  limit is not applied and the flame speed is extrapolated past 20% dilution. The tests were left as they are. The M276 DE30LA still hunts and stalls on its 4 kg flywheel (it hunted before too); it holds 700 rpm with the sister preset's 8.5 kg, but neither figure is sourced.
- **Highs.** Above 1 kHz the recording pulses with the exhaust; the sim is 12 dB short there because the insert path carries no flow noise. The path without an insert has the opposite fault.
- **Third pulse.** It comes 120 degrees after the second in the recording and near 200 in the sim. Not explained.
- **Geometry.** The recorded bike has an aftermarket full system of unknown make. In the 1.5 cm pipe with a packed can, a can 1.5 times longer and 120 mm wide moves the 125 Hz to 1 kHz error from 7.1 to 2.5 dB,
  so the real dimensions are needed before the pipe can be judged.

## Backfire pops come from the hot pipe wall (2026-12-20)

`overrun_pop` is gone (spec field, the λ 0.55 overrun enrichment, the "Decel Pops" panel toggle, `overrun_pop_test`). A pop is not a feature to switch on: it happens when unburnt charge reaches a pipe hot enough to light it.

- **Pipe wall.** The pipe solver carries a wall temperature per cell: a 1.2 mm stainless tube (ESTIMATE) heated by the gas with Dittus-Boelter forced convection (Incropera eq. 8.60, laminar floor Nu 3.66, Sutherland viscosity) and cooled outside by natural convection (10 W/m²K) and radiation (ε 0.8). Walls start at ambient, so a cold bike does not pop; after a 20 s full-load pull the ZX-25R SE header reaches about 470 K, with a time constant near a minute.
- **One pipe solver.** Only the native solver carries the wall now; `ExhaustGas` passes calls on to it. The exchange uses `sqrt` alone for x^0.8, so every platform's math library gives the same result.
- **Pipe burns on the normal path.** `pipe_burns` now follows `propagate`, not pressure feedback: whenever the gas grid carries the sound it also carries and burns the unlit charge, and the cylinder's valve rule (5 % of its energy injected as a pulse) no longer adds a second bang.
- **Not modelled.** Pulsation-enhanced heat transfer (Caton & Heywood 1981), ram air, and the PAIR secondary-air system.
- **Open.** `backfire_gas_gate_test` reports gd 416 vs native 414 events, identical after the wall math was rewritten and with `pipe_burns` reverted, so it most likely predates this change (a failure on event count is also noted on 2026-12-17). The two-stroke presets (Ninja 150RR, RD350) give an empty dyno curve with or without the wall.

## 2026-12-22 one fixed level for every engine

The mix used to be boosted 14 times and then compressed toward one loudness, so idle played as loud as full throttle and a 150 as loud as a
1000. Both are gone, with the exhaust's own smoothing filters and the fake stereo. The outlet's flow radiates as pressure at 1.8 m, the layers add to it,
and `EngineSound.FULL_SCALE_PA` (30 Pa) turns the sum into the output for every engine. The figure comes from the loudest four-stroke: the
Fireblade peaks at 19.8 Pa in a full-throttle sweep to its redline and the 3D player needs 3 dB of room. `playback_limiter.gd` acts only above that ceiling.

Open:
- The two-strokes have no silencer in the model, so the RD350 reaches 170 Pa and leans on the limiter. No silencer dimensions have a source yet.
- The layer levels (valves, gears, starter, turbo) are estimates carried over unchanged, now read as pascals. The hardest gear clash is set to 1 Pa, an ESTIMATE.
- `sound_pressure_playback` now only chooses the airbox model for the intake noise. It is drawn for a 250 four, so only the two ZX-25Rs use it.
- The layer sliders still work. The rasp and tone sliders are gone, see below.

## 2026-12-22 gas noise from the gas speed, and one engine volume

The rasp was white noise shaped to the pulses, with a level fitted to idle recordings, a mixture term and a slider. It is gone, with the bass and treble shelves
(`sound_tone.gd`), the noise multiplied onto the intake, and the `snd_rasp` values of three presets. The schema still accepts the old keys, and saved tunings and builds load without them.

`ExhaustSound` now adds the noise of the gas leaving the pipe, from its speed U (tail flow over outlet area A):
`W = rho0 A U^3 (K6 M^3 + K8 M^5)`, `M = U / 343`.
- K8 = 3e-5: free jet mixing, U^8. [von Glahn, NASA TM X-68059](https://ntrs.nasa.gov/api/citations/19720017061/downloads/19720017061.pdf): data 3e-5 to 6e-5, no effect of jet density from ambient to 2,460 R.
- K6 = 8.5e-6: the lip of a plain pipe, U^6, which leads below about 180 m/s. Set from the 2 inch pipe in [Gordon, NASA, fig. 4](https://ntrs.nasa.gov/api/citations/19690002231/downloads/19690002231.pdf).
  `sound_levels_test.gd` plays the model at four of his speeds: 70.0, 79.5, 100.3 and 121.8 dB against 70, 80, 99 and 121.5 read off the plot.
- Spectrum: the fine-scale shape G of [Tam, Golebiowski and Seiner, AIAA 96-1716, eq. 6](https://ntrs.nasa.gov/api/citations/19970011091/downloads/19970011091.pdf), as three one-pole filters. The peak is put at f D / U = 0.2.

Open:
- ESTIMATE: each instant of the pulsing outflow sounds like a steady jet at that speed, equally loud in every direction. No measurement of a pulsing tailpipe was found.
- Every four-stroke preset has the same 56 mm tailpipe, from a 150 to a 16-cylinder. The noise goes with the 6th to 8th power of speed, so a small bike with a real, smaller outlet would hiss far more. No outlet sizes have a source yet.
- Noise made inside the silencer (baffles, perforated tube) is not modelled. Gordon shows it goes with the cube of the pressure drop across the obstruction.
- The two-strokes get none: their expansion chamber ends without a tailpipe or silencer.

`Engine volume` in the pause menu's Options (-20 to +30 dB, default 0) scales the engine, the throttle clank and the gear clash together, before the limiter. The dash sound meter ignores it.

## ZX-25R recordings against the sim (2026-12-23)

Seven recordings were compared with the ZX-25R SE at the same rpm. The harmonics are close. Between them the real bike has far more sound: 41 % of the energy
at a steady 11,300 rpm against 1 % in the sim. It is Gaussian, with about 3 dB of swing over a firing.

Tried and removed the same day: random noise for the engine casing, at the level in EPA 550/9-74-001A. It closed most of the gap on paper (33 %) and the owner
rejected it by ear as fake. Do not fill this gap with a noise generator; it has to come out of the simulated engine.

Open:
- The valvetrain, mechanical and structure layers kept levels set for a full scale of 1 when the mix went to pascals, so they play 29.5 dB lower than they were set.
  Those levels were set by ear, so converting them back would not make them right.
- The intake reads 57 dB(A) at 1.8 m at full throttle near the redline; the EPA report's typical figure is 97.5. The airbox dimensions are estimates.

### Intake duct (2026-12-23)

The air drawn through the ZX-25R SE's throttles was recorded in a full-throttle pull and sent through a duct with pipe waves (box as an air spring, open unflanged mouth)
instead of the 3 cm stub `airbox_acoustics.gd` had. dB(A) at 1.8 m:

| rpm | Exhaust | Intake now | Wave duct, 50 mm x 0.55 m, 1.9 L box | No airbox (upper limit) |
|---:|---:|---:|---:|---:|
| 6,440 | 96.7 | 73.4 | 78.5 | 92.8 |
| 9,690 | 100.6 | 75.6 | 98.7 | 95.3 |
| 12,930 | 100.1 | 78.9 | 86.3 | 103.1 |
| 16,170 | 101.0 | 66.6 | 78.9 | 95.0 |

- The waves give a howl where the firing note meets the duct's resonance. Its rpm and strength follow the duct and box size, and no source gives them for this bike. The drawn duct
  is about 0.79 m long and 28 mm wide, an estimate; the 0.55 m, 50 mm and 1.9 L above are trial values.
- In the game since the same day, for the two ZX-25Rs, with those trial sizes at the owner's choice (ESTIMATES; the box formula gives 2.05 L). `airbox_acoustics.gd` solves the duct as two travelling waves and
  agrees with the exact line equations within 1.4 dB from 100 to 1,200 Hz (`live_tail_test.gd`). The full mix changes by +1.5 dB near 9,700 rpm at full throttle and by at most 0.6 dB elsewhere. The drawn duct was not resized.
- Replace the sizes when someone measures a bike: duct length and inside width, box length, width and height.
- At 12 % throttle the plates choke the pulses: the firing note is 34 dB at 11,300 rpm even with no airbox, so the intake does not explain the part-throttle recordings.
