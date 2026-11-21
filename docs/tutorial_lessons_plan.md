# Tutorial lessons: plan (2026-11-18, nothing built yet)

Why: the first-run tutorial starts on a bike chosen for the player and goes straight to cylinders and compression. It never shows how to choose an engine, what the panel pages are, or how the basic size of an engine (bore, stroke, displacement) works. Those are the fundamentals; the rest builds on them. Advice from the advisor review: keep each lesson to one concept, 2 to 4 minutes, start from a stock bike and end on something heard or measured; quote only numbers measured on the lesson's own bike; leave the voice for last.

All numbers below were measured on the Ninja 300 with the headless dyno (`tools/diagnostics/run_dyno.py` overrides) or the live probe (`tutorial_live_controls.gd`, `blip_flywheel.gd`). Stock: 34.1 hp crank at 10,878 rpm, 27.8 N.m at 5,552 rpm, 295.6 cc (62 x 49 mm, two cylinders). Every control below was changed live with the engine running: it kept running, the rebuild took 0.4 to 0.7 s.

## Order the player meets them

| # | Lesson | Time | Status |
|---|---|---|---|
| F1 | Choose an engine and find your way around | 2 min | new |
| F2 | Size: bore, stroke and displacement | 4 min | new, measured |
| 0 | Intro: start, blip, cylinders live, compression, dyno | 5 min | built (re-ordered after F1 and F2) |
| 1 | Firing interval | 3 min | built |
| 2 | Flywheel and how the engine responds | 3 min | new, measured |
| 3 | Cam duration: the power trade-off | 4 min | new, measured |
| 4 | Exhaust and sound: muffler and the measured pipe | 3 min | new, partly measured |
| 5 | Match the real bike | 5 min | new, not yet measured |

First run: F1, F2, then the intro, with a "next lesson" card at each end. The rest live in the pause menu with a tick beside the ones done. Dropped: gearing (there is no final-drive or gear-ratio control on the panel, only a visual final-drive style) and header primary diameter (no change measured).

## F1: choose an engine and find your way around
Teaches: the preset dropdown, the nine panel pages, the camera views, the starter.
Steps:
1. Outline the preset dropdown. "Pick Kawasaki Ninja 300 (2013)." Done: the selected preset is the Ninja (follow along on the same bike).
2. Outline the page tabs. "Each tab is a part of the engine: Engine, Intake, Exhaust, Valvetrain..." Done: the player opens the Exhaust page and then Engine again (`_select_category` events).
3. "Press 1 or 2 (or Vehicle view and Engine view) to look around." Done: the camera view changed.
4. Start the engine (existing step 1). Then straight into F2.
Needs: a hook that reports a dropdown pick (`item_selected`), page change and camera change; the stock preset is not loaded by the tutorial any more in F1, because the player chooses it.

## F2: size, bore, stroke and displacement
Measured (Ninja 300, dyno crank figures):

| Change | Displacement | Peak power | Peak torque | Peak rpm |
|---|---|---|---|---|
| Stock 62 x 49 mm | 296 cc | 34.1 hp | 27.8 N.m | 10,878 |
| Bore 66 mm | 335 cc | 35.9 hp (+5.1%) | 32.0 N.m (+15%) | 10,148 |
| Stroke 56 mm | 337 cc | 35.3 hp (+3.5%) | 32.1 N.m (+15%) | 9,875 |
| Bore 70, stroke 38.5 (same 296 cc) | 296 cc | 35.4 hp (+3.6%) | 28.1 N.m (+1%) | 11,126 |

Teaches: displacement is bore x stroke x cylinders, more of it gives more torque, a longer stroke lowers the rev ceiling, and the same displacement can be short-stroke (rev higher) or long-stroke (torque lower in the rev range).
Steps:
1. Engine page, Bore: raise 62 to 66. Done: bore 66 held 1 s, engine running. Card: shows the displacement (see "needs").
2. Press Dyno (skip button available) and compare. Done: dyno ok or skipped.
3. Set Bore back to 62 and raise Stroke to 56. Done: held.
4. "Now keep the same size with a short stroke": Bore 70, Stroke 38.5. Done: both held. Card: displacement is back to 296 cc.
5. Why card: bore and stroke; square, over-square and under-square.
Needs: an on-screen displacement readout (there is none today: nothing in the panel, HUD or stats shows cc). Add one label under Bore and Stroke ("Displacement 296 cc"), driven by `Units.displacement_cc`. Two dyno runs of about a minute each: one before the change, one after; both skippable. The idle must hold before pressing Dyno (idle gate, below).

## 0: intro (built)
Keep the seven steps; move "choose the engine" to F1, so step 1 becomes "start". Change its last card to point to the lessons menu and name the next recommended lesson.

## 1: firing interval (built)
Crank pin 180, 270, 360, back. No dyno, sound only.

## 2: flywheel and response
Measured: a 0.3 s throttle blip in neutral peaks at 8,383 rpm with a 1.5 kg flywheel, 6,273 rpm with the stock 3 kg, 4,277 rpm with 6 kg, 3,200 rpm with 12 kg; the time to reach 3,000 rpm goes 0.12, 0.13, 0.20, 0.32 s. Idle stays 1,320 to 1,380 rpm.
Steps: blip at stock and note the peak on the tachometer; Vehicle page, Flywheel mass x2; blip again; x0.5; why card (inertia: a light flywheel revs quickly and idles roughly, a heavy one is smooth and slow). Done: the blip peak was seen (rpm over twice idle then back) at each setting.
Needs: confirm the mass control's key and unit on the Vehicle page; the tachometer's peak is visible long enough (a peak-hold readout would help); no dyno.

## 3: cam duration
Measured: intake duration 245 to 270 degrees moves the peak from 10,878 to 11,378 rpm and adds 0.5 hp (+1.4%) but costs 1.15 N.m (-4%) of peak torque; raising the exhaust duration to 270 as well gives 33.9 hp at 11,629 rpm and 25.5 N.m (-8.4%): too much cam loses everything.
Steps: Valvetrain page, intake duration to 270; listen to the idle; dyno; then also exhaust to 270; dyno; why card.
Needs: two dyno runs (skippable); note the idle gets lumpier (sound), which is the audible half of the lesson.

## 4: exhaust and sound
Measured: muffler stock, sport and short give identical dyno numbers (34.14 hp, 27.81 N.m): they change the sound only. All three ran live without a stall. This is a listening lesson: Exhaust page muffler styles, then the Sound page IR picker (the measured Ninja pipe, "Automatic" and the library files).
Steps: listen to stock; sport; short; open the IR picker and switch. Done: each choice held 3 s.
Needs: the lesson must not write the player's `sound_tuning.json` (point `SoundTuning.PATH` at a throwaway file for the lesson, restore at the end); the Ninja IR is excluded from exports today (`assets/ir/*`), so this lesson would be silent there until that is fixed.

## 5: match the real bike
The dyno view compares against an online reference (the Ninja shows peak power -1.3 percent and torque +14.6 percent, "NOT MATCHED"). Steps: run the dyno, read the comparison, change compression and cam to move the peak, save a build. Not measured as a lesson yet; the first run also needs a line explaining what "NOT MATCHED" means (the tutorial bike is not calibrated). Build last.

## Shared work (before the lessons)
- Lesson table and menu: the data table already exists (`Tutorial._make_steps`, `_make_firing_steps`); make it a `LESSONS` table with id, title, minutes, steps; the pause menu lists them with a tick from the flag file; a "next lesson" card at the end of each.
- New predicates: `picked(preset)`, `page_opened(name)`, `camera_changed`, `changed(key, delta)`, `dyno_done_or_skipped`.
- Idle gate: the dyno button is highlighted only after the idle has held in band about 2 s (the dyno stalled twice in the tutorial test when pressed right after a change).
- Displacement readout label (F2 needs it).
- Replay asks first (done). The voice follows pause and Sound (done).
- Tests: keep one end-to-end test for the intro; for each lesson a short test with the step table and live controls (like the firing lesson test); a lint test that every target key, page and voice id exists.
- Voice: write and approve every text first, then generate. The current adapter gives roughly one usable take in six and is not shippable; plan a replacement voice.
- Phone: every step needs a touch wording and a check on the Samsung A56; the panel pages are small on a phone.

## Decisions for the owner
1. Is the first run F1 + F2 + intro (about 11 minutes), or F1 + intro with F2 offered afterwards?
2. Which of lessons 2 to 5 to build, and in what order.
3. Should F1 force the Ninja 300, or let the player pick any bike that starts cleanly (the others are not measured)?
4. May I add the displacement readout to the Engine page?

## Decisions (2026-11-18) and what was built

- First run = F1 (choose an engine and find your way around) + F2 (bore and stroke) + the intro, as recommended. Built: lessons `basics`, `size`, `intro` chained by `Tutorial.FIRST_RUN`; finishing one starts the next, skipping inside the first run ends all three; each has its own done flag; they are also in the pause menu (the menu asks before replacing the engine, except "choose an engine", which replaces nothing).
- Displacement readout added: a read-only "Displacement" row under Stroke on the Engine page (`ControlPanel._refresh_displacement`), 296 cc stock, 335 cc at bore 66.
- The owner said the tutorial is for the game, not for realism. So lessons 2 to 5 above (flywheel, cam duration, exhaust and sound, match the real bike) are physics lessons and are parked, not cancelled. The next lessons should teach how to use the game. Candidates, none built or measured: save and load a build; drive it (throttle, clutch, gears, brake, and the touch and pad versions); read the dyno and its reference compare; camera views, HUD and the Engine view; the Sound tab. Gearing stays out: no panel control for it.
- Known and unrelated: `spatial_audio_test` (clank level at the default seat, +0.41 dB against -0.08 expected) and `launch_control_test` fail on their own, and `last_engine_restore_test` fails only when run in parallel with others (they share `user://last_engine.cfg`).
