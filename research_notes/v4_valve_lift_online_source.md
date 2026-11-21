# Panigale V4 Valve Lift — Citable Online Source (Brief)

| Field | Value |
|---|---|
| Task | kanban `t_b69ad656` |
| Author / date / status | @researcher · 2026-11-21 · for @steve acceptance |
| Question | Open, citable ONLINE source for Ducati Panigale V4 valve lift (IN + EX, mm); confirm or correct held 12.40 / 10.80 mm |
| Preset covered | `ducati_panigale_v4` (1103, 2018–2024 family) |
| Labels used | **MEASURED** = physical measurement in a cited teardown; **OEM** = manufacturer publication; **VERBATIM** = exact quote; **COMPUTED** = arithmetic by me from sourced figures; **ESTIMATE** = unsourced reasoned value |
| Related notes | `research_notes/v4_desmo_rrr_geometry_note.md` (§3), `docs/engine_physics/13_sources.md` (ledger row: Cycle World dePrato teardown) |

## Summary

1. **Held figures CONFIRMED — no correction.** The primary online source **opens** (live-verified 2026-11-21, HTTP 200, full text extracted) and states VERBATIM: *"Intake valve lift is 0.488 inch, exhaust valve lift is 0.425 inch."* [S1] **COMPUTED:** 0.488 in × 25.4 = 12.3952 → **IN 12.40 mm**; 0.425 in × 25.4 = 10.795 → **EX 10.80 mm** — identical to the held numbers. A verified Wayback mirror (22 captures, 2022-05-05 → 2026-06-11) carries the same caption, so the citation survives link rot [S1-WB].
2. **New find (OEM):** Ducati officially publishes a cam-lift **delta** for the MY25 (2025, seventh-generation) Panigale V4: *"the new camshafts have higher lift (+ 0.75 mm for the intake cam and + 0.45 mm for the exhaust cam)"* [S2a][S2b][S2c]. This appears on the official Ducati engine pages (US + India locales, both live-verified) and in the official MY25 brochure PDF (Jan 2025, opens), plus a verified Wayback mirror [S2-WB]. It is a **delta for the 2025+ generation** — it does not change the held figures, which apply to the 2018–2024 1103 the preset targets. Ducati still publishes **no absolute valve-lift figure** for any production V4.
3. **Classification / confidence:** [S1] = **MEASURED** teardown by Bruno dePrato (established technical journalist; own teardown photos, production Euro 5-era 1103) → **confidence HIGH** for absolute lift of the 2018–2024 1103; it is journalism, not an OEM spec sheet. [S2a-c] = **OEM** → **confidence HIGH** for the delta itself. Total Motorcycle / RevZilla repeat the OEM delta wording = secondary press corroboration only [C1][C2].
4. **Recommendation:** the preset lift correction (6.0/5.0 → 12.40/10.80 mm) can rest on [S1] with [S1-WB] as durability mirror. If the preset's scope ever extends to the 2025+ V4, the implied lifts are **COMPUTED ≈ IN 13.15 mm / EX 11.25 mm** ([S1] baseline + [S2] delta) — derived, not sourced absolute values (see §2 caveat).

## 1. Primary source — absolute valve lift, 1103 (2018–2024)

| Field | Value |
|---|---|
| Article | "Desmo or Not: Ducati's V-4 Panigale and Granturismo" (page title: *Desmo or Not?*) |
| Author | Bruno dePrato (teardown + photo credit on the caption: "Bruno dePrato") |
| Outlet | Cycle World |
| Published | 2022-05-05 (`"created_date":"2022-05-05T20:31:31.826Z"` in page JSON; earliest Wayback capture 5 May 2022) |
| URL (live) | https://www.cycleworld.com/story/motorcycle-news/ducati-v-4-panigale-and-granturismo-engines-explained/ [S1] |
| URL (mirror) | http://web.archive.org/web/20260611231341/https://www.cycleworld.com/story/motorcycle-news/ducati-v-4-panigale-and-granturismo-engines-explained/ [S1-WB] |

**VERBATIM quote (photo caption of the desmo camshafts, full sentence chain as it appears):**

> "Desmo camshafts are unmistakable. Note that the large-diameter closing cam lobes feature a thinner section with reduced surface area: This is where they still bear against the follower, but do not operate the valve which is in its opening phase—a nice touch! Inlets open at 18 degrees BTDC and close 57.5 degrees ABDC; exhausts open at 60 degrees BBDC and close at 27 degrees ATDC, resulting in 45 degrees of overlap. **Intake valve lift is 0.488 inch, exhaust valve lift is 0.425 inch.**" — Bruno dePrato [S1][S1-WB]

**Conversion (COMPUTED, ×25.4 mm/in):**

| Valve | Sourced (in) | × 25.4 | Rounded | Held figure | Verdict |
|---|---|---|---|---|---|
| Intake | 0.488 | 12.3952 mm | **12.40 mm** | 12.40 mm | **CONFIRMED** |
| Exhaust | 0.425 | 10.795 mm | **10.80 mm** | 10.80 mm | **CONFIRMED** |

**Verification log (this pass, 2026-11-21):**

| Check | Method | Result |
|---|---|---|
| Live URL opens | `web_extract` (HTTP 200) | Full text retrieved (30,624 clean chars); lift sentence present verbatim |
| Live URL contains quote | full-text grep of extraction | Match: "Intake valve lift is 0.488 inch, exhaust valve lift is 0.425 inch." |
| Wayback mirror opens | `web_extract` of snapshot 20260611231341 | Retrieved (42,021 chars); toolbar shows 22 captures, 5 May 2022 – 11 Jun 2026 |
| Wayback mirror contains quote | full-text grep | Identical caption present |
| Publication date | archived raw HTML JSON | `created_date 2022-05-05T20:31:31.826Z` |

**Classification:** MEASURED teardown (physical inspection/measurement of a production engine; the same article states "In street-legal Euro 5 trim, it generates 215.5 hp at 13,000 rpm", fixing the engine era). Not OEM-official, not forum. **Confidence: HIGH** — it is the only free source anywhere that gives absolute V4 valve-lift numbers, its author is a named professional engine teardown journalist, and the figures are internally consistent (timing 255.5°/267°, overlap 45° all cross-check within the same caption, per geometry note §3).

## 2. OEM source — MY25 cam-lift delta (2025+ generation)

| Field | Value |
|---|---|
| Publisher | Ducati (OEM) |
| Pages (live-verified 2026-11-21) | https://www.ducati.com/us/en/bikes/panigale/panigale-v4/engine [S2a] · https://www.ducati.com/in/en/bikes/panigale/panigale-v4/engine [S2b] — section "New camshafts", MY25 imagery |
| Brochure PDF (opens; dated January 2025) | https://assets.ctfassets.net/x7j9qwvpvr5s/5TX2MDoXVXrFVHDfcgPOd2/e4cfc9a4c13dd32f003dc8d46da6b2d6/Brochure_MY25_Panigale_V4_7G_ENG_Web.pdf [S2c] |
| Mirror (verified) | http://web.archive.org/web/20260611135021/https://www.ducati.com/us/en/bikes/panigale/panigale-v4/engine [S2-WB] (7 captures, 27 Nov 2021 – 11 Jun 2026; sentence present) |

**VERBATIM quote (identical wording on [S2a][S2b][S2c], under heading "New camshafts"):**

> "As for maximum power, the new camshafts have higher lift (+ 0.75 mm for the intake cam and + 0.45 mm for the exhaust cam) and are also lighter thanks to larger lightening holes and narrower toothed drive wheels. The lengths of the variable-height intake ducts have been modified to match intake to the new lifts; the long-duct configuration is increased by 5 mm, while the short-duct configuration is reduced by 10 mm." [S2a][S2c]

**Context (same page/brochure, VERBATIM):** the MY25 Panigale V4 is "the seventh generation" mounting the "1103 cc Desmosedici Stradale", Euro 5+, valves "34 mm in diameter … exhaust valves measuring 27.5 mm" [S2a][S2c].

**What the OEM delta does and does not give:**

| Item | Status |
|---|---|
| Delta vs previous generation | **OEM, HIGH confidence**: +0.75 mm IN cam / +0.45 mm EX cam |
| Absolute MY25 lift | **NOT published**. If [S1] baseline + [S2] delta is applied: **COMPUTED** IN ≈ 12.3952 + 0.75 = **13.15 mm**, EX ≈ 10.795 + 0.45 = **11.25 mm** |
| Caveat on that computation | Ducati says "for the intake **cam**" / "exhaust **cam**" — a cam-lobe delta. Desmo opener rocker ratio is ESTIMATE ≈ 1.0–1.1 (geometry note §1.2), so valve-side delta ≈ cam delta within ~10%. Label any 13.15/11.25 as **COMPUTED from OEM delta + MEASURED baseline**, never as sourced absolute values |
| Baseline identity | Ducati does not explicitly state the comparison baseline; "new camshafts … higher lift" on the seventh-generation model page reasonably reads as vs the outgoing 2018–2024 1103 cams that [S1] measured |

**Secondary corroboration (press republishing the OEM wording — cite only as backup):** Total Motorcycle 2025 Panigale V4 review: "cams with a different profile and a higher lift value (+0.75 on the intake, +0.45 on the exhaust)" [C1]; RevZilla 2025 first ride: "updated cams with a hair more lift on both intake (0.75 mm) and exhaust (0.45 mm)" [C2].

## 3. Verdict vs the held figures

| Quantity | Held | Sourced | Verdict |
|---|---|---|---|
| IN valve lift (1103, 2018–2024) | 12.40 mm | 0.488 in = 12.3952 mm [S1] | **CONFIRMED** (held value is the 2-dp rounding) |
| EX valve lift (1103, 2018–2024) | 10.80 mm | 0.425 in = 10.795 mm [S1] | **CONFIRMED** (held value is the 2-dp rounding) |
| MY25+ (2025, gen 7) lift | — (out of preset scope) | delta only: +0.75/+0.45 mm [S2]; implied ≈ 13.15/11.25 mm **COMPUTED** | scope note for @steve: if preset scope ever moves to gen 7, do not reuse 12.40/10.80 |
| V4 R (998) lift | — (out of preset scope) | unpublished; OEM-qualitative only ("greater valve lift", ledger [22]) | gap, unchanged |

## 4. Uncertainty

- **[S1] is measured journalism, not an OEM spec sheet.** Ducati has never published absolute valve lift for any production V4 (consistent with CONFIRMED UNOBTAINABLE item 4 in `v4_desmo_rrr_geometry_note.md` §1.3). [S1] remains the highest-class free source for the absolute number.
- **Engine-era scope of [S1]:** Euro 4/5-era 1103 (2018–2024), which is exactly the preset's target family. The 2025+ gen-7 cams differ by OEM statement [S2]; V4 R cams differ by OEM statement (ledger [22]).
- **[S2] delta baseline is implicit**, not stated ("higher lift" vs the previous camshafts). Reading it as vs the 2018–2024 1103 cams is the natural interpretation on a gen-7 model page but is my inference, not a quote.
- **Cam-vs-valve ambiguity in [S2]:** the delta is worded for the "intake cam"/"exhaust cam"; converting to valve lift needs the ESTIMATE opener ratio (~1.0–1.1). Only the delta itself is OEM-firm.
- **Durability:** both primary URLs were live-verified today and both have verified Wayback mirrors ([S1-WB] 22 captures since 2022-05-05; [S2-WB] 7 captures since 2021-11-27). Ledger rows should carry live + mirror URLs.
- **Rounding:** 12.3952 → 12.40 and 10.795 → 10.80 are roundings to 2 dp; the held values already use this convention.

## 5. Counterevidence

- **No conflicting lift figure found in any source class.** Ducati OEM pages/brochures publish valve *diameters* (34/27.5 mm) but no absolute lift [S2a][S2c]; no independent second MEASURED teardown with V4 lift numbers exists in free sources (searches logged in §6). Every numeric lift hit found online either traces to dePrato's article or to the OEM delta wording.
- **Timing (not lift) discrepancy carried from the geometry note:** Cameron's launch report says 26° overlap vs dePrato's measured 45° [ledger 19 vs 14] — preserved there; irrelevant to the lift question but noted so the ledger stays honest.
- **Forum threads** (ducatiforum.com "V4 Cam timing", "Panigale V4 2020 Camshafts Installation", "21 SF V4 Cam Timing") discuss timing at 1 mm lift etc. — **excluded**: forums fail the citation bar (primary sources only).
- **bikeboy.org** cam-spec compilation predates the V4 (latest revision April 2014) and is a hobbyist source — excluded, as already ruled in geometry note §6.4.

## 6. Gaps

1. **Absolute valve lift for V4 R (998, MY2019+):** still unpublished (OEM says only "greater valve lift" [ledger 22]). Route if ever needed: workshop manual / physical measurement.
2. **Absolute valve lift for MY25+ (gen 7, 2025+):** unpublished; only the OEM delta [S2]. Route: same as above, or press teardown of a 2025 engine (none indexed as of today).
3. **No independent second measured source** for the 1103 absolute lift. Searches run 2026-11-21: `"0.488" OR "0.425" Panigale V4 dePrato`; `"Panigale V4" "valve lift" intake exhaust mm desmodromic specification`; `"Panigale V4" "12.4 mm" OR "10.8 mm" valve lift`; `Desmosedici Stradale "alzata valvole" Panigale V4 mm` (Italian); `Ducati Panigale V4 engine valve lift mm cam timing degrees teardown`; `"Desmosedici Stradale" valve lift mm specification camshaft`. Result: zero independent absolute-lift sources beyond [S1]; the only new numeric material was the OEM delta [S2].
4. **Desmo clearance (lash) values and lobe program** remain unobtainable free (unchanged from geometry note §1.3).

## Evidence

| # | Claim (as stated in this brief) | Citation (URL) | Accessed |
|---|---|---|---|
| E1 | "Intake valve lift is 0.488 inch, exhaust valve lift is 0.425 inch" — VERBATIM caption, Bruno dePrato teardown of the 1103 Panigale V4 desmo head; live URL opens; timing 18/57.5 + 60/27, overlap 45° in same caption; Euro 5 215.5 hp @ 13,000 rpm fixes engine era | [S1] https://www.cycleworld.com/story/motorcycle-news/ducati-v-4-panigale-and-granturismo-engines-explained/ | 2026-11-21 (live HTTP 200, full text extracted, quote grepped) |
| E2 | Same article, archived: identical caption; 22 captures 5 May 2022 – 11 Jun 2026; page JSON `created_date 2022-05-05T20:31:31.826Z` | [S1-WB] http://web.archive.org/web/20260611231341/https://www.cycleworld.com/story/motorcycle-news/ducati-v-4-panigale-and-granturismo-engines-explained/ | 2026-11-21 (snapshot fetched, quote grepped) |
| E3 | IN 12.3952 mm / EX 10.795 mm | COMPUTED from E1 (×25.4, python) | 2026-11-21 |
| E4 | "the new camshafts have higher lift (+ 0.75 mm for the intake cam and + 0.45 mm for the exhaust cam)" — VERBATIM, section "New camshafts", MY25 Panigale V4 engine page (US locale); gen-7, 1103 cc, Euro 5+, valves 34/27.5 mm on same page | [S2a] https://www.ducati.com/us/en/bikes/panigale/panigale-v4/engine | 2026-11-21 (live, full text extracted, quote grepped) |
| E5 | Identical sentence on India-locale engine page | [S2b] https://www.ducati.com/in/en/bikes/panigale/panigale-v4/engine | 2026-11-21 (live, quote grepped) |
| E6 | Identical sentence in official MY25 Panigale V4 brochure PDF, dated January 2025, under "New camshafts"; "seventh generation"; 1103 cc Desmosedici Stradale | [S2c] https://assets.ctfassets.net/x7j9qwvpvr5s/5TX2MDoXVXrFVHDfcgPOd2/e4cfc9a4c13dd32f003dc8d46da6b2d6/Brochure_MY25_Panigale_V4_7G_ENG_Web.pdf | 2026-11-21 (PDF opened, text extracted, quote grepped) |
| E7 | Archived US engine page carries the same sentence; 7 captures 27 Nov 2021 – 11 Jun 2026 | [S2-WB] http://web.archive.org/web/20260611135021/https://www.ducati.com/us/en/bikes/panigale/panigale-v4/engine | 2026-11-21 (snapshot fetched, quote grepped) |
| E8 | Press corroboration of the OEM delta: "higher lift value (+0.75 on the intake, +0.45 on the exhaust)" | [C1] https://www.totalmotorcycle.com/motorcycles/2025/2025-ducati-panigale-v4 | 2026-11-21 (search snippet; not required for acceptance) |
| E9 | Press corroboration: "more lift on both intake (0.75 mm) and exhaust (0.45 mm)" | [C2] https://www.revzilla.com/common-tread/2025-ducati-panigale-v4-first-ride-motorcycle-review | 2026-11-21 (search snippet; not required for acceptance) |
| E10 | MY25 implied absolute lift ≈ 13.15/11.25 mm | COMPUTED from E1 + E4 (baseline + delta; cam-vs-valve caveat §2) | 2026-11-21 |

## Sources

[S1] https://www.cycleworld.com/story/motorcycle-news/ducati-v-4-panigale-and-granturismo-engines-explained/ — Cycle World: "Desmo or Not: Ducati's V-4 Panigale and Granturismo" (Bruno dePrato, 2022-05-05) — MEASURED teardown; ledger row already exists (`docs/engine_physics/13_sources.md`, Cycle World "Desmo or Not?" entry)
[S1-WB] http://web.archive.org/web/20260611231341/https://www.cycleworld.com/story/motorcycle-news/ducati-v-4-panigale-and-granturismo-engines-explained/ — Wayback mirror of [S1]
[S2a] https://www.ducati.com/us/en/bikes/panigale/panigale-v4/engine — Ducati official: Panigale V4 (MY25) engine page, US locale — OEM
[S2b] https://www.ducati.com/in/en/bikes/panigale/panigale-v4/engine — same page, India locale — OEM
[S2c] https://assets.ctfassets.net/x7j9qwvpvr5s/5TX2MDoXVXrFVHDfcgPOd2/e4cfc9a4c13dd32f003dc8d46da6b2d6/Brochure_MY25_Panigale_V4_7G_ENG_Web.pdf — Ducati official MY25 Panigale V4 brochure (Jan 2025) — OEM PDF
[S2-WB] http://web.archive.org/web/20260611135021/https://www.ducati.com/us/en/bikes/panigale/panigale-v4/engine — Wayback mirror of [S2a]
[C1] https://www.totalmotorcycle.com/motorcycles/2025/2025-ducati-panigale-v4 — Total Motorcycle 2025 Panigale V4 review (corroboration only)
[C2] https://www.revzilla.com/common-tread/2025-ducati-panigale-v4-first-ride-motorcycle-review — RevZilla 2025 Panigale V4 S first ride (corroboration only)

**Post-acceptance note (pipeline rule):** on @steve acceptance, @researcher will append [S1-WB], [S2a], [S2c], [S2-WB] rows to `docs/engine_physics/13_sources.md` (citation hygiene is mine); the preset lift change itself belongs to the owner's follow-up card, not this brief.
