# Brief — Honda CBR1000RR-R (SC82, 2020) factory figures for dyno calibration

Task t_67dce8e5 (follow-up of t_4054abd5 run83 §4). Author: @researcher. Accessed: 2026-11-21.
Scope: Honda FACTORY figures only (service manual / press spec / HRC / OEM factbook / regulation).
No fitted values, no silent estimates (charter §5). Preset untouched; physics applies numbers.

---

## 1. Summary

- **Field 1 (2020/2022 cam card): NOT free-sourceable — named gap G1.** All free official documents
  were extracted in full this pass (HRC 2020/2022/2024-ST kit manuals, HRC 2024 SB kit manual,
  JDM factbook, JDM web owner's manual service data, 20YM/22YM/24YM EU + US press releases, JDM
  catalog). The only valve timing any free Honda document publishes is the **2024 SB kit** one, and
  Honda states in two independent factory documents that **timing AND lift were revised for 2024** —
  so it cannot be back-applied to 2020/2022. The 2020 figures live in the paid service manual
  (JDM 60MKR00 / US Helm 61MKR00–61MKR01, ~US$35–47) General Information specifications table,
  and in the EU type-approval information folder (Reg. 901/2014 Annex I items 3.2.1.7.2/.3), which
  is held by the approval authority and not published.
- **Field 2 (exhaust torque-valve schedule): named gap G2.** Factory documents confirm the valve's
  existence, location (Akrapovič titanium end-can), purpose (low-rpm torque + high-rpm power) and
  the valve-stopper sealing patent, but **no position-vs-rpm/load schedule is published anywhere**.
  It lives in the stock ECM calibration; even the free HRC Data Setting Tool manual (95 pp, 2020)
  exposes no exhaust-valve parameters.
- **Field 3 (header geometry): qualitative factory facts sourced; dimensions named gap G3.**
  Factory confirms **4-2-1 layout, ovalized downpipes, catalyser +10 mm vs SC77, titanium
  Akrapovič end-can, −38 % muffler volume**. No pipe length/ID/taper/collector dimension is
  published in any factory document.
- **Field 4 (intake runner length): qualitative/relative factory facts sourced; absolute length
  named gap G4.** Factory confirms **φ52 mm throttle bodies (from 48), port volume butterfly→valve
  seat −13 % vs SC77, eccentric bell-mouth funnels, oval internal cross-section; 22YM funnels
  slash-cut with #2/#3 shortened 15 mm**. No absolute runner or funnel length published.
- **Confirm-items: all three verified against factory documents — keep as-is.**
  Compression **13.0:1** (20YM EU spec table, matches preset region=Europe; JDM 2020 = 13.2 — see
  Counterevidence), bore×stroke **81.0×48.5 mm**, throttle bore **52 mm**.
- **QC flag for @physics:** the card body quotes the verified HRC-2024 check lift as "@1.44/1.00 mm".
  The actual HRC 2024 SB kit manual (re-extracted this pass) says **IN 1.16 mm / EX 1.30 mm** check
  lift (tappet clearance 0.16/0.30 mm). 1.44/1.00 appears nowhere in the document.

## 2. Evidence

All URLs opened 2026-11-21. "OEM" = Honda/HRC factory publication.

| # | Claim | Citation | Accessed |
|---|-------|----------|----------|
| E1 | HRC 2024 SB kit valve timing: IN open 18° BTDC / close 48° ABDC checked at 1.16 mm lift (tappet clearance 0.16 mm); EX open 48° BBDC / close 9° ATDC at 1.30 mm lift (clearance 0.30 mm). Derived: IN duration 246°, EX 237°, overlap 27°. Manual also states timing check lifts via dial gauge on camshaft; no max valve lift given. | OEM — HRC, 2024 CBR1000RR-R SB Kit Set-up Manual & Parts List 00X30-NLT-G310, pp. 2-10…2-13 ("バルブタイミング 吸気 開き 18°BTDC 閉じ 48°ABDC 排気 開き 48°BBDC 閉じ 9°ATDC"; "1.16 mm…0.16 mm"; "1.30 mm…0.30 mm"). https://2rom-prd-data.hondamotopub.com/al/HRC/CBR1000RR-R/2024/8/00X30_NLT_G310_2024_CBR1000RR-R_SB_KIT.pdf (local copy: evidence dir of this task) | 2026-11-21 |
| E2 | 24YM revision: "valve timing – duration and lift – have been revised for 24YM and compression ratio raised from 13.4:1 to 13.6:1". Therefore 2024 timing ≠ 2020/2022 timing (factory statement). | OEM — Honda Motor Europe, 24YM CBR1000RR-R Fireblade SP press release, 07 Nov 2023, §3.1 Engine. https://hondanews.eu/eu/en/motorcycles/media/pressreleases/456839/24ym-honda-cbr1000rr-r-fireblade-sp | 2026-11-21 |
| E3 | Same in Japanese: 「2024年モデルでは、吸気排気カムシャフトのタイミング・リフト量を変更している」 (2024: intake/exhaust camshaft timing and lift changed). | OEM — Honda Japan, CBR1000RR-R 主な特徴 (features), バルブ駆動システム section. https://www.honda.co.jp/CBR1000RRR/features01.html | 2026-11-21 |
| E4 | HRC 2020 Racing Kit Set-up Manual & Parts List (00X30-NLT-000, 50 pp, Japanese) contains **no valve timing / lift data**; it explicitly defers all maintenance outside the parts list to the Honda service manual: 「…本田技研工業（株）から発行されておりますCBR1000RR-R サービスマニュアル（**60MKR00**）を参照して下さい」. Full text extracted and keyword-searched (バルブタイミング/上死点/下死点/BTDC/BBDC = 0 hits). | OEM — HRC 2020 CBR1000RR-R ST Set-up Manual. https://2rom-prd-data.hondamotopub.com/al/HRC/CBR1000RR-R/2020/1/20_00X30_NLT_000_Set-up_Manual_Parts%20_List.pdf | 2026-11-21 |
| E5 | HRC 2022 ST Kit Set-up Manual & Parts List (00X30-NLT-J00, 51 pp): no valve timing (same extraction, 0 hits). | OEM — https://2rom-prd-data.hondamotopub.com/al/HRC/CBR1000RR-R/2022/1/22_00X30_NLT_J00_Set-up_Manual%26Parts%20List%20ST_240709.pdf | 2026-11-21 |
| E6 | HRC 2024 ST Kit manual (00X30-NLT-G210): no valve timing (timing only in the SB kit manual E1). | OEM — https://2rom-prd-data.hondamotopub.com/al/HRC/CBR1000RR-R/2024/5/00X30_NLT_G210_2024_CBR1000RR-R%20ST_KIT.pdf | 2026-11-21 |
| E7 | The paid service manual exists in two US editions: 61MKR00 (2021) and 61MKR01 (2021–2023, 606 pp, "General Information" chapter incl. specifications). | Helm Inc. product pages (OEM-authorized distributor): https://www.helminc.com/helm/product2.asp?class_2=AHC&Sku=61MKR00&itemtype=N ; https://www.helminc.com/helm/product2.asp?class_2=AHC&Sku=61MKR01&itemtype=N ; reseller listing w/ page count+TOC: https://servicemanualwarehouse.com/honda-2023-cbr1000rr-r-fireblade-service-manual/ ($34.95 PDF) | 2026-11-21 |
| E8 | Honda service-manual spec-table **format precedent** (proves the RR-R manual table exists in the same form): SC57 CBR1000RR manual specs publicly previewed as "Intake opens: at 1 mm (0.04 in) lift 18° BTDC; valve closes: at 1 mm lift 46° ABDC; Exhaust opens: at 1 mm lift 39° BBDC; valve closes: at 1 mm lift 11° ATDC". | eManualOnline product preview text (Honda service manual content, indexed openly): https://www.emanualonline.com/motorbikes/honda/cbr-series/cbr1000rr-fireblade/honda-cbr1000rr-service-repair-manual-emo-224051 — NOTE: figures shown are the OLD SC57 bike's, cited only as format evidence, not SC82 data | 2026-11-21 |
| E9 | EU type-approval information folder must contain the missing cam data: Annex I item 3.2.1.7.2 "Valve timing or equivalent data" and 3.2.1.7.3 "Maximum lift of valves, angles of opening and closing … in relation to dead centres"; also 3.2.1.7.1 "Number and minimum cross-sectional areas of inlet and exhaust ports"; 3.2.1.7.4 = "Reference and/or setting ranges". Held by the approval authority, not public. | Commission Implementing Regulation (EU) No 901/2014, Annex I (consolidated). https://eur-lex.europa.eu/eli/reg_impl/2014/901/2016-10-16 | 2026-11-21 |
| E10 | Exhaust valve (stock): butterfly valve in the Akrapovič titanium end-can, co-developed with Akrapovič "to deliver both low-rpm torque and high-rpm power"; valve stopper (patent-pending in 2020) seals at full-close and reduces noise; end-can internal volume −38 % vs previous design. **No actuation schedule given.** | OEM — Honda Motor Europe, 20YM CBR1000RR-R Fireblade press release, 04 Nov 2019, §3.1 Engine. https://hondanews.eu/eu/en/motorcycles/media/pressreleases/196422/2020-honda-cbr1000rr-r-fireblade ; same wording US: https://hondanews.com/en-US/powersports/releases/release-47ef5ef525f391ae783334075a03517c-2021-honda-cbr1000rr-r-features-and-benefits | 2026-11-21 |
| E11 | Exhaust valve detail (JDM): バタフライバルブ部にバルブストッパーを追加 (patent filed); 全閉時の排気リーク抑制; マフラー容量 −38 %. Muffler internal construction diagram published (no dimensions). | OEM — Honda Japan Factbook, CBR1000RR-R Press Information 2020.03, パワーユニット(8)/排気効率向上. https://www.honda.co.jp/factbook/motor/CBR1000RR-R/202003/202003_CBR1000RR-R.pdf (direct hotlink 403s; opens via browser) | 2026-11-21 |
| E12 | JDM official page confirms valve-stopper exhaust valve patent is now **granted** (特許取得済) and exhaust-valve co-development purpose. | OEM — https://www.honda.co.jp/CBR1000RRR/features01.html (マフラー section) | 2026-11-21 |
| E13 | HRC Data Setting Tool manual for the 2020 racing-kit ECU (95 pp, free): documents power/TC/engine-brake/quickshifter maps and throttle-butterfly control only — **no exhaust-valve parameter**, i.e. even the race ECU tool does not expose a torque-valve schedule. | OEM — https://2rom-prd-data.hondamotopub.com/al/HRC/CBR1000RR-R/2020/5/Data%20Setting%20Tool%20MANUAL_CBR1000RR_R%202020.pdf ; 2022 STD version (24 pp, throttle butterfly only): https://2rom-prd-data.hondamotopub.com/al/HRC/CBR1000RR-R/2022/5/ (2022%20CBR1000RR-R_STD用…追補版.pdf) | 2026-11-21 |
| E14 | Header layout/shape (stock 2020): "The **4-2-1 exhaust downpipes are ovalized** and the end-can has been developed in conjunction with Akrapovic"; "four exhaust downpipes have optimised diameters and an oval cross section… catalyser unit is 10mm larger in diameter… wall thickness [revised]". **No absolute dimensions.** | OEM — 20YM EU press release §2 + §3.1 (same URL as E10); US F&B "Exhaust" section (same URL as E10) | 2026-11-21 |
| E15 | Header detail (JDM): exhaust pipe mouth cross-section changed from circular to oval (matches the two-EX-valve port shape); pipe sizes at each section "reviewed"; catalyser +10 mm vs previous CBR1000RR. No absolute numbers. | OEM — Factbook 2020.03, 排気効率向上 (same URL as E11) | 2026-11-21 |
| E16 | 22YM exhaust change: "the 4-2-1 exhaust now features a redesigned '2' section, feeding the catalyser (and the catalyser itself)" — i.e. 20YM vs 22YM mid-pipe differ; calibration target is 2020 → use 20YM docs. | OEM — 22YM CBR1000RR-R Fireblade press release, 23 Nov 2021, §3.1. https://hondanews.eu/eu/en/motorcycles/media/pressreleases/351770/22ym-honda-cbr1000rr-r-fireblade | 2026-11-21 |
| E17 | Intake (stock 2020): "throttle body diameters have been enlarged from 48 to **52mm**. An oval internal cross section…"; "**port volume** (the capacity between throttle butterfly valves and intake valve seat) has been **reduced 13%**" vs previous CBR1000RR; air fed via ram-air duct straight through headstock; air filter +25 % area; "eccentric bell-mouth funnel". **No absolute runner/funnel length.** | OEM — 20YM EU press release §3.1 (same URL as E10); identical figures in Factbook 2020.03 パワーユニット(7)(8) (E11) and JDM features page (E3 URL: φ52 throttle body) | 2026-11-21 |
| E18 | 22YM funnel change: "filtered air now feeds **slash-cut intake funnels, with #2 and #3 shortened by 15mm**"; intake-port ID partially narrowed. Relative factory dimension only; 20YM absolute lengths still unpublished. | OEM — 22YM press release §3.1 (same URL as E16) | 2026-11-21 |
| E19 | Confirm — compression: 20YM EU technical specification table: "Compression Ratio **13.0 x 1**"; bore×stroke "**81mm x 48.5mm**"; displacement 999.9 cm³; 160 kW @14,500; 113 Nm @12,500. | OEM — 20YM EU press release §4 Technical Specification (same URL as E10) | 2026-11-21 |
| E20 | Confirm — JDM 2020: 内径×行程 81.0×48.5 mm; 圧縮比 **13.2**; スロットルボア径 φ48→φ52 mm (text); 160 kW(218PS)/14,500, 113 N·m/12,500; 車両重量 201 kg. | OEM — Factbook 2020.03 主要諸元 + パワーユニット(8) (same URL as E11) | 2026-11-21 |
| E21 | Confirm — throttle 52 mm (third factory source): 「スロットルボディーをφ52mmとすることで…」. | OEM — Honda Japan features page (same URL as E3) | 2026-11-21 |

## 3. Uncertainty

- **Which paid manual actually covers the 2020 (20YM EU) cam:** US sales started as MY2021
  (61MKR00 = "2021"; 61MKR01 = "2021–2023"). EU/JDM 2020 bikes are the same first-generation SC82
  engine; the JDM manual is 60MKR00 (named in E4). Honda did not announce any 2020→2021 cam change
  (22YM changes were ports/funnels/exhaust-mid/sprocket per E16/E18, not cams), so 61MKR01's table
  should equal the 20YM cam — but this is an inference, flagged as such; the number itself must be
  read from the purchased manual, page-cited, before entering the preset.
- **Factbook hotlinking:** honda.co.jp factbook PDF returns 403 to bare fetchers (browser OK).
  Citation URL is live but retrieval may need a browser/referer.
- **Compression:** three factory documents give three numbers across markets/years (13.0 EU-20YM,
  13.2 JDM-2020, "from 13.2" per 22YM EU release). Preset region=Europe → 13.0 stands (E19), but
  Honda's own documents are internally inconsistent (see Counterevidence).

## 4. Counterevidence

- 22YM EU press release (E16 URL) says compression "has increased **from 13.2:1** to 13.4:1" —
  implying the 20/21YM figure was 13.2, contradicting the 20YM EU spec table's 13.0 (E19) and
  matching the JDM factbook's 13.2 (E20). Unresolved within Honda's own publications; kept 13.0
  for region=Europe per the 20YM EU spec table, per preset note "do not mix that market".
- Card body's HRC-2024 check lifts "1.44/1.00 mm" are contradicted by the document itself
  (1.16 IN / 1.30 EX, E1). Likely transcription error in run83 lineage — physics to re-verify.
- Non-factory observational lead (EXCLUDED from citations per standard, logged for awareness):
  Japanese owner-blog (yamamotosinya, livedoor, 2021-05-12, own-vehicle observation) reports the
  SC82 exhaust valve switching at ≈7,000+ rpm in town (1st gear) and opening at ≈88 km/h in
  4th–6th gear under light load — i.e. rpm **and** load dependent; author speculates the 7,250 rpm
  JDM stationary-noise test point as trigger. https://yamamotosinya.livedoor.blog/archives/52562919.html
- Kevin Cameron (Cycle World, 2021, already in 13_sources.md) confirms port-volume −13 % and
  "ports have become shorter" qualitatively — no numbers beyond the press release.

## 5. Gaps (named, with where the data lives)

- **G1 — 2020/2022 SC82 cam card (IN/EX open-close @ 1 mm check lift + max valve lift).**
  Not in any free Honda/HRC document (verified by full-text extraction: E4, E5, E6, E11, E13;
  plus JDM webom service-data page — owner-level only: https://webom.hondamotopub.com/webom/HMJ/MKR240/html/JSC002001.html).
  Lives in: (a) Honda service manual **60MKR00** (JDM) / **61MKR00** (US 2021, Helm, $46.95,
  backorder) / **61MKR01** (US 2021–2023, 606 pp; Helm or servicemanualwarehouse $34.95 PDF),
  General Information chapter specifications table — format per E8 ("Intake opens: at 1 mm lift
  X° BTDC …"); (b) EU type-approval information folder items 3.2.1.7.2/3.2.1.7.3 (E9) — held by
  the approval authority, not published, FOI-only realistic route. **Recommended action: purchase
  61MKR01 PDF (~$35), read the spec table, cite manual+page.** No free/leaked copy found
  (ManualsLib, Scribd, idoc.pub, vdocuments, eManualOnline, manual resellers all checked).
- **G2 — Stock exhaust torque-valve position vs rpm/load schedule.** Unpublished in every Honda
  document (press, factbook, owner's/service manual family, HRC kit + Data Setting Tool manuals
  E10–E13). Lives in: stock ECM calibration data — obtainable only by bench-reading a stock SC82
  ECU map (tuning-tool route), or Honda internal calibration. Service manual likely covers only
  actuator check/DTC procedure, not the map. Physics modelling choice (e.g. assume closed below /
  open above an rpm) would be a fitted value → charter §5 forbids without a citation.
- **G3 — Exhaust primary (header) geometry: primary lengths, IDs, taper, collector design.**
  Factory qualitative facts sourced (E14, E15, E16: 4-2-1, ovalized downpipes, oval pipe mouth,
  catalyser +10 mm vs SC77, wall-thickness revisions). Absolute dimensions in no public document,
  including the service manual (parts diagrams carry no dimensions) and type-approval annex
  (requires port areas, not pipe lengths — E9). Lives in: physical measurement of a stock 2020
  header, or Honda/Akrapovič internal CAD.
- **G4 — Intake runner length (throttle-body→head) and funnel/bellmouth dimensions.** Factory
  relative facts sourced (E17, E18: port volume −13 % vs SC77; 22YM #2/#3 funnels −15 mm).
  Absolute lengths in no public document. Lives in: physical measurement / CAD. If physics wants a
  disclosed derivation (NOT a factory figure): SC77 runner/port data from the freely readable 2016
  CBR1000RR shop manual (ManualsLib, 546 pp: https://www.manualslib.com/manual/3574401/Honda-Cbr1000rr-2016.html)
  scaled by the −13 % port-volume statement would be an estimate-of-record and must be labelled as
  such in the preset metadata.

## 6. Verified negative results (do not re-search blindly)

1. HRC 2020 ST kit manual 00X30-NLT-000 (50 pp) — full text extracted; 0 timing hits; defers to 60MKR00.
2. HRC 2022 ST kit manual 00X30-NLT-J00 (51 pp) — full text extracted; 0 timing hits.
3. HRC 2024 ST kit manual 00X30-NLT-G210 — full text extracted; timing only in SB manual.
4. HRC Data Setting Tool manuals 2020 (95 pp) / 2022 STD (24 pp) — throttle-only; no exhaust valve.
5. JDM factbook 202003 (single PDF, full text via pymupdf) — no timing, no pipe/runner dimensions.
6. JDM webom MKR240 service-data page — owner-level maintenance data only.
7. 20YM / 22YM / 24YM EU press releases + US 2021/2022 F&B + global EICMA release + JDM 2024
   catalog (12 pp, extracted) — no cam numbers, no absolute intake/exhaust dimensions.
8. Cycle World Kevin Cameron 2021 RR-R analysis — no timing/lift figures.
9. Google Patents (EN+JP queries): no SC82-specific exhaust-valve-control or intake-runner patent
   found exposing a schedule or dimensions (only pre-2015 generic EXUP-type patents).
10. No free hosted copy of 60MKR00/61MKR00/61MKR01 (reseller pages carry no spec-table previews).
11. hondamotopub 2ROM S3 bucket listing denied; document URLs enumerated via the /HRC ajax API
    (`/ajax/get_data_model_code/HRC/...`) — model codes MKR20J (2020), MKR22J (2022), NLT24J (2024).

## 7. Deliverable status

- This brief + `docs/engine_physics/13_sources.md` new section = the sourced-figures note.
- Preset NOT edited (per card). Recommended next actions for @steve:
  1. Authorize ~$35 purchase of 61MKR01 PDF (or 60MKR00 JDM) → G1 closes on arrival (cite page).
  2. Decide whether G2 (ECU bench read) is in scope for physics; otherwise record torque valve as
     permanently unmodelled and bound its effect in the validation write-up.
  3. G3/G4: schedule physical measurement session (stock header + intake), or accept as modelled
     estimates with explicit ESTIMATE labels per charter §5.
