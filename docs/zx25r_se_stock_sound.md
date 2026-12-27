# ZX-25R SE stock sound and neutral response

The stock comparison uses the Indonesian 2020 SE preset. The two phone videos
are stock references supplied by the player. Neither identifies the exact ECU,
temperature or microphone processing. The modified 2023 exhaust and flyby
were listened to separately and excluded from the stock measurements.

## Pressure playback

The SE preset now plays the sum of the radiated tailpipe and airbox flows.
The exhaust mesh uses the drawn pipe lengths with cells up to 60 mm long.
The airbox uses a cavity and a wave duct driven by the net flow through the
throttles and idle bypass. Its dimensions are estimates from the game
geometry. Filter loss, ram-air duct flow and combustion vibration radiated
through the engine casing still need physical models or measurements.

The game converts pressure at 1.8 m at a fixed 8 Pa per digital unit. The
final sample guard leaves headroom for the 3D player's near-field gain.
Pressure playback bypasses tone controls, compression, generated noise
and the modeled sound effects, including the separate starter layer.
The motor still turns the engine during cranking and the resulting gas
flow is audible.

In 3.5-second settled idle excerpts, the current model measured −50.4 dBFS
RMS at 1.8 m and put 0.22% of its 20 Hz–10 kHz energy in 630–1,600 Hz.
The two phone clips put 11.47% and 13.62% in that band. Their absolute
levels depend on the phone and mic placement. The idle listening reel
uses offline RMS matching. The revised model is cleaner and still lacks
the stock midrange.

The idle firing note is near 50 Hz. The fourth and fifth orders measure
−14.6 and −16.3 dB relative to that note. The two stock clips span
−16.2 to −10.1 dB for the fourth and −21.2 to −15.9 dB for the fifth.

## What the phone recorded

The first stock video, “Kawasaki ZX25R stock exhaust”, catches near 6.1 s.
The second, “Zx25r stock exhaust #zx25r #zx25rsound”, shows the analog dash
at startup and the exhaust during three blips. Both rise to roughly 2,500–2,600
rpm, then take several seconds to approach 1,500 rpm. The second video's
14–22 s interval is the comparison excerpt.

An even-firing inline four has two combustion events per revolution. Multiply
the firing frequency in Hz by 30 for rpm. Follow the harmonic family since the
second harmonic near 103 Hz can exceed the firing note near 51 Hz at idle.
The tachometer is out of frame during the blips. The estimates below use
spectral peaks and are approximate. No clip is played by the simulator.

## Intake and gear whine

On the ZX-25R SE the crank gear has 30 teeth. At a sustained 16,500 rpm
that puts the tooth-passing frequency at 8,250 Hz and the firing note near
550 Hz. Short blips alone missed the sustained whistle. The game now
radiates the intake from the rate of change of the total mouth volume
flow. The simulator already accounts for the throttle plates and bypass.
The pressure calculation negates inward flow, converts the per-cylinder
average to a sum and smooths gas-step edges with two low-pass stages.
The airbox transmission and turbulence strength are estimates.

Gear whine and valve impact levels are lower. The mixer accounts for how
much audio is still queued when placing the valve and combustion events.
This keeps a second chunk of the same frame from repeating the first
chunk's events. The intake slider now defaults to 1.0 with this pressure
model. The player's saved levels still take precedence.

In the first wide-open burst of two Windows captures, the strongest peak
moved from 8,391 to 551 Hz. The 7.5–9 kHz share fell from 34.8% to 1.2%.
The 300–650 Hz share rose from 10% to 46%. Both measurements used
2.49–3.22 s after the first audible sample at the original 48 kHz.
The stock recordings have no sustained limiter hold. The full-throttle
limits flag excessive whine and overly pure tones. The stock blips are
checked separately for spectral balance and loudness.

## Running engine and starter balance

The first gas-solver mix sent pascals straight to the digital output. The
starter already had a strong playback level. Independent peak matching hid
the drop after the engine caught. These are raw mono RMS levels in dBFS,
measured before the listening copies are made.

| Source | Starter | Idle | Blip 1 | Blip 2 | Blip 3 | Coast |
|---|---:|---:|---:|---:|---:|---:|
| Stock B | −23.2 | −17.3 | −12.8 | −16.8 | −14.8 | −30.6 |
| Previous live mix | −23.8 | −41.9 | −36.0 | −34.5 | −31.3 | −40.9 |
| Revised live mix | −24.1 | −19.5 | −16.5 | −16.5 | −14.1 | −27.7 |
| Revised Audio Lab | −25.8 | −21.2 | −17.4 | −18.0 | −14.9 | −32.2 |

Compare the difference from cranking within each take. The phone's gain
is unknown. In the revised live run, the third blip rose 10 dB above cranking
and coast fell 3.5 dB below it. The recording gives +8.3 and −7.5 dB.
The live first blip is still relatively quiet and coast remains louder than
the reference. The following spectral measurements predate the balance fix.

## Live gas solver and stock audio regression check

The game advances gas through the pipe layout and radiates the change in
tail volume flow. The recordings only enter the local analysis. Later sections
on the IR picker, leveller and half-step port monitor describe older versions.

The original live render lost most of the texture above the firing note.
The new estimate uses total outlet speed, including steady flow, to drive
the strength of turbulent mixing. Fluctuations follow the instantaneous
radiated pressure and an 8 ms moving power estimate. The 2 m/s transition,
450 Hz and 4.15 kHz filter corners, scattering gains and valve impact mix
are estimates. The pipe solver does not resolve individual turbulent eddies.
Combustion vibration now follows the firing offsets within each audio block,
rolls off above the low-order band and decays during fuel cut.

Each entry below gives the energy share at 5–10 kHz followed by the median
strongest-bin share at 200 Hz–10 kHz, in percent. Both game columns use the
live gas path in the Audio Lab at 2,400 physics steps/s.

| Stock B excerpt | Phone | First live render | Revised live render |
|---|---:|---:|---:|
| Idle | 0.8 / 3.1 | 0.0 / 15.5 | 1.2 / 2.7 |
| First blip | 2.7 / 12.8 | 0.0 / 28.0 | 4.3 / 12.4 |
| Second blip | 6.6 / 7.4 | 0.2 / 23.7 | 4.6 / 14.4 |
| Third blip | 5.8 / 11.7 | 0.3 / 25.5 | 5.7 / 12.6 |
| Crest | 11.9 / 7.5 | 0.3 / 20.9 | 5.8 / 11.3 |
| Coast | 8.6 / 9.7 | 0.2 / 19.8 | 2.5 / 18.1 |

The mean band distance fell from 54 to 28 percentage points. For each row,
sum absolute differences in energy share across eight bands and divide by
two. Average the six rows equally, including the crest within the third blip.
This measures spectral balance on the calibration clip. The first blip has
too little second harmonic, the crest lacks treble and the coast remains
too tonal. The phone's gain and filtering are unknown.

Two 17 s Windows WASAPI captures used the same throttle inputs at Fast
physics (1,200 Hz). Both averaged 60.1 fps with zero playback skips, starved
frames or dropped input. Both reached about 16,790 rpm. Live third-blip
treble measured 7.2–7.4% and the strongest bin 10.4–10.7%. In the second
capture, mean band distance was 27.2 points. Game timing varies with frame
rate. A 53 ms interruption during an earlier run led to increasing the
playback reserve from 1,536 to 2,560 samples, adding 23.2 ms at 44.1 kHz.

The short start has 40.6% and 41.3% in the two motor bands, compared with
37.9% and 42.2% on stock B. For stock A, use 0.25–0.92 s from the start at
4.99 s and delay simulated ignition to 0.96 s. The long crank gives 42.2%
and 37.7% against 43.7% and 19.9%. The excess upper band remains unresolved.
The test limits guard against regression and allow these known differences.

Run `py -3.12 tools/diagnostics/audio_lab/check_stock_sound.py` for fresh
renders, comparison WAVs and spectrograms. See the
[Audio Lab](../tools/diagnostics/audio_lab/README.md) for the input files.

## Starter motor follow-up

The ZX-25R SE now simulates a rotor independently of the crank. After the
relay closes, motor torque falls with speed. The clutch shares angular
momentum when the rotor catches up and releases when the crank outruns it.
An estimate of the clutch load drives gear chatter. Brush impacts excite
resonances near 1.52 and 2.95 kHz. Other presets share the sound layer and
retain their existing starter torque model.

The [motor characteristic](https://www.maxongroup.com/medias/sys_master/root/8815460712478/DC-EC-Key-Information-14-EN-42-50.pdf#page=1)
is approximated by a straight line between stall torque and free speed.
The time constants are estimates from listening and measuring the stock
clips. Allow 25 ms for contact, 45 ms for unloaded run-up and 90 ms for
spin-down. Power cuts once the running engine reaches idle speed. These
values and the control strategy have no factory verification.

The main scene was exercised at 60 fps with Fast physics. From 150–320 ms
after the button press, 40% of the game signal energy fell in 800–1,800 Hz
and 40% in 1,800–3,700 Hz. The shorter phone clip gave 38% and 42% starting
at 5.56 s plus the same offsets. This uses a 1,024-sample Hann, 106-sample
hop and 2,048-point FFT. In Normal physics the first start peaks at 2,651 rpm
and a restart at 2,516 rpm. The table below records the earlier iteration.

The comparison WAV plays the stock phone, the previous game render and the
new game scene at 0, 3.5 and 7 s. The extended WAV uses two Audio Lab runs,
`profile=crank ignition_at=0.96 release_at=1.35 seconds=3` and
`profile=crank_dry release_at=1.25 seconds=2`. The long start deliberately
delays ignition to expose the starter sound. The cause of the longer crank
in the first video is unknown.

## Revision 4 — startup and high rpm before the rotor change

The comparison files under `tools/diagnostics/out/audio/zx25r_se_physics/`
contain the second stock phone video, revision 3 and revision 4, in that
order. Each excerpt is peak-normalized individually with a half-second
gap. Startup uses 5.55–10.55 s from the phone. The revs use 14–22 s.

| Measurement | Stock phone | Revision 3 | Revision 4 |
|---|---:|---:|---:|
| First start peak, rpm | ~2,550 | 3,485 | 2,645 |
| Speed 2 s after cranking starts, rpm | ~2,400 | 1,592 | 2,282 |
| Mean absolute speed difference during recovery, rpm | — | 574 | 101 |
| Third blip, 5–10 kHz energy share | 5.8% | 0.4% | 5.6% |
| Third blip, strongest bin share in 200 Hz–10 kHz | 11.7% | 18.2% | 11.9% |
| Brief crest, 5–10 kHz energy share | 11.9% | 0.6% | 5.8% |
| Coast, strongest bin share in 200 Hz–10 kHz | 9.7% | 26.3% | 22.9% |

Recovery uses 18 points at 0.25 s intervals from 6.15 through 10.40 s
in the video. Each estimate follows the firing peak in a 140 ms Hann window,
checked against its harmonics. The game trace uses a centered 49-step mean
except for the raw maximum. We used this recording to fit the release rate,
so these differences measure fit to one example. The first video's longer
crank of roughly 1.1 s remains outside this fit.

The start waits for 720° of measured rotation, meters bypass air at cranking
speed and hands the filtered catch speed to the idle controller. A 250 rpm/s
target release approximates the observed fall from 85 to 54 Hz in 3.75 s.
The throttle cancels this handoff. Torque and inertia determine the actual
speed. The phase strategy, 500 rpm starter free speed and effective 12:1
ratio with 17 segments are modeling estimates. The phone captures a whine
around 1.4–1.7 kHz, which cannot identify tooth counts or ECU logic.
The gain ceiling now rises gradually when injection becomes possible.

For the third blip use 4.46–4.79 s into each excerpt, the crest 4.66–4.80 s
and coast 5.25–5.67 s. Take a separate SciPy STFT of each mono window with
a 2,048-sample Hann, 248-sample hop, 4,096-point FFT and default padding.
Band energy is summed squared magnitude divided by total squared magnitude.
The strongest-bin figure is the median frame ratio within the stated band.
The simulated third blip still has excessive 1.25–5 kHz energy (36.4% vs
16.9%) and too much sustained tone after throttle release.

Independent combustion draws alone left about 78% of the held 15,500 rpm
signal power around the firing frequency. Two losses mattered more.

- A single mean flow per gas step erased upper orders. The automatic
  physical pipe now estimates two halves from the last resolved valve
  substep and the mean, preserving the mean before routing and filtering.
  At Normal resolution this sends 9,600 samples/s to the audio interpolator.
- The pipe response rolls off by 6 kHz. The outlet radiates its own noise
  downstream of that response. The model estimates pulsating speed from
  port flow and tail area, then weights band-limited turbulence by that
  speed and the current pulse. The 10 m/s reference and filter levels are
  estimates. See [Honda's distinction between flow and jet noise](https://global.honda/en/technical-review/PDF/013-1/013-1_59e.pdf#page=6).
  The existing rasp control scales both sources. A manual IR or solver
  tail stream bypasses the extra outlet source.

The final held render has 49% of signal power within ±2% of the firing
frequency. This controlled test isolates the game's sound path. Neither
stock video establishes the spectrum at a steady 15,500 rpm under load.

## Earlier intake and pipe changes through revision 3

| Observation | Stock phone | Before | Revision 3 |
|---|---:|---:|---:|
| Third blip, falling from 13,350 to 6,840 rpm | ~0.70 s | 1.04 s | 0.58 s |
| Idle energy between 1.25 and 5 kHz | 7.6% | 0.3% | 8.6% |
| Rev energy between 1.25 and 5 kHz | 18.7% | 5.0% | 10.2% |
| Start from rest, peak over first second in game | ~2,500–2,600 rpm after catch | 3,384 rpm | 3,457 rpm |

Before uses the previous SE with the locally selected Honda CBR150R K45R IR.
After uses Automatic. The comparison has different throttle windows to reach
similar peaks, so the rising slopes cannot establish throttle accuracy. The
coast-down after sustained full throttle independently gave 1.04 s and 0.58 s
with identical inputs. The phone estimate follows 445 Hz at 19.0 s down to
228 Hz at 19.7 s. Game values use a 49-sample moving average at 2,400 Hz.
The energy figures are squared FFT magnitudes of Hann-windowed mono audio,
relative to all bins, over 1–2.3 s and 2.4–5.5 s of each eight-second clip.
Phone gain control, position and surroundings make absolute SPL unknown.

## Physics and sound before live propagation

- The [2020 launch description](https://www.javamotorland.com/2020/07/kawasaki-ninja-zx-25r.html)
  specifies four 30 mm butterflies. The coupled intake exposed their total
  aperture to each cylinder. Each node now sees one plate, matching the
  uncoupled intake. The existing 40 mm body length remains an estimate.
- The equivalent flywheel disc uses the project's cited ATG engine-sim
  `assets/engines/kawasaki/zx_25r.mr` values of 1 kg and 53.2 mm.
  This changes total modeled inertia from 0.00897 to 0.00398 kg·m².
  It is a simulation estimate. Drag, clutch state and flywheel inertia cannot
  be separately identified from the coast-down. The drawn rotor is unchanged.
- At Normal resolution, the old 20° live cylinder step lost work around
  16,000 rpm. Limiting live four-or-more-cylinder steps to 3° removes the
  discontinuity. In the SE panel regression test, 2,400 and 28,800 Hz agree
  within 2.2% at 14,500, 15,500, 16,000 and 16,500 rpm. This measures
  numerical consistency. A neutral rev cannot establish the full dyno curve.
- Integer routing gave the four paths identical delays. Sub-sample delays
  now preserve their different transit times. Automatic on the SE uses the
  geometry-derived pipe response, with the common flight removed from the
  runner stage. Each valve contributes volume flow using its upstream gas
  temperature. Manual IR selection and solver tail flow bypass this response.
  The SE uses the existing unity rasp level. The leveler holds its peak
  during fuel cut so it cannot undo the drop in combustion noise.

## Reproduce

Run the project's Godot console executable with these arguments from the
repository root. The stabs are reconstructed wrist inputs. The last three
values per window are opening fraction, rise seconds and fall seconds.

```text
--headless --path . -s res://tools/diagnostics/audio_lab/render_sound.gd -- preset=kawasaki_zx25r_se panel=game physics_hz=2400 profile=stabs warmup=7 seconds=8 stabs=2.37:2.81:0.09:0.1408:0.0968,3.22:3.73:0.126:0.1632:0.1122,4.15:4.79:0.173:0.2048:0.1408 log=se4_blips.csv out=se4_blips.wav
--headless --path . -s res://tests/integration/game/zx25r_se_response_test.gd
```

Add `tuning=1` to include saved Sound settings. For start and coast-down
replace the stabs profile and windows with `profile=cycle seconds=10`.
Generate the companion image with `py -3.12 tools/wav_spectrogram.py se4_blips.wav`.

The shared changes increase mean dyno
error on the CBR1000RR-R SP from 22.1% to 23.2% and on the R1M from 23.2% to
24.7% in the existing failing regression suite. Those bikes need their own
intake and flow validation. The CBR150R golden trace failure was identical
before and after. Mobile performance remains unverified.
