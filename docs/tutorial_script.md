# Tutorial: flow and narration (as built)

One session, about 6 minutes, six sections, keyboard and mouse. Every step is a mini task with a goal; the engine makes its first sound within a minute.

## The flow
| # | Section | Step (id) | Task | Passes when | Praised |
|---|---|---|---|---|---|
| 1 | Starting the engine | welcome | the narrator alone, with subtitles | his line ends | |
| 2 | | ignition | click IGNITION (or K) | ignition on | |
| 3 | | start | hold HOLD TO START (or J) | engine idling | yes |
| 4 | The throttle | throttle | hold W to the rev limiter, let go | 94% of the redline, then back down | |
| 5 | Looking around | orbit | drag with the left button, a full 270 degrees | turned 270 degrees | |
| 6 | | zoom | wheel: in on the engine, then out until the whole bike fits | both | |
| 7 | | pan | right button: rear wheel to the middle of the screen | within 7% of the centre | |
| 8 | Changing the engine | cylinders | hear three cylinder counts, revving each | three counts heard | yes |
| 9 | | bigger | make it 25% bigger (bore or stroke) | displacement as shown on the card | |
| 10 | Riding | first | clutch (Shift) in, Q once from neutral | first gear held | |
| 11 | | pull | let the clutch out with W open | 20 km/h (launch assist on) | yes |
| 12 | | climb | shift up to third: clutch in, E, clutch out | third gear at 60 km/h | yes |
| 13 | | stop | brake (Space); clutch in before stopping, kept in | stopped, clutch in, engine running | yes |
| 14 | Keep it | save | name and save the engine you just rode | "Saved:" shown | |
| 15 | | closing | the goal of the game, and what to try next | Finish clicked | |

Why this order (from a review of the first version): the engine sounds first and the camera tasks come while it idles; the three camera tasks are the player's own request (navigating with the mouse) and stay; saving and the closing card are a section of their own, after the ride, so the saved build is one that has been ridden; the stop counts once the bike has been at 15 km/h (so it can be done after a skipped climb) and no longer asks for first gear, teaching the real habit instead: the clutch in at a standstill. The drum is the street one — N sits one click below first, as on most bikes, so the ride's tail walks Q down third, second, first and into N, one press each, and the neutral step says "press Q once more" only when the gear reads 1; a task the player cannot do can be skipped after the hint ("Skip this step" shows at 20 seconds); praise follows only the hard steps; nudges wait 20 seconds in the riding steps and never fire while any key or mouse button is held.

On screen: the card holds the verb and the key, the green GOAL line holds the live progress, the narrator (and the subtitles at bottom centre) carry the why.

## The narrator's lines
The recorded lines `line_1` and `line_2` (it says "Hold the starter until it fires, and settles at idle.") are kept as recorded. Clips cut from the recordings at their pauses are reused (`climb_fall`, `keeps_running`, `no_reload`, `hear_difference`, and the lines of `tools/diagnostics/compose_lines.py`: `pull_info`, `climb_up`, `stop_info`, `stop_slow`, `orbit_info`, `closing_line` and some nudges), so rewording the script needs no new voice. The cylinders, bigger and first steps show "The engine has stopped" when it stalls. Everything else is generated with the Ballas voice, who has a thick Scottish accent (the speech check hears "now" as "no"), and checked by `tools/diagnostics/check_clarity.py`; `tools/diagnostics/polish_clips.py` levels them and takes echo out. All the words are in `VOICE_TEXT` in `scripts/tutorial/tutorial.gd`, which is also what the subtitles show.

| Step | Lesson line | Cues (when: say) |
|---|---|---|
| welcome | `line_1` Welcome to Engine Builder. Let's wake the engine. | |
| ignition | First, the ignition. Click the red button, and it turns green. | |
| start | `line_2` | |
| throttle | The throttle feeds the engine: the more you open it, the faster it spins. Hold W, and take it up to the rev limiter. | at the limiter: "That is the limiter. Now let go." then "Listen to it climb, and fall." |
| orbit | Let us look at the machine. Hold the left button on the bike, and drag, a full turn around it. | halfway: "Halfway round. Keep going." |
| zoom | The wheel brings you closer, or takes you further away. Zoom in, until the engine fills the screen. | zoomed in: "Very well." "Now zoom out, until the whole bike fits on the screen." |
| pan | The right button slides the view. Hold it, and drag the rear wheel to the middle of the screen. | |
| cylinders | Every cylinder is a small explosion, again and again. Add one, rev her, and listen. | one heard: "Now change the count, and rev her again."; count changed: "The engine keeps running. No reload."; two heard: "Hear the difference." |
| bigger | Now make her bigger. A wider bore, or a longer stroke, gives the engine more room to breathe. Raise them, and watch the size grow. | |
| first | Now, let us ride. The clutch joins the engine to the wheel: pull it in, and shift down once. Neutral sits one click below first, so that finds first gear. | |
| pull | To move off, open the throttle, and let the clutch out slowly. (`pull_info`) | |
| climb | When the engine runs out of breath, pull the clutch in, shift up, and let it out again. Climb to third gear. (`climb_up`) | second gear: "Second gear. When she screams again, shift up once more." |
| stop | Now, stopping. Let go of the throttle, and brake. As you slow down, pull the clutch in, so she does not stall. | below 12 km/h: "Slowing nicely. Pull the clutch in." |
| save | Give your engine a name, and save it. A build is yours to keep, and to load back whenever you like. | |
| closing | Change a part. Listen. Make it sound like the real bike. (`closing_line`) | |

Praise (after the praised steps, in turn): "Well played." / "A fine move." / "Very good." / "Just so." Nudges (two for each task step, plainer the second, after 12 seconds of nothing, 20 in the riding steps): in `VOICE_TEXT` as `nudge_<step>_1` and `_2`; the pull step has its own pair.

## Not done
No reference sound at the start ("make an engine that sounds like this") and no end-of-tutorial comparison with it: it would need a recording of a real bike in the game. The pan task stays because navigating with the mouse was asked for, although a review called it busywork.

## Flagged for regeneration
- `line_2` (start step): "Hold the starter until it fires, and settles at idle." Flagged by the owner on 2026-11-19. It is a recorded line kept from the first pass, and the sentence reads oddly ("until it fires, and settles"). Regenerate with the wording "Hold the starter until it fires, then let it settle at idle." (or the owner's own wording), pick the take with `tools/diagnostics/pick_takes.py`, polish with `polish_clips.py`, check with `check_clarity.py`, and update `VOICE_TEXT`. Not generated yet: the owner asked only to flag it.
- `throttle_info_2` (throttle step): "Hold W, take it up to the red zone." Flagged by the owner on 2026-11-19 for a re-render (reason not given). It is cut from the recorded `throttle_info`/`nudge_throttle_2` pieces, which share a take, so a fresh render replaces the clip rather than another cut. Not generated yet: the owner asked only to flag it.


## One clip per sentence

Every lesson line is spoken sentence by sentence: a step's `voice` lists `orbit_info_1`, `orbit_info_2` and so on, and each shows its own subtitle. The sentence clips are cut from the levelled recordings with `tools/diagnostics/compose_lines.py --sentences --write` (a 0.3 s pause is baked in after every sentence but the last of its line). The earlier whole-line files (`orbit_info.wav`, `stop_info.wav`, ...) stay in the folder as sources only. Nudges are single instructions and stay whole.

## Idle lines

After its two instruction nudges (12 s apart), a step that is still untouched says a third, teasing line: `idle_1` "Are you there?", `idle_2` "Hello?" or `idle_3` "Of course, I will wait." (in turn by step). Generated with `redo_sentence.py`, picked with `pick_takes.py`, levelled with `polish_clips.py`.

