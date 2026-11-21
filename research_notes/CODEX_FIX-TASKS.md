# Codex Tasks — Engine Builder Project

**Generated:** 2026-11-14  
**Owner:** Codex (GPT-5.2 xhigh reasoning)  
**Purpose:** One framed engineering task for Codex, then the dyno-provenance research queue.

---

## CURRENT TASK: Pacejka MF 6.2 tyre model in `Wheel`

**Owner:** Codex (executor). File owner: `@physics`.  
**Outcome:** `Wheel` derives grip from the Pacejka magic formula instead of the current load-independent curve, so grip becomes load-sensitive and shape-accurate, with today's ABS and lock-up behaviour preserved and a cited-coefficient test proving it.

**Context:** `scripts/sim/wheel.gd` returns the same mu at 500 N and 5000 N. That is the core missing piece of natural feel. `docs/NATURAL_FEEL_PLAN.md` Task 1.1 specifies this; `docs/AGENT_SYNC.md` lists the tyre model as not started. `Wheel` has no GDExtension twin, so this is GDScript-only: no parity work, no DLL rebuild.

**Files (only these):**
- `scripts/sim/wheel.gd` (modify)
- `tests/unit/sim/pacejka_test.gd` (new)
- `scripts/sim/engine_spec.gd` (only if per-bike coefficients are added)

Do not touch `gdextension/`, `scripts/model/`, or the uncommitted WIP on the branch.

**Acceptance criteria:**
1. Implement the full MF 6.2 pure-slip force equation (Pacejka, *Tyre and Vehicle Dynamics*, Eq. 4.E1-4.E9 or equivalent), not the simplified sketch in the plan. Cite the exact source and the coefficient set used.
2. `Fx(kappa=0.12, Fz) = 1.05 x Fz +/- 5%` and `Fx(kappa -> 1, Fz) = 0.75 x Fz +/- 5%` at the default load.
3. Load sensitivity is real: effective mu = Fx/Fz falls as Fz rises. Test at two loads (for example 1 kN and 3 kN) and assert the drop.
4. New `tests/unit/sim/pacejka_test.gd`: tagged `[hand]`/`[table]`, checks zero-slip stiffness, peak, post-peak falloff, sign symmetry (engine braking), and load sensitivity against hand-evaluated values.
5. Existing sim group stays green: `run_test.bat sim/` exits 0. If `Wheel.mu()`'s public contract must change, update `wheel_test.gd` minimally and justify it in the return.
6. Coefficients come from a published motorcycle set, or are labelled placeholders with a TODO naming the intended source. No fudge factors, no per-bike power/torque multipliers (`GEMINI.md` 5).
7. No `.cpp`/`.h` change, so `run_test.bat --check-dll` stays quiet.

**Verification (paste-ready):**
```bat
run_test.bat sim/wheel
run_test.bat sim/pacejka
run_test.bat sim/
```

**Stop:** stop when `run_test.bat sim/` is green and the new test passes. Report the coefficient source, the chosen variant (pure lateral vs longitudinal), the measured peak/locked/load-drop numbers, and any deviation from the plan. Do not extend into transient relaxation, combined slip, or camber (explicitly post-plan). If a criterion fails after one focused revision, stop and report the delta.

---

# Research queue (original Codex fix-it tasks, retained)

## 1. What Codex Already Fixes

### Task 1: The R1M Inter-Lab Spread (12% Mystery)
**Location:** `research_notes/dyno_reference_provenance.md` → Yamaha YZF-R1M  
**Why Codex Wins:** Three **identical Dynojet 250i** tests disagree by ~20 hp. The article discusses **SAE vs STD correction** but never names ambient conditions. Codex will parse the nuance.

**Questions to Answer:**
- Is 12% spread normal for Dynojet, or is it the **ambient condition killer**?
- Does "DIN on chart, no ambient" pass the **GOOD ENOUGH** test?
- Can Codex thread the needle between **chart read**, **article-quote**, and **repo metadata**?

**Output:** A layered verdict — *Chart read? Article-quoted? Repo-estimated?*

---

### Task 2: The CBR1000RR-R SP "DIN" Paradox
**Location:** Line 19 (199.76 hp @ 13,900 rpm)  
**The Paradox:** The article claims only **"as printed on chart"** (no ambient data), but the chart watermark says **DIN**. Codex needs to decide if it's a **chart read** or an **article-quoted number**.

**Why Codex:** Needs **xhigh reasoning** to justify why the tester claimed DIN when the chart itself is the only evidence.

---

### Task 3: The CBR250RR SP QS "Ad-Hoc Average"
**Location:** Line 47 (33.1 hp @ 13,250 rpm)  
**The Problem:** An **UNVERIFIED** state because it's an **average of two different dyno runs** (SuperFlow WinDyn + Dynojet Sport+) from different charts.

**Why Codex:** Must **reconcile 35 hp vs 31.06 hp** and see where the 33.1 hp landing spot truly belongs.

---

## 2. What Else Codex Could Fix (Deep-Dive Tasks)

### Task 4: Decoding the "Torque Unit" Confusion
**Location:** `assets/dyno/yamaha_yzf_r1m.json` → Line 12 (`torque_unit`)  
**The Issue:** The file says `lb_ft_engine_equivalent` — but is that **true engine-equivalent torque** or just a **correction factor applied to wheel torque**? The file mentions `80.4 lb-ft @ 8,800 rpm` but doesn't explain the **engine-to-wheel loss** at that peak.

**Why Codex:** Can parse the **curve method description** (Line 18) — *"Digitized from the published stock power trace by colour-threshold extraction..."* — and decide if the torque figure matches the power trace or if it's an **estimated conversion**.

**Questions to Answer:**
- Does the **power trace** (4200–14,200 rpm) peak at 12,700 rpm (178.2 hp) or somewhere else?
- If power peaks at 12,700 rpm and torque peaks at 8,800 rpm, does **80.4 lb-ft** hold up at 8,800 rpm?
- Is `lb_ft_engine_equivalent` a **correction for 21:1 gear ratio** or just **marketing language**?

---

### Task 5: The 14,200 rpm "Tail" Anomaly
**Location:** Same JSON file → `power_samples` array (Line 20–124)  
**The Oddity:** The curve goes from **4,200 rpm to 14,200 rpm** — a **10,000 rpm range**. But the peak power is at **12,700 rpm**, and then it **dips to 169.8 hp at 14,200 rpm**.

**Why Codex:** Can reason through whether this is:
- A **normal power falloff** after the peak (power naturally drops off)
- Or a **digitization artifact** from the 0-200 hp y-axis gridlines
- Or if the **14,200 rpm label** is actually from the **x-axis grid** and not a true data point

**Questions to Answer:**
- At 13,400 rpm (next point after peak), power is **175.2 hp** (Line 100) — only 0.7 hp below peak
- At 13,800 rpm, it's **173.3 hp** — still declining but gently
- At 14,200 rpm, it's **169.8 hp** — still within 2 hp of the 178.2 hp peak
- Is this **normal power falloff** or **digitization noise**?

---

### Task 6: Cross-Validating Against Factory Specs
**Location:** `docs/competitor_analysis.md` → Section 2 (Typical OEM Acceptance Criteria)  
**The Opportunity:** The Yamaha R1M has a **Yamaha factory spec** of **173 hp** (stock, 2015 model year). Your Attack Performance run says **178.2 hp**.

**Why Codex:** Can reason through the **±2% torque curve tolerance** and see if 178.2 hp is:
- A **real 3% uplift** (better running conditions, lighter tires, better weather)
- Or **correction-factor creep** (SAE vs STD) pushing it artificially high

**Questions to Answer:**
- Yamaha's factory spec: **173 hp** (crankshaft, SAE J1349 corrected)
- Attack Performance: **178.2 hp** (wheel, Dynojet 250i, correction factor unknown)
- At 10:1 drivetrain loss (typical for rear-wheel), wheel = **180–185 hp**
- Does **178.2 hp** land in the **expected range** or is it a **statistical outlier**?

---

### Task 7: The SuperFlow vs Dynojet "Average" Reconciliation
**Location:** `assets/dyno/honda_cbr250rr_sp_qs.json`  
**The Problem:** Two dynos, two charts, one averaged curve. SuperFlow says **35 hp**, Dynojet Sport+ says **31.06 hp**. The average is **33.1 hp**.

**Why Codex:** Can reason through the **different dyno modes** (SuperFlow WinDyn V vs Dynojet Research Sport+) and decide if the **35 vs 31 hp gap** is:
- A **mode difference** (SuperFlow's "test mode unknown" problem)
- Or a **correction-factor discrepancy** (one SAE, one STD)
- Or a **digitization error** (reading off 1K rpm steps from different scales)

**Questions to Answer:**
- At what **rpm step** do the two curves diverge?
- Does the **5,000 and 6,000 rpm reading** (the "removed" points) skew the average?
- Is **33.1 hp** a **defensible middle-ground** or a **weak average**?

---

## 3. Deep-Context Tasks (400K Token Scans)

### Task 8: The "Not Stated" Correction Factor Hunt
**Location:** Five dyno JSONs in `assets/dyno/`  
**The Problem:** The **correction standard** is listed as **"Not stated"** for three bikes. Codex can scan the **400K-token context** of all five files and find hidden hints:
- Did someone **mention "DIN"** in a parenthetical note?
- Is there a **web search result** or **article snippet** embedded?
- Does the **chart watermark** say something different from the file metadata?

**Why Codex:** Can parse **metadata + file content + JSON structure** together to find the **hidden correction factor** buried in 400K tokens.

---

## 4. The "Peak Figure" Label Hunt

### Task 9: Every Peak Figure Needs a Label
**Location:** `research_notes/dyno_reference_provenance.md` → Peak figures rows  
**The Problem:** Every peak figure should be labelled by how obtained (**printed**, **chart**, or **repo**). Several are **unlabelled** or **mislabelled**.

**Why Codex:** Can **re-read the Bennetts/BikeSocial article** and decide if 199.76 hp is:
- **Printed** (appears in the article text)
- **Chart** (read off the graph image)
- Or **Repo** (pulled from `assets/dyno/*.json`)

**Questions to Answer:**
- Is **199.76 hp** actually **printed** in the Bennetts text, or is it a **chart read**?
- Does **80.4 lb-ft** appear in the **article** or only on the **chart watermark**?
- Is **167.4 hp** (Cycle World) **printed** or a **chart extraction**?

---

## 5. Codex's "Xhigh Reasoning" Output Format

### Structure
```markdown
# Dyno Reference Provenance — Codex Fix
## 1. The R1M Spread Mystery
## 2. The CBR1000RR-R SP "DIN" Paradox
## 3. The CBR250RR SP QS Average
## 4. The Torque Unit Confusion
## 5. The 14,200 rpm "Tail" Anomaly
## 6. Final Verdict (with confidence score)
```

### Reasoning Layers
1. **Layer 1 — Chart vs Article:** What does the **chart** say? What does the **article text** say?
2. **Layer 2 — Correction Factor:** Is it **SAE**, **STD**, **DIN**, or **uncorrected**?
3. **Layer 3 — Ambient Conditions:** Did they publish **temp, pressure, humidity**, or just say "as printed"?

### Tool Calls (5–7 expected)
- **2 web extracts** to Bennetts and Cycle World pages
- **1 JSON parse** to cross-reference the 5 peak figures
- **1 search** for "DIN" or "SAE" in the article text
- **1 aggregation** of all findings into a final verdict

---

## 6. Your Hybrid Sprint — Codex Slots (Refined)

| Day | Role | Model | Why |
|-----|------|-------|-----|
| **Mon (Plan)** | **Codex Mini** | $0.25/turn, 400K context | Quick spec review, spec-matching |
| **Tue (Bulk Code)** | V4.1 Flash | $0.15/turn, 61.1 agentic | Debug charts, image parsing |
| **Wed (Deep Work)** | **Codex xhigh** | $1.75/turn, 48.98 AA Index | Untangle the 12% R1M spread |
| **Thu (Docs)** | Gemini 2.5 Flash | $0.15/turn, native fusion | Scan 400K tokens of all dyno JSONs |
| **Fri (Refactor)** | **Codex Medium** | $1.25/turn, 46.58 AA Index | Justify the "DIN on chart" verdict |
| **Sat (Chat)** | Haiku 5.5 | $0.10/turn, 1.44s TTFT | Routing & final routing decisions |
| **Sun (Rest)** | — | — | — |

---

## 7. Expected Output — What Codex Will Deliver

### File: `research_notes/dyno_reference_provenance_codex_fix.md`
**Length:** 30–50K fresh tokens (10–15K output)

**Sections:**
1. **The R1M Spread Mystery** — Is 12% inter-lab spread normal for Dynojet?
2. **The CBR1000RR-R SP "DIN" Paradox** — Chart says DIN, article says "as printed"
3. **The CBR250RR SP QS Average** — Ad-hoc average of two runs
4. **The Torque Unit Confusion** — Engine-equivalent vs wheel torque
5. **The 14,200 rpm "Tail" Anomaly** — Normal falloff or digitization noise?
6. **Final Verdict** — **GOOD ENOUGH** with proof or **NOT GOOD ENOUGH** with nuance

**Reasoning Style:**
- **3-layer thinking** — *Chart read? Article-quoted? Repo-estimated?*
- **Cross-referencing** — Metadata, file content, JSON structure all together
- **Tool orchestration** — 5–7 calls to extract text from Bennetts/BikeSocial pages

**Target Outcome:** A **nuanced verdict** that settles the 12% spread question once and for all.

---

## 8. Quick-Start — How to Run It

1. **Open** `research_notes/dyno_reference_provenance.md`
2. **Feed** it to Codex with **xhigh reasoning** (`reasoning_effort: xhigh`)
3. **Watch** as it **threads the needle** between chart, article, and repo metadata
4. **Extract** the final verdict file

**Target Output:** A 30–50K-token briefing that settles the dyno curve mysteries.

---

## 9. Bibliography (Cross-Reference)

| Source | Type | Access | Use For |
|--------|------|--------|---------|
| **Bennetts BikeSocial** | Article | `bennetts.co.uk` | CBR1000RR-R SP, 199.76 hp |
| **Motorcycle.com** | Article | `motorcycle.com` | YZF-R1M, 178.2 hp |
| **Cycle World** | Article | `cycleworld.com` | 167.4 hp, printed |
| **SuperFlow Chart** | Image | Pandulaju page | CBR250RR, 35 hp |
| **Yamaha Factory Spec** | Brochure | Yamaha website | 173 hp baseline |

---

## 10. Maintenance

- **Update this file** when Codex settles the **R1M spread** verdict
- **Mark status** ✅/🟡/❌ in Section 1–10 tables
- **Add new gaps** to ranked list (Section 11)
- **Cross-reference** competitor releases (amt911 moves fast — check monthly)
- **Archive** superseded data in `calibration/backups/`

---

**Generated by:** Codex (xhigh reasoning)  
**Date:** 2026-11-14  
**Version:** 1.0