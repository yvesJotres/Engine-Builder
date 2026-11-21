# Antislop UI/UX refine: visual audit findings and rewrite brief

Date: 2026-11-20. Author: Steve (leader). Owner: @builder. Mode: antislop DURING (rules applied while rewriting, ends with a Delivery Gate report).
Skill: `C:\Users\Yves Caesario\.hermes\skills\antislop\SKILL.md` (v3.2.31). Rules embedded below so the card is self-contained.

## Shape status (2026-11-21): the phone is landscape-only

Superseding ruling (Yves, 2026-11-21; landed in card t_bd20d7e2): Android runs landscape and nothing else. `project.godot` `[display] window/handheld/orientation=4` ("Sensor Landscape"), which Godot 4.7.2's Android exporter writes as manifest `android:screenOrientation=(type 0x10)0xb` = Android `userLandscape` (11) — both landscape faces, portrait impossible. The sheet rule is width-only: `PanelTheme.is_compact()` is `viewport.x < COMPACT_WIDTH` (760.0), no aspect/portrait branch; a tall window that is not narrow takes the desktop left column, intended. Authority for the constraint: `docs/ui_design/engine_builder_ui.html`, System > "Landscape only".

Everything below that was measured on an upright phone is HISTORICAL — it records what Steve saw on 2026-11-20, before the portrait presentation was removed: the `phone upright 540x960` row of the evidence table, the F28-F31 findings as written, rule 3's `(upright and landscape)` and criterion 4's upright pair. Do not re-test an upright shape; test the narrow landscape sheet (720x400, which `tools/diagnostics/panel_screens.gd` shoots today alongside 1920x1080 and 960x540).

## Evidence base

Nine screens captured from the real game (windowed Godot 4.7.2, rigs in `tools/diagnostics/`), then visually inspected by Steve. PNGs in `tools/diagnostics/out/`:

| Screen | File | Rig |
|---|---|---|
| Title menu | ui_main_menu.png | main_menu_shot.gd |
| Play HUD + toast | ui_play_toast.png | ui_screens.gd |
| Pause modal | ui_pause.png | ui_screens.gd |
| Dyno dialog | ui_dyno.png | ui_screens.gd |
| Launcher | ui_launcher.png | ui_screens.gd |
| Render progress | ui_render.png | ui_screens.gd |
| Setup panel, phone upright 540x960 — historical shape, see Shape status | panel_phone_upright.png | panel_screens.gd |
| Cluster dial at cruise | cluster_dial_cruise.png | cluster_screens.gd |
| Cluster bar at limiter | cluster_bar_limiter.png | cluster_screens.gd |

Baseline: HEAD 944dc8a, 27 dirty files under scripts/ui, scripts/controls, scenes, docs/ui_design. Pre-existing dirty set is not this card's debt; do not commit anything.

## Antislop rules applied (the bar)

1. Contrast: body text >= 4.5:1, large text >= 3:1, UI component boundaries >= 3:1 (WCAG AA). Fix at the token level, not per-screen opacity hacks.
2. Touch targets >= 44x44 px on phone viewports.
3. Zero clipped text, zero mid-glyph cuts, zero horizontal overflow, zero foreground/background text collisions at 1920x1080 and 540x960 (upright and landscape). *(upright half is historical — the live pair is 1920x1080 and 960x540, plus the 720x400 narrow sheet)*
4. One semantic role per colour: accent = primary action only. Selected tab, toggled-on option, and active view must be visually distinct states. Danger styling reserved for destructive actions. Status lamps get off/on/warning encodings.
5. Every control shows its real state: enabled, hover, pressed, focused (gamepad/keyboard ring), disabled. Flat identical fills that read as disabled are slop.
6. One alignment grid per region. One spacing scale (tokens), not eyeballed gaps.
7. No placeholder or dev copy in player-facing UI: no raw enums (four_stroke), no leaked flags (built-in), no unlabelled tokens (1/4), no colour-word legends.
8. Modals are modal: scrim over viewport and HUD, background input blocked, live debug/toast overlays hidden.
9. Number formatting consistent everywhere (pick one thousands convention, define it in the theme, apply it).
10. Focal hierarchy: one primary per screen; the hero render is not buried under a flat dim layer.

## Findings per screen (itemised, from visual inspection)

### Title menu (ui_main_menu.png)
- F1. Whole frame washed by a flat dark overlay; hero bike reads as a smudge. Grade the hero (directional light/vignette in main_menu scene), keep menu legible.
- F2. Play button: muddy fill, border brighter than fill (inverted emphasis). Make primary vivid, label contrast >= 4.5:1.
- F3. Mixed alignment: title/tagline left, button labels centred. Left-align the column.
- F4. Quit: thin red outline on near-black reads disabled. Give destructive a distinct, legible treatment.
- F5. Helper line "Starts on a blank engine" and version footer low contrast.
- F6. "built-in" in v0.1.5 footer reads as a leaked dev flag. Use a real channel word (e.g. stable) or drop it.
- F7. Horizon seam runs behind the button stack; stray cropped cylinder prop at bottom-right. Recompose camera/props in main_menu.tscn (no model geometry edits).
- F8. Uneven vertical rhythm between groups. Apply the spacing scale.

### Launcher (ui_launcher.png)
- F9. White Play label on mid-orange fails AA. Dark label or deeper fill.
- F10. Meta line "Engine simulator · v0.1.5 · built-in" dim, separators faint; same built-in leak as F6.
- F11. "Up to date · build 58" is inert text: give the success state a colour/icon cue.
- F12. Uneven gaps title/rule/meta/status/button; decorative rule matches no width. Normalize.
- F13. No focus ring on Play. Add keyboard/gamepad focus state.

### Play HUD (ui_play_toast.png)
- F14. Dev perf strip (Frame Rate/Time/GPU/RAM/VRAM) shipped in play view, flush to window edges. Hide by default in play (keep the dev toggle), inset when shown, collapse on phone.
- F15. ENGINE STATS last telemetry line clipped mid-glyph by panel bottom edge (repeats in pause, dyno, render, cluster shots). Size to content or scroll, never clip.
- F16. Orange underline means three things at once: active tab (Engine), toggled option (Transparent Engine), active view (Builds). Distinct states per rule 4.
- F17. TANK FILLED toast: bare outline pill, weak contrast, no fill. Restyle; keep copy short.
- F18. Stepper chevrons tiny, low contrast, crammed at input edge; >= 44 px hit area on touch.
- F19. Bottom keyboard/pad help block cramped, wraps awkwardly, low contrast; hide keyboard hints on touch devices.
- F20. Cluster over front wheel: translucent card lets spokes through, gauge contrast drops. Opaque or heavier scrim behind cluster.

### Pause (ui_pause.png)
- F21. No scrim: HUD and viewport stay full brightness, modality unclear. Add 40-60% scrim over everything behind the card, block background input.
- F22. Toast + perf strip + green IGNITION stay live-looking while paused. Hide/neutralize.
- F23. Subtitle "Esc, Start or Back to resume" low contrast; it carries the only dismiss instruction.
- F24. Secondary buttons read disabled (flat slate + thin border). Real enabled styling per rule 5.
- F25. Mixed alignment: left title, centred labels. Pick one.
- F26. No visible focus ring for gamepad/keyboard. Add.
- F27. The Lessons list added by card t_683b760f lands in this menu: style it to the same system (this card runs after it).

### Setup panel (panel_phone_upright.png, left column of play shots) — HISTORICAL: upright capture, pre-2026-11-21
- F28. HARD GATE FAIL: top telemetry bar clipped at left viewport edge on phone ("e 8.96ms"). Hide/collapse on phone.
- F29. HARD GATE FAIL: last stepper row sliced by viewport bottom, no scroll affordance, no grabber, no bottom inset. Scroll container with fade/padding.
- F30. HARD GATE FAIL: sheet is translucent with no scrim; background stats text ("Mixture target...", "Knocks off...") bleeds through and collides with both tab rows. Opaque sheet or scrim.
- F31. Reset engine button clipped at panel bottom (desktop too). Same scroll fix as F29.
- F32. Tab rows: 8 tabs in 2 ragged rows, uneven rhythm, inactive labels dim. Regroup, raise contrast, >= 44 px targets.
- F33. Stroke type shows raw enum four_stroke. Human label "Four-stroke" (display only, do not change the stored value).
- F34. IGNITION: RUN (K): keyboard hint meaningless on touch; hide "(K)" there. Primary controls sit outside thumb reach; note as layout finding, fix only if cheap within the sheet structure.
- F35. HOLD TO START press-and-hold conflicts with sheet scroll on touch; verify the gesture still works after the scroll fix (touch_controls_test covers levers; report if hold-start needs its own gesture guard).

### Engine stats (all right-panel shots)
- F36. Clipped bottom lines (F15). Monospace dump has no grouping; add section headers (DYNO CELL, TELEMETRY, TEMPERATURE & MIXTURE already exist as concepts), raise contrast.
- F37. Telemetry contradiction: stats read RPM 0 while HUD shows 9000 rpm at cruise (cluster shots). Investigate the read path in engine_stats.gd. If the cause sits in sim state outside UI ownership, REPORT it, do not edit sim files.

### Cluster, dial variant (cluster_dial_cruise.png)
- F38. All six lamps (N, ABS, LC, QS, SHIFT, FUEL) identical dim grey: no off/on/warning encoding. N green when neutral, SHIFT amber then red/flash near limiter, FUEL amber on low, others lit only when active.
- F39. No x1000 legend on the dial face (0-16 vs "9 000 RPM" readout).
- F40. Orange needle tip on white progress arc: lowest-contrast pairing, tip position hidden. Rework arc/needle colours.
- F41. Needle crosses tick labels; labels sit in the sweep radius. Move labels off the sweep band.
- F42. Red-zone minor ticks drawn red on red arc: invisible. Recolour.
- F43. Digital RPM squeezed between 0 and 16 labels at dial bottom; clearance.
- F44. White progress fill over the normal range mixes progress-bar and tach metaphors. Pick one encoding.
- F45. Fuel bar: no scale, no %, no low-fuel colour, near-invisible track, label/bar misaligned, a few px tall. Visible track, % or ticks, low-fuel amber, taller bar, aligned label.
- F46. Footer "RANGE 161 KM 1/5": 1/5 unlabelled. Grep what it means; label it or remove it. Footer contrast up.
- F47. Gear/speed/fuel row: three baselines, ragged. One grid.

### Cluster, bar variant (cluster_bar_limiter.png)
- F48. No redline zone on the bar: monochrome white segments, top end just dim. Colour the redline band.
- F49. No limiter state: at the limiter the bar looks like mid-rev. Flash/pulse/hue shift at cut.
- F50. SHIFT lamp white, not warning-coloured (see F38).
- F51. Uniform thin segments, no major/minor grouping; scale labels small and dim; no x1000 unit on the bar scale.
- F52. Bar fill vs digital readout not visually linked (fill ~14.5k, digital 14 900). Add a cursor/marker or align the segment count to the value.
- F53. Right block cramped: 14 900 RPM and 118 KM/H crowd; gear cell isolated with dead gap. Rebalance.
- F54. Bar variant has no fuel quantity at all (only lamp + RANGE). Add the same fuel bar as dial variant.

### Dyno dialog (ui_dyno.png)
- F55. Legend is colour-words ("Torque: blue · Power: amber..."). Swatches + labels; colour-blind safe.
- F56. Phantom grey reference series promised, none plotted. Empty state: "No reference saved" or hide the entry.
- F57. Blue + amber translucent fills blend to olive mud mid-range. Line-only or clearly separated fills.
- F58. Red vertical rev-limit line unlabelled. Annotate.
- F59. Dual axes (6-16 N·m vs 4-14 hp) not zero-aligned; crossing point misleading. Align or annotate the scales.
- F60. Peak callouts crowd/overlap the top gridline. Clearance.
- F61. Per-gear table row 3 clipped at panel bottom. Scroll/overflow.
- F62. Thousands separators inconsistent: "8 600" on gauge vs "8599 rpm" in results. One convention (rule 9).
- F63. Result column flat hierarchy: headings share body weight. Section headings.
- F64. Dead plot region 0 to ~2.7k rpm unexplained; start axes at idle or annotate.

### Render progress (ui_render.png)
- F65. Not modal: no scrim, background controls live mid-render (state can mutate during export). Scrim + input block.
- F66. No Cancel. If the render path exposes a cancel hook, wire it; if not, REPORT the gap, do not fake a dead button.
- F67. Redundant two-line copy ("Rendering sound" / "Rendering engine sound… 64%"): one title, right-aligned % on the bar row, ellipsis only when indeterminate.
- F68. Bar track near-invisible, ~4 px thin, cramped card padding. Visible track, taller bar, real padding.
- F69. No completion/failure copy. Add terminal states (saved path / error + retry).

### Loading screen
- F70. Not captured: tools/diagnostics/loading_shots.gd is missing (only its .uid sidecar exists). Recreate a minimal capture rig or capture via ui_screens pattern; apply the same modal/contrast/spacing rules. Do not ship the orphan sidecar without its source.

## Gate contract (read from the enforcing files this session)

- `tests/unit/ui/ui_theme_test.gd`: every :root hex token in `docs/ui_design/engine_builder_ui.html` must equal the matching UiTheme constant (>= 24 tokens compared), fonts for 3 faces x 4 weights must not be fallback, 9 type variations must exist. **Theme and mockup :root move in lockstep in this card, or this test fails.**
- `run_test.bat --ui` runs GROUPS=controls/ structure/ visual/ only. It does NOT cover tests/unit/ui. Run BOTH: `run_test.bat --ui` and `run_test.bat ui/` (raw filter).
- `tests/unit/structure/layout_test.gd`: required paths incl. scripts/ui/motion_blur.gd, no code under assets/, no stale references. Keep file homes.
- `tests/visual/ui/touch_controls_test.gd`, `touch_release_test.gd`: headless touch PASS/FAIL with frame budget.
- Capture rigs: ui_screens.gd, main_menu_shot.gd, panel_screens.gd, cluster_screens.gd (all exit 0 today).

## Acceptance criteria

1. ui_theme_test PASS; run_test.bat --ui green; run_test.bat ui/ green; touch tests PASS. Paste real output.
2. Headless main run: zero SCRIPT ERROR.
3. All four capture rigs re-run; before/after PNGs side by side in tools/diagnostics/out/ (preserve the current set as *_before.png). Steve re-inspects visually; his eye is the acceptance gate for look, metrics support it.
4. Rules 1-3 above hold on every captured screen, desktop and phone (upright + landscape). *(upright superseded 2026-11-21: landscape only — 1920x1080, 960x540, 720x400)*
5. Findings F1-F70 addressed or explicitly reported as a gap with reason (F37 sim-side, F66 cancel hook, F34 reach are the known escape hatches).
6. No git add/commit/push, no version bump, no export_presets.cfg or .gitignore edits, no edits under scripts/sim, scripts/engine, scripts/exhaust, scripts/audio or any equation file. Display-only changes (F33) must not alter stored values.
7. No test threshold lowered to go green. If a test asserts an old token value that legitimately changed, mockup + theme + test move together and the delta is reported.
8. No per-screen opacity/colour hacks to fake contrast: fixes land in ui_theme.gd tokens and shared styles.

## Stop condition

One goal-mode pass, theme first then surfaces in the order above. If a surface resists (missing hook, sim-side cause), report the gap and move on. Do not loop. End with a Delivery Gate report: per-rule PASS/FAIL, gate output, capture paths, gap list.