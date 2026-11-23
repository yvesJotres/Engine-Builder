# Sound layers: physical basis and status

The procedural sound is a set of layers added under the exhaust. Each layer is now driven by the engine's
geometry, running state or a per-preset hardware field instead of a single hardcoded number. Defaults are
documented estimates; a preset can override any field.

## Layers

| Layer | Physical source | Formula / behaviour | Status |
|---|---|---|---|
| Valvetrain | Poppet valve seat impact and cam-chain rattle | Each valve event at its real intake/exhaust open and close angle, per cylinder, from `SoundContext.cylinder_phase_deg`, is an impulse into three damped resonators (the head's modes), so the sound is linear in the events. The impulse size is the valve's speed through the 0.050 inch checking lift (from the engine's own lift curve), which goes with rpm, times the valves seating together; it rises with rpm up to the redline. Chain rattle remains a separate noise texture. | Resonator frequencies (1.5, 2.45, 4 kHz) and ring time (1 ms) are estimates; the absolute level is one anchor constant (`ANCHOR`), matched to the previous model's rms at 12000 rpm on the ZX-25R, not derived. The rise of impact with valve speed is physical reasoning, not checked against a recording. Per-bike chain tension is not measured |
| Mechanical | Primary gear mesh, bearing/structure rumble, 2nd-order torsional harmonic | Mesh `rpm/60 * primary_crank_teeth`, a tone plus its 2nd harmonic (periodic forcing); fixed 400 Hz structure mode excited by rpm-scaled noise; primary whine has a load floor. The per-tooth noise click was removed: a gear mesh is periodic forcing, so noise on every tooth had no physical basis, and it was the idle hiss (it doubled the share of energy above 1 kHz in the ZX-25R idle). | ZX25R uses 30T (87/30); other tooth counts are defaults. The rumble's rpm^0.7 scaling, the 400 Hz mode and the load floor are by-ear estimates |
| Driveline | Gearbox mesh, chain link impacts, gear-change clunk, dry-clutch rattle | Gear mesh `(rpm/primary_ratio)/60 * gearbox_input_teeth`; chain `wheel_rps * rear_sprocket_teeth`; rattle only when `dry_clutch`. | Tooth counts and clutch type are defaults unless the preset sets them |
| Turbo | Compressor blade-pass tone, wastegate flutter, diverter blow-off | `compressor_speed_rpm/60 * turbo_blade_count`; boost sets the level. Only for a turbo, not a blower. | Uses the simulated shaft speed; map-less engines use a documented fallback |
| Supercharger | Roots lobe mesh or centrifugal impeller blade pass, plus drive-gear mesh | Roots `rpm/60 * drive_ratio * lobes`; centrifugal `rpm/60 * drive_ratio * blades`; optional two-speed shift and gear tone. | H2R is centrifugal, two-speed (drive ratios estimated); no wastegate/blow-off |
| Starter | Commutator segment brush ring, pinion rattle, compression modulation, relay click | Segment rate `rpm/60 * starter_reduction * starter_segments`; one pinion burst per crank turn; compression cycles per cylinder. | Reduction and segment count are per-spec; defaults remain estimates |
| Dynamo | Alternator rotor pole/slot passing | `rpm/60 * alternator_drive_ratio * alternator_poles` | Default is crank-mounted 1:1, 12 poles; per-bike poles are estimates |
| Knock | Bore-direction combustion resonance | `f1 = 900000 / (PI * 0.5 * bore_mm)` Hz; `f2 = 1.58 * f1`; per-engine override. | 50 mm ZX25R ~11.46 kHz; 81 mm Panigale ~7.07 kHz |
| Electric compressor | Electric compressor blade pass | `compressor_speed_rpm/60 * compressor_blade_count` in `EngineSound`; load-based pitch is only a fallback. | Uses the simulated shaft speed |

## Per-engine fields

`EngineSpec` adds `primary_crank_teeth`, `gearbox_input_teeth`, `rear_sprocket_teeth`,
`alternator_drive_ratio`, `alternator_poles`, `starter_reduction`, `starter_segments`,
`turbo_blade_count`, `compressor_blade_count`, `supercharger_type`, `supercharger_drive_ratio`,
`supercharger_high_drive_ratio`, `supercharger_shift_rpm`, `supercharger_lobes`,
`supercharger_blades`, `supercharger_gear_teeth`, `dry_clutch` and
`knock_frequency_hz`. They are optional; defaults preserve the old sound except where a formula was
clearly wrong.

## Sources

- Gear-mesh frequency is tooth count times shaft speed: [OSTI, planetary gear vibration](https://www.osti.gov/biblio/7368821).
- Knock frequency baseline `900/(pi * 0.5 * bore_mm)` kHz: [HP Academy](https://www.hpacademy.com/forum/webinar-questions/show/083-understanding-knock-1), [JP2006022648A](https://patents.google.com/patent/JP2006022648A/en).
- Turbo blade-pass order: [US8696316](https://patentimages.storage.googleapis.com/b2/50/9f/1e2e8c8dae27a2/US8696316.pdf).
- Alternator pole/slot order: [US6424073](https://patentimages.storage.googleapis.com/45/ae/02/c8ef223f17a21a/US6424073.pdf).
- Valve event timing comes from the EngineSpec cam fields, the same ones the cylinder model uses.


## Exhaust body

The convolution impulse response is no longer shared between stock bikes. `EngineSound._load_ir()` takes the
recorded base (`mild_exhaust.wav` with a muffler, `sharp_01.wav` without) and runs it through
`ExhaustIr.modify()`, which adds early reflections, quarter-wave pipe resonances and a displacement-dependent
diffuse tail from the actual `ExhaustLayout` and engine spec. The result is cached by base path plus a full
pipe-geometry/spec fingerprint.

This is a geometry-derived body, not a measured impulse response. A measured per-bike IR still wins through
`EngineSpec.exhaust_ir_path`. Per-engine exhaust bodies are verified by
`tests/unit/audio/exhaust_ir_test.gd` and the CBR150R/ZX25R/R1M exhaust-only renders in
`tools/diagnostics/out/audio/`.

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

### Exhaust IR picker (2026-11-17)

The Sound tab has an `Exhaust IR` picker: `Automatic (from the pipes)` or any WAV in `res://assets/ir` (`scripts/audio/ir_library.gd` lists them; drop a 16-bit 44.1 kHz WAV there and it appears). The choice writes `EngineSpec.exhaust_ir_path` and takes effect while the engine runs (`EngineSound.apply_levels` reloads the IR when the path changes); a chosen IR plays wet only with the unit-energy gain, Automatic keeps the old mix. The preset's own `exhaust_ir_path` is what the picker shows on loading it. The choice is kept per preset with the other Sound values (`sound_tuning.gd`, key `exhaust_ir_path`).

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
