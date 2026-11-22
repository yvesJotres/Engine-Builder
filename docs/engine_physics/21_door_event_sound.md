# 21 — Door event sound: open and close as mechanical transients

Owner: physics. Code: `scripts/audio/door_sound.gd`. Gate: `tests/unit/audio/door_sound_test.gd`.
Written 2026-11-22 alongside the synth. Evidence/feedback audio, not the exhaust solver's output; same rules as
`dog_clash_sound.gd`: deterministic, DC-free, peak-limited below 0 dBFS.

## The model

A hinged door is a sequence of mechanical events, each a short forced transient. No continuous source exists between
events, so the render is a sum of decaying responses scheduled on a timeline — the same construction as the dog-ring
clunk (`DogClashSound._render_engage`), not a looped sample.

**Open** (1.70 s):
1. Handle turn: two metal clicks (spindle slack take-up, then handle stop). Damped inharmonic pair, ~2–3.6 kHz,
   τ ≈ 6–8 ms. A click is a broadband impact into the handle's own modes; the 1 ms attack keeps it finite at 44.1 kHz.
2. Hinge creak: stick-slip friction at the pin/barrel interface. Slip rate follows swing speed (zero at both ends,
   peak mid-swing); each slip rings at 620–880 Hz with τ = 12 ms plus low-level friction hiss. Slip schedule is the
   inverse of C(u) = (u − sin 2πu / 2π)/0.5, i.e. integral of a sin² speed profile — [D], checkable by hand.
3. Full-travel check: soft 140 Hz thud, τ = 25 ms, no panel ring (the stay absorbs the leaf's kinetic energy).

**Close** (0.60 s):
1. Latch tongue tick at 20 ms (light, pre-contact).
2. Leaf-to-frame impact at 100 ms: 70 Hz structural thud (τ = 45 ms) + panel bending modes 95/180/340 Hz
   (τ = 90/55/30 ms). Severity scales the thud more than the ring: a slam excites the stop, not just the leaf.
3. Striker snap at 145 ms: bright click, 2.1/3.4 kHz, τ = 7 ms.
4. Seal settle: 55 Hz relaxation under the compression seal, linear fade to zero by 420 ms.

Post-processing identical to `DogClashSound`: subtract mean (DC gate), then scale only if peak > 0.89 (headroom gate).
A final 5 ms linear fade to zero kills the buffer-edge step that DC removal otherwise leaves (it failed the
no-ringing-past-end check at ~1e-7 energy before the fade).

## Confidence and gaps

- Event ordering and the stick-slip mechanism: [T] standard tribology of hinges/latches; structure is physical.
- **All frequencies, decay times and timings are ESTIMATEs.** No door recording or modal test is sourced. They are
  order-of-magnitude values for a domestic wood/composite leaf (~0.8 × 2.0 m) on steel hinges, chosen to be plausible,
  not measured. This is the same status as `DogClashSound.PARTIALS` ("ESTIMATE … not sourced").
- Modelling gap: no room response. In a garage the close would carry early reflections; adding them needs a measured
  or simulated room IR and is out of scope until one exists. The dry transient is the honest deliverable.
- Intensity ∈ [0,1] maps to effort/severity; it is an input knob, not a measured force.

## Gate

`tests/unit/audio/door_sound_test.gd` checks: bit-identical repeats, finite samples, peak ≤ 0.89, |DC| < 1e-4,
non-silence, dual-mono channels, energy present in each scheduled window (handle/creak/check; impact/striker),
no ringing past the declared end, hard close louder than soft, open ≠ close.

Render + spectrogram evidence: `tools/diagnostics/out/audio/door_open.wav`, `door_close.wav` and their `_view.png`
(gitignored), produced via `tools/diagnostics/audio_lab/render_door.gd` + `audio_lab.py plot --max-hz 8000 --win 512`.