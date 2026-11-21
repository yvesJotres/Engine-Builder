# Audio lab

Renders the engine sound offline, measures it, and plots it, so a sound change can be checked without playing the game.

Run every command from the project root.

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
- `--muffler on|off`: the muffler impulse response.
- `--layers on|off`: all procedural sound layers.
- `--gains a,b,c,d,e`: absolute gains for the layers, in the order valvetrain, mechanical, driveline, turbo, knock. These replace the defaults, so a gain of 0 mutes a layer. Starter and dynamo are not in this list.
- `--solver live|offline`: the live exhaust solver the game uses, or the offline one for comparison.
- `--raw`: also saves the raw exhaust pulses.
- `--name`: the output file name, without the extension.

## Variants for `compare`

| Variant | Setting |
|---|---|
| `base` | As shipped |
| `exhaust_only` | Intake off |
| `intake_only` | Exhaust off |
| `rasp_off` | Rasp off |
| `muffler_off` | Muffler off |
| `offline_solver` | Offline solver |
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
