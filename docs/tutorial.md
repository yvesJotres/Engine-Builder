# First-run tutorial

`scripts/tutorial/tutorial.gd`, started by `main.gd` (`start_tutorial()`): automatically on a player's first run (when main is the current scene and `user://tutorial_done.cfg` is not set), and from the pause menu's Tutorial button. Skippable at any time.

The first run is three lessons chained (`Tutorial.FIRST_RUN`): `basics` (pick the Ninja 300 from the engine list, open the Exhaust tab and come back, change the camera view, start the engine), `size` (bore 62 to 66, stroke 49 to 56, bore 70 with stroke 38.5 for the same 296 cc, back to stock; the Engine page shows the displacement), then the `intro` below. Details of the plan are in `docs/tutorial_lessons_plan.md`.

The intro: one loop on the Kawasaki Ninja 300 (a twin), seven steps, each finished by what the engine does:
1. Hold J (touch: STARTER) until it fires and settles at idle (held 1 s).
2. Blip the throttle: rpm over twice idle, then back under 1.4 times idle.
3. Engine page: raise Cylinders from 2 to 4. The engine keeps running while the bike rebuilds (no reload): checked 2 to 3, 4 and 6 cylinders with `tools/diagnostics/tutorial_live_cylinders.gd`; rebuild 0.3 to 1.0 s headless, idle held at about 1,400 rpm.
4. Set Cylinders back to 2.
5. Raise the Compression ratio by one point (a point is worth about 2 percent peak power: MT-07 56.8 to 58.1 hp, K45R 12.98 to 13.26 hp).
6. Press Dyno and wait for the run (about 1 minute), or press "Skip the dyno run" (stops a running dyno and moves on). A start that stalls does not advance the step: the card tells the player to let the idle settle and press again.
7. The goal: an engine that sounds like the real bike. Finish.

Design: steps are a data table (text, text for touch, the panel control to outline, a `done` or `hold` predicate). The overlay takes mouse clicks only on its card, so main's focus handling (W and S) is unchanged. It writes only the flag file; saved builds and sound tuning are not touched. The test is `tests/integration/game/tutorial_flow_test.gd` (it points `Tutorial.FLAG_PATH` at a throwaway file and restores `last_engine.cfg`).

Not checked: how the card and outline look on screen (no display in the test runs), the touch wording on a phone, and Bahasa Indonesia (strings are in the table, one place). In the test the dyno stalled twice at start after the compression change (idle at 1,065 rpm 1 s after the rebuild) and ran on the third press; the same changes made without the tutorial's blip and step timing ran clean, so a player who presses Dyno at once may meet the retry hint.

## Voice, lessons and the video (added later)

- **Voice (draft only).** Each step can speak lines from `assets/tutorial/vo_draft/line_N.wav` (step 1 plays lines 1 and 2). The voice is the Qwen3-TTS adapter Ballas-Cleanest, trained on Warframe dialogue, so the folder is out of git and out of every export; the tutorial is silent when the files are absent. Replace before any public use. `tools/diagnostics/tutorial_voiceover.py` generates the lines (pitch and reverb gates, takes picked by whisper-tiny), `dereverb.py` reduces reverb, `Tutorial.VOICE_ENABLED` turns the in-game voice off.
- **Lessons.** `Tutorial.start(main, lesson)`: "intro" (the first run) or "firing" (crank pin 180 to 270 to 360 and back, on the Ninja 300; engine kept running through each change). The pause menu has "Tutorial" and "Lesson: firing interval". Each lesson keeps its own done flag. The lesson text has no voice yet.
- **Video.** `tools/diagnostics/record_tutorial.gd` plays the intro with a scripted player under Godot's movie writer (the in-game voice is off, because the movie writer quit the game when audio was playing); `mix_voiceover.py` lays the lines on each step using the STEP_START times in the log.
- **Replay asks first.** From the pause menu, the tutorial and the lesson show a card ("This loads the stock Kawasaki Ninja 300 and replaces the engine you have now") with Load and Cancel; Cancel leaves the engine and the done flags alone. The first run and tests start without it. No snapshot or restore of the player's engine: save it as a build first.
- **Voice follows the game.** It pauses when the game is paused and when the Sound option is off.
- **Open (from the advisor review):** the dyno chart shows "NOT MATCHED" on the tutorial bike without explanation; `assets/ir/*` is excluded from every export, so a build lacks the Ninja's measured pipe sound; the phone (A56) is unchecked; the card, the skip button and the lesson have not been seen on screen.
