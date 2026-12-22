# Audio lab

Renders the engine sound offline, measures it, and plots it, so a sound change can be checked without playing the game.

Run every command from the project root.

## Stock sound regression

Run `py -3.12 tools/diagnostics/audio_lab/check_stock_sound.py` after changing engine audio.
This needs NumPy, SciPy, Matplotlib, SoundFile and the local stock ZX-25R SE recordings.
Use untrimmed 44.1 kHz WAVs from the start of the two phone videos in
`tools/diagnostics/out/audio/zx25r_se_physics/` or pass `--refs DIRECTORY`.

- `stockA.wav` comes from “Kawasaki ZX25R stock exhaust” with the long crank.
- `stockB.wav` comes from “Zx25r stock exhaust #zx25r #zx25rsound” with three blips at 14–22 s.

The release test gate runs the comparison when both local files are present. It reports a skip
on machines without the recordings. Keep the recordings and comparisons out of version control.
The script renders the game preset with the live gas solver, tests idle, three blips, crest,
overrun, sustained full throttle and two starts, then writes `revs` and `starts` as WAV/PNG pairs in
`tools/diagnostics/out/audio/zx25r_live_check/`. Use `--out DIRECTORY` to keep separate runs.
Pass `--before PATH.wav` for an earlier matching eight-second blip render.
The `balance.wav` and `balance.png` pair preserves original levels from cranking to revs.
It joins two seconds of startup to six seconds from the blip run, omitting the long idle.
Only `revs` and `starts` are peak matched. The regression check measures raw RMS levels against
the starter in each take, with minimum idle and rev levels to catch quiet output. Check the [measured differences and limits](../../../docs/zx25r_se_stock_sound.md)
and use `--live` on Windows to include the running game in both comparisons.

The full-throttle test uses the Audio Lab cycle from 5.49 to 6.22 seconds. It expects
the firing note near 550 Hz and limits energy around the primary gear mesh at 7.5–9 kHz.
The phone videos cover short throttle blips, so this extra check is a regression guard.

The optional live run drives the main scene through the same three blips with
the touch throttle at 60 fps. The probe records the muted bus through WASAPI
for 17 seconds and fails on skips, starvation or lost input. It aligns the first
audible sample with the starter relay, then compares the same stock B windows.
Both live and lab runs check playback balance. The live spectrum is reported separately because frame timing varies. The
spectral regression limits apply to the deterministic lab renders.

## Live capture

Run Godot with `--display-driver headless --audio-driver WASAPI --path . -s tools/diagnostics/audio_lab/live_capture.gd -- <absolute-path.wav> [preset]` on Windows.
The probe drives the main scene for seven seconds, captures the engine bus before mute, and reports playback
skips, dropped input frames, peak RPM and frame rate. The default preset is `kawasaki_zx25r_se`.
Use `--headless` in place of the driver flags to exercise Godot's Dummy backend.

## Commands

| Command | What it does |
|---|---|
| `render` | Renders one sound to a WAV |
| `compare` | Renders named variants and prints their measurements |
| `stats` | Measures existing WAV files and prints a table |
| `plot` | Writes a spectrogram and waveform PNG for a WAV |
| `variants` | Lists the named variants |

Every render writes to `tools/diagnostics/out/audio/`, which is gitignored.

```bash
python tools/diagnostics/audio_lab/audio_lab.py render --preset honda_cbr150r --profile idle --name cbr150r_idle
python tools/diagnostics/audio_lab/audio_lab.py plot tools/diagnostics/out/audio/cbr150r_idle.wav
python tools/diagnostics/audio_lab/audio_lab.py stats tools/diagnostics/out/audio/cbr150r_idle.wav
python tools/diagnostics/audio_lab/audio_lab.py compare --preset honda_cbr150r --profile idle --variants base,exhaust_only,intake_only,layers_off
```

## Options for `render`

- `--preset`: an engine preset id, such as `honda_cbr150r` or `yamaha_yzf_r1m`.
- `--profile`: what the engine does while it records.
  - `idle`: closed throttle.
  - `decel`: 0.8 throttle for 2.5 s, then closed.
  - `crank`: starter held, spark on, so the engine starts from off.
  - `crank_dry`: starter held, spark off, so it cranks without firing.
  - `rev`: warms up at idle, then full throttle in neutral up to the limiter.
- `--seconds`: length of the recording. Default 6.
- `--exhaust on|off`, `--intake on|off`: turn either engine path off.
- `--rasp on|off`: the rasp noise on the exhaust pulse.
- `--muffler on|off`: select the simulated tail or monitor the upstream ports in one-way mode.
- `--layers on|off`: all procedural sound layers.
- `--gains a,b,c,d,e`: absolute gains for the layers, in the order valvetrain, mechanical, driveline, turbo, knock. These replace the defaults, so a gain of 0 mutes a layer. Starter and dynamo are not in this list.
- `--solver live|offline`: use the preset's pipe feedback setting or force pressure feedback for comparison.
- `--raw`: also saves the raw exhaust pulses.
- `--name`: the output file name, without the extension.

## Variants for `compare`

| Variant | Setting |
|---|---|
| `base` | As shipped |
| `exhaust_only` | Intake off |
| `intake_only` | Exhaust off |
| `rasp_off` | Rasp off |
| `muffler_off` | Monitor the ports |
| `offline_solver` | Force pipe feedback |
| `layers_off` | All layers off |

## Reading the output

- `stats` prints RMS and peak in dBFS, the share of energy above 1 kHz and in 1–3 kHz, the dominant tone, and the crackle rate per second.
- The spectrogram shows 0–4 kHz. A tone above 4 kHz won't appear in it, so check the full band separately.
- Each render is stereo. If you analyse a WAV yourself, read it as two channels. Reading the interleaved samples as mono halves every frequency.

## Environment

- `GODOT`: path to the Godot console executable, if it isn't at the default path in `audio_lab.py`.

## Adding a profile or variant

- A profile is set up in `render_sound.gd`, where the throttle and starter for each step are chosen. Add the name there and to the `--profile` choices in `audio_lab.py`.
- A variant is a row in the variant table in `audio_lab.py`.

## Fly-by (Doppler)

`doppler.py` turns a rendered sound into what a stationary microphone hears as the bike drives past (moving point monopole: frequency x 1/(1-M), level 1/r and 1/(1-M)^2; see its docstring for the model and what it leaves out). For a pass that accelerates, render a wide-open sweep over the same speeds (`render_sound.gd profile=sweep rpm_from=.. rpm_to=..`) and give the same speed range to the tool. `python doppler.py --selftest` checks the pitch and level against the closed form.

Example (ZX-25R, 3rd gear, 55 to 118 km/h, 6 m from the road):
`render_sound.gd -- preset=kawasaki_zx25r seconds=6 profile=sweep rpm_from=7700 rpm_to=16500 throttle=1 out=src.wav`, then `python doppler.py src.wav flyby.wav --v0 15.3 --accel 2.92 --distance 6 --height 1.2 --pan`.

## identify_sound.py: what happens in a recording, and what engine it is

`python tools/diagnostics/audio_lab/identify_sound.py REC.wav [--json OUT.json] [--cut DIR] [--refs]` (44.1 kHz mono WAV). Prints a timeline of key-on whine, clicks, start, idle, rev, shut-off and quiet/noise; `--json` writes it as a manifest, `--cut` writes a WAV per segment (5 ms fades). `--add-ref NAME REC.wav T0 T1` stores an idle spectrum in `identify_refs.json`; `--refs` then lists the closest stored spectra. Thresholds (env `ID_PULSE_MIN`, `ID_WHINE_DB`, `ID_CLICK_DB`, `ID_LOW_OVER_HIGH_DB`, `ID_LOUD_BELOW_DB`) were set on the owner's Cbr, Cbr2 and Vario phone recordings and assume the running engine is the loudest thing in the take. Checked on those three: idle runs, one start per take (about 0.5 s later than the owner's times) and the Cbr's rev blips are found; the Vario shut-off at 35 s is labelled a rev; the Cbr2's click bars (29.5 to 39.5 s) are partly labelled key-on whine. The cylinder count cannot be read from the repeat rate, and counting pulses per cycle failed, so the engine guess is the closest stored idle spectrum: a held-out Cbr2 matched the Cbr take at 3.3 dB, against 6.0 dB to the Vario and 12.4 dB to the Ninja 300. With four references it can only say "closest of these", not "none of these".
