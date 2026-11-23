# 25 — Structure-borne combustion noise (engine-block radiation)

Status: model + calibration for the Ninja 300 engine-mic match (t_545e667e).
Owner: @physics. Code: `scripts/audio/layers/structure_layer.gd`.

## What the recording shows

The owner's Ninja 300 idle, mic 0.15 m from the block (`ninja-300-idle-engine.wav`,
0.1–1.85 s), has **83% of its energy below 300 Hz** and that low band is
**noise-like**: excess kurtosis of the 40–300 Hz bandpassed signal ≈ **−0.03**
(raw ≈ 3, i.e. Gaussian). The 40–1000 Hz metric band raw kurtosis is **3.23**.
The shipped sim's engine-mic low band is instead **spiky** (40–1000 Hz raw
kurtosis **5.02**): it is dominated by deterministic firing pulses leaking from
the exhaust bus plus the mechanical layer's bearing rumble, with no broadband
structure-borne source. That kurtosis gap is the `texture low` = 67 anchor, and
the missing 40–300 Hz noise-like energy is part of the `overlap` = 60 anchor.

## Physical model

Combustion forces the block; the block radiates. The rapid cylinder-pressure
rise during combustion (`dp/dθ`) is a **broadband** excitation. It drives many
overlapping low-order block / mount modes; their superposition, plus
cycle-to-cycle combustion dispersion, makes the radiated near-field pressure
quasi-stationary and **noise-like** in 40–300 Hz rather than a clean impulse
train. This is the classic combustion-noise signature (Priede): it dominates
engine noise at low-to-mid speed, is broadband, and scales with load and speed.

Sources (see `13_sources.md` for the canonical list):
- Priede, T., ISVR Southampton — "Noise of automotive engines" / Austen &
  Priede, SAE 690451 (1969): combustion noise is broadband, load- and
  speed-dependent, dominant at low rpm; the pressure-rise spectrum is broadband.
- Heywood, *Internal Combustion Engine Fundamentals* (1988), engine
  noise/vibration chapter: combustion-induced noise from rapid pressure rise,
  structure-borne radiation through the block.

The model is a **synthesis**, not a measured transfer function: the block's
modal density and radiation efficiency are not measured for this engine. The
band (40–300 Hz), the noise-like carrier, the firing-locked envelope and the
load/speed scaling are the physical content; the absolute level is one
calibrated constant, anchored to the recording (below). This is stated as an
estimate, not a derived absolute.

## Equations

Per audio sample, at rate `R = 44100`:

1. **Carrier** — seeded white noise `w[n]`, band-shaped to the block's low-order
   radiation band: a 3-pole low-pass at `f_lp = 250 Hz` (18 dB/oct) cascaded with
   a 1-pole high-pass at `f_hp = 45 Hz` (6 dB/oct). The result `b[n]` is a broad
   hump peaked ~100–200 Hz, noise-like (Gaussian fine structure).

2. **Combustion envelope** — firing-locked, shallow AM over a continuous floor.
   For each cylinder a combustion event sits at firing TDC (`phi = 0 mod 720`),
   placed from `SoundContext.cylinder_phase_deg` exactly as the valvetrain layer
   places valve events. A state `c[n]` decays with `τ ≈ 4 ms` and is re-excited at
   each fire:
   `c[n] = c[n-1]·e^(−1/(τR)) + Σ_fires δ[n−n_fire]`.
   Envelope `e[n] = (1−d) + d·clamp(c[n],0,1)`, modulation depth `d = 0.35`.
   The shallow depth keeps the raw kurtosis near 3 (the recording's Gaussian
   low band) while tying the energy to the firing cycle (helps `cycle`).

3. **Level** — `L = A · F(load) · S(rpm) · fade(fire_time)`:
   - `F(load) = f0 + (1−f0)·load`, `f0 = 0.40`. At closed-throttle idle the
     sim's manifold `load` is ~0, but combustion still produces force (idle IMEP
     overcome friction); `f0` is that idle floor. Estimate.
   - `S(rpm) = (rpm / 1400)^0.6`, capped at 3. Combustion-noise amplitude rises
     with speed (more cycles/s, faster pressure rise); exponent 0.6 is a mild
     Priede-like scaling, estimate.
   - `fade` smooths in over 1.5 s after firing (no catch sweep), as the other
     rpm layers do.
   - `A` is the one free level constant, anchored so the layer's 40–300 Hz rms
     matches the recording's structure-borne share (calibration in
     `docs/physics-validation.md`, t_545e667e row).

4. **Output** `y[n] = b[n]·e[n]·L`, soft-limited to the layer contract
   (nominal peak ≤ 0.2 at the loudest). The bank gain scales it; it is added to
   the **engine-mic bus only** (EngineSound adds `layer_mix` to `direct`, scaled
   by `_mic_engine`), which is where structure-borne block radiation belongs.

## Assumptions / limits

- Band edges (45/250 Hz), depth 0.35, `f0`, the rpm exponent and `A` are
  estimates anchored to ONE recording through ONE phone; they carry that
  phone's and room's response. Not portable as absolutes.
- The carrier is stationary noise; real combustion noise has cycle-to-cycle
  dispersion the sim already models in the exhaust pulse (doc 24). The layer
  does not re-read that dispersion; its shallow firing AM is the cycle link.
- No sharp block resonance is synthesised: the real engine-mic 160 Hz line is
  the exhaust firing resonance radiating from the header, already in the exhaust
  bus, not a structure-borne mode. Adding a sharp mode here would double it.
- Silent when not running / rpm < 1; deterministic (fixed seed); continuous
  filter state across blocks.

## Calibrated result (t_545e667e, current capped-CCV tree)

Bank gain `GAIN_STRUCTURE = 1.0` (`layer_bank.gd`), layer `ANCHOR = 0.16`.
Measured with `tools/diagnostics/audio_lab/similarity.py` (canonical 3-mic rig,
determinism verified: two idle-eng renders bit-identical, SHA256 `827573d6…`):

| metric (idle engine-mic) | before | after | real target |
|---|---|---|---|
| CORE | 65.3 | **67.6** | 86 (real-vs-real ceiling) |
| texture_low (40 Hz–1 kHz) | 67.0 | **93.1** | — |
| 40–1000 Hz raw kurtosis | 5.02 | **3.64** | 3.23 |
| overlap | 59.9 | 55.3 | — |

Idle exhaust-mic CORE 65.9 → 65.9 and light-rev 82.9 → 83.0 (no regression; the
layer feeds the engine bus only). Mean core 71.4 → **72.2**. Audio gate: all
three renders peak ≤ −3.65 dBFS (no clip), |DC| ≤ 0.002.

**Residual overlap limit (structural, not a gain fix).** The real engine-mic puts
**41% of its energy at 160 Hz** — the exhaust firing resonance radiating from the
header. The sim models exhaust radiation as a single tailpipe point source ~0.81 m
from the engine-side mic, so the distributed header radiation never reaches the
engine mic (sim 160 Hz ≈ 22%). The broadband structure layer dilutes that line
further, so overlap falls as the layer gain rises even while texture_low climbs.
Closing overlap needs a distributed header-radiation model (or a measured
engine-side IR), not a louder structure layer. Gain sweep: CORE peaks at gain
≈ 1.0; texture_low saturates ~93 while overlap falls monotonically. `win3` is an
unstable metric (24-pt swing from a 0.01 valvetrain-gain change) and was not
optimised on.