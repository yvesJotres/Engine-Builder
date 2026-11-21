# Pitch-readiness checklist

Written 2026-11-18 from the code and docs, not from playing the game: nothing below about how it looks or feels has been checked on screen. Tick each box only after you have seen it work yourself.

Goal: a build and a package a funder (Gameseed, Toge Game Fund, a publisher) can open, play for ten minutes and understand.

## P0: do before anyone sees the game

Legal and ownership (funders check these first)
- [ ] Remove the Honda ECU firmware dumps from the shipped game and from git history: `ecu_bins/*.bin` (K64 N01, R02, N04, ND1). Three presets load `CBR250RR-38770-K64-N04_BIN.bin` (`binary_path`), and `scripts/ecu/ecu_binary_parser.gd` reads it for the rev limiter only. Replace with a limiter value you derive or measure yourself and cite.
- [ ] Take web-sourced media out of anything shipped or sent to funders: `reference_sounds/web_clips/` (a social-media ZX-6R video), the ten imported images under `docs/cbr250rr_references/local/`, and `docs/reference_images/` (CC BY-SA).
- [ ] Credit the CC BY 4.0 caliper author (nika23) inside the game, and ship only your own recreation, not `assets/3d/imported/kaliper_nika23.glb`.
- [ ] Ship the MIT licence text for engine-sim's impulse responses, and Godot's and godot-cpp's licence notices. `THIRD_PARTY.md` has the engine-sim notice but not the full text, and nothing for Godot.
- [ ] Decide how you name the bikes (Honda, Kawasaki, Ducati, Yamaha...) before a public store page: ask an Indonesian IP lawyer.

Build and package
- [ ] `export_presets.cfg` excludes `assets/ir/*`. Build the Windows package and check the `.pck` for the Ninja 300 and K45R IR files, which those presets load. If they are missing, the presets play without them.
- [ ] Do a clean-machine test: install the exported build on a PC that has never had the project. Check it starts, loads a preset, runs the dyno and plays sound.
- [ ] Run the full test suite. An earlier session's run stopped on `integration/dyno/dyno_cell_test`; I have not rerun it since.
- [ ] Make a stable version number and a release tag (the project is at 0.1.5).

## P1: the ten-minute experience

- [ ] A first-run flow: no tutorial or onboarding code was found in `scripts/` or `scenes/`. Add a short guided start: pick a bike, hear it, run the dyno, change one part, see the change.
- [ ] A clear player goal, one sentence a funder can repeat (for example "tune a real bike to beat its stock dyno and hear the difference").
- [ ] A save/load check: build, quit, reopen, and your build is there (`user://engine_builds.cfg`).
- [ ] No crash, hitch or silence in ten minutes of normal use: start, rev, shift, dyno, change preset three times, pause, resume.
- [ ] Sound at startup: the K45R start-up sequence still fires within 0.03 s of the starter and flares; either accept it or hide it behind a short start animation.
- [ ] Frame rate: measure on your Samsung A56 and on a low-end Android phone. The README says Android is supported; confirm with numbers, not assumption.
- [ ] A short list of presets you are proud of (three to five), not all 24. Mark the rest as experimental or hide them from the demo.

## P1: pitch material

- [ ] 60 to 90 second trailer of real gameplay, with the best sound. Funders watch with the sound on.
- [ ] Five clean screenshots, one capsule image, a 20-word description.
- [ ] One-page pitch: what it is, who plays it, why you, what the money buys, dated milestones.
- [ ] Budget in rupiah tied to those milestones (see the cost estimates in the funding notes).
- [ ] A Steam page in "coming soon" with a wishlist button, so the wishlist count starts growing before you pitch.
- [ ] A 15 to 30 minute demo build (publishers) and a 5 to 10 minute vertical slice (prototype funds).

## P2: after the first pitch

- [ ] Update the README: it says "11 bundled bikes", the project has 24 presets.
- [ ] Rebuild the audio and physics validation tables for the presets you show (sound similarity percentages exist for the Ninja 300 and K45R only).
- [ ] Redesign the idle loop and start-up model (see `docs/sound_layers.md`, "Start-up rework attempt"): the ZX-25R stalled in the attempt, so do this once the demo is safe.
- [ ] Record your own IR library (UMIK-1 and a sweep) to replace borrowed impulse responses.
- [ ] Measure the stock-pipe IR at high rpm; only idle was checked.

## What a funder needs to see in the first two minutes

1. The trailer (sound first).
2. A player goal in one sentence.
3. A build that runs, on the machine they have.
4. Clear ownership of everything in it.
5. A budget and a schedule that match the amount you ask for.
