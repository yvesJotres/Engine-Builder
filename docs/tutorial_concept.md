> **Superseded.** This is the early concept (Ninja 300 start, five steps). The tutorial as built starts on a blank single-cylinder engine with fifteen steps in six sections: see [tutorial_script.md](tutorial_script.md).

# Tutorial concept: hear it change, then ride what you made (direction chosen by the owner; no code or voice written from it yet)

## The idea
The hook is one live moment: the player adds cylinders and the bike they are hearing becomes a different bike, with no reload. Everything is built around it. Five steps, about 3 minutes, always on the Kawasaki Ninja 300 (the only bike measured as safe). The engine starts OFF, so the first sound is the player's own: hold the starter and it fires. Sound comes first; choices come last. The tutorial teaches using the game, not engine physics. Direction came from a second-opinion design review (Opus; Fable was unavailable) and the owner chose it over the earlier 9-step arc.

## The five steps
| # | The player | Passes when (an outcome, any route) |
|---|---|---|
| 1 | The bike starts with the engine OFF. They hold the starter until it fires, then rev it (two parts: start, then rev) | the engine runs at idle; then rpm went well above idle and came back |
| 2 | Adds cylinders, live | the cylinder count is higher than it was and the engine still runs |
| 3 | Makes it bigger with Bore or Stroke (their choice) | Displacement is at least 10% above where it started; the cc readout is the feedback |
| 4 | Rides it | gear 1 was selected, speed passed 20 km/h with the engine running |
| 5 | Names it and saves it | a build with their name exists; a before/after card is shown (stock 296 cc twin against their build) |

The last card points at the two ways forward: "Next time, start a New engine from scratch, or pick any bike from the library." Teaching both routes costs one card.

## Easy to pass, hard to fail
- **Ride step cannot trap the player.** Measured on the Ninja (`tools/diagnostics/ride_probe.gd`): first gear is a shift DOWN from neutral; releasing the clutch with a closed throttle stalls the engine; clutch in, shift down, release over 1.5 s with 0.3 throttle gives 50 km/h after 3 s. So the first pull-away gets an assist (the game holds a small throttle while the clutch comes out, or an auto clutch; one flag on the step), a stall restarts the engine with one hint, and the step passes at 20 km/h, not a stop.
- **Outcomes, not values.** No "set Bore to 66".
- **No undo steps.** Nothing the player builds is taken away.
- **Stuck hint:** after about 20 seconds with no progress, a second line appears.
- **Skippable and replayable:** Skip tutorial at any time; the pause menu replays it (it asks first, as now).

## Left out of the tutorial (a one-card tip the first time the player opens it)
Dyno, loading a build back, the Engine view / Transparent Engine, crank pin, compression, intake, exhaust, Sound tab, rider aids, gears beyond first, Reset engine, Rename and Delete, and the New engine entry. The Dyno button gets a small "new" dot after the tutorial, gated on a settled idle (the dyno stalled twice in the test when pressed right after a change).

## The New engine start (separate piece of work, after the tutorial)
The owner wants players to be able to start from scratch or choose from the library. Today there is no New engine start: the panel loads presets and Reset returns a page to the selected preset. Cheapest form: a built-in "New engine" entry at the top of the engine list, a plain starting engine, so save, ride and dyno already work. Open: what it starts as (one cylinder at about 250 cc, with the standard bike?). It is not needed for the tutorial to ship.

## What changes in the code
- Stays: the step runner (`tutorial.gd`), highlight and card, the confirmation card, skip buttons, done flags, the tests' structure, the displacement readout.
- New: predicates cylinders_increased, displacement_up(percent), speed_reached(20 km/h), build_saved; the ride-assist flag and the stall restart; the stuck hint; the before/after card; the idle gate for the Dyno button; contextual tips.
- Gone: the old basics, size and firing lessons and their tests; the exact-value `near()` checks.

## Not yet checked
- Phone: the card sits bottom centre between the touch pads; how the settings panel opens on touch and whether the card covers STARTER or THROTTLE is unverified. Run the phone layout check before writing the final card text.
- The ride assist, the stall restart and the 20 km/h pass have not been built or timed.
- The before/after card: displacement is cheap; peak power needs a dyno run, so it is left out unless the numbers are cheap to get.
- The brake-to-stop outcome and the touch and gamepad versions of the ride are untested.
- Other bikes: only the Ninja 300 has been measured as a safe tutorial bike.
