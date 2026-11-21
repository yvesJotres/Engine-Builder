# Live exhaust wave validation

The four-stroke wave solver is opt-in. `tests/integration/exhaust/live_exhaust_idle_test.gd` checks three motorcycle presets during idle and throttle opening and closing, plus transitions between the estimated-loss and wave paths. It checks stability, not accuracy against measured pressure.

`tools/diagnostics/exhaust_operating_points.gd` compares fixed-speed holds with the wave solver on and off at 3,000, 6,000 and 10,000 rpm and 25% and 100% throttle. It averages each physics step over one second after half a second of warmup, which avoids severe phase aliasing from sampling instantaneous torque once per 60 Hz frame. The hold forces engine speed and is not a loaded vehicle simulation or a measured dyno test.

On a Windows desktop, one run at 10,000 rpm and full throttle returned 24.28 N·m off versus 22.65 on for the CBR250RR; its mean reported pressure was 104.2 versus 146.0 kPa absolute. The ZX-25R returned 22.23 versus 22.20 N·m and 103.8 versus 151.6 kPa. The off pressure is a mean-loss estimate, while the on pressure is an instantaneous pipe pressure averaged over the hold; these differences are not evidence either model is accurate. The reported CPU cost sums separate physics-step calls and is not representative of frame spikes or Android performance.

Longer convergence checks, measured pressure traces and dyno comparisons at matched operating points, and device profiling are needed before enabling the solver by default. The historical report of a 45 kPa idle collapse did not recur in the tested presets; brief excursions between the 60 Hz stability samples are not excluded.
