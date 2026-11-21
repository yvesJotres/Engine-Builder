# 13. Sources

[Index](README.md) · Physics reference

## Primary sources
- Heywood, J. B., *Internal Combustion Engine Fundamentals*, McGraw-Hill. Chapters on valve flow, heat transfer, friction, combustion.
- Woschni, G. (1967). SAE 670931. https://doi.org/10.4271/670931
- Patton, K., Nitschke, R., Heywood, J. (1989). SAE 890836. https://doi.org/10.4271/890836
- Chen, S. K., Flynn, P. F. (1965). SAE 650733, "Development of a Single Cylinder Compression Ignition Research Engine" (International Harvester). The SAE record page was opened: abstract is about engine design; no friction equation appears on the page. The friction correlation is attributed to this paper by secondary sources; full text not reached. https://saemobilus.sae.org/papers/development-a-single-cylinder-compression-ignition-research-engine-650733
- Annand, W. J. D. (1963). Heat transfer in the cylinders of reciprocating internal combustion engines. (Cited; not reached.)
- Metghalchi, M., Keck, J. C. (1982). Burning velocities of mixtures of air with methanol, isooctane, and indolene at high pressure and temperature. Combustion and Flame 48, 191. Hosted at https://james-keck-memorial-collection.unibs.it/JCKeck-papers/MetghalchiKeck-CombustionFlame-48-191-1982.pdf (full text read; see section 7.3).
- Wiebe, I. I. (1970). Burn function. (Cited; not reached.)
- SAE J1349, correction factor standard (formula quoted by secondary sites only; SAE document not reached).
- DIN 70020, correction factor standard (formula not found in sources reached).
- Taylor, C. F., *The Internal Combustion Engine in Theory and Practice*, MIT Press. (Cited; not reached.)
- Pulkrabek, W. W., *Engineering Fundamentals of the Internal Combustion Engine*. (Textbook; not reached.)

## Secondary (checks only)
- SAE 820154, poppet valve static and dynamic flow coefficients. https://saemobilus.sae.org/papers/air-flow-poppet-inlet-valves-analysis-static-dynamic-flow-coefficients-820154
- SAE 962527, discharge coefficients and engine simulation accuracy. https://saemobilus.sae.org/content/962527
- SAE 2009-01-1984, Pipitone friction model. https://saemobilus.sae.org/content/2009-01-1984/
- SAE 2014 heat-transfer comparison. https://saemobilus.sae.org/papers/heat-transfer-evaluation-internal-combustion-engine-operating-wet-ethanol-fuel-part-b-2014-36-0357
- SAE 2020-01-0802, local heat flux and SI/HCCI heat transfer. https://saemobilus.sae.org/content/2020-01-0802
- Colorado State heat-transfer notes. https://www.engr.colostate.edu/~allan/heat_trans/page7a/page7a.html
- Purdue ICEC paper, heat transfer and Reynolds analogy. https://docs.lib.purdue.edu/cgi/viewcontent.cgi?article=1657&context=icec
- MIT 2.61 lecture notes, SI engine combustion. https://web.mit.edu/2.61/www/Lecture%20notes/Lec.%2009%20SI%20engine%20combustion%20I.pdf
- Burn-duration correlation study, SI engines. https://www.sciencedirect.com/science/article/abs/pii/S019689040300253X
- Thesis on volumetric efficiency modelling of four-stroke engines. https://mountainscholar.org/bitstreams/0d6c0993-76a7-4452-955d-772d600fc1df/download
- Simplified FMEP for fuel-consumption simulation. https://link.springer.com/article/10.1007/s42452-021-04892-y
- Taylor inlet Mach index, forum discussion. https://forums.autosport.com/topic/105336-intake-valve-sizing-formula-clash/
- Heywood flame-development values, GitHub discussion. https://github.com/pangtuwi/ESA.NET/pull/237
- ATG engine-sim source, fuel and combustion code (laminar flame correlation, turbulence and flame-speed model). Local copy at `D:\Projects\ATG Source\engine-sim\src\fuel.cpp` and `src\combustion_chamber.cpp`.

---

## Added in the fact-check pass (secondary unless noted)
- SAE 852090, The Optimum Combustion Phasing Angle, a convenient engine tuning criterion (CA50 about 7–8° ATDC). https://saemobilus.sae.org/content/852090
- SAE 2012-01-0902, CA50 near 8° ATDC for optimum efficiency. https://saemobilus.sae.org/content/2012-01-0902
- SAE 890759, MBT control using the crank angle of maximum pressure (12–14° ATDC at MBT). https://saemobilus.sae.org/content/890759
- Energy Reports (2021), rolling resistance of five motorcycle tyres under ISO 18164 (8.9 to 13.7 N/kN). https://doaj.org/article/1b10d8e62ed148258b4f1a3aa2948c83
- Engineering ToolBox, air composition and molar mass. https://engineeringtoolbox.com/air-composition-d_212.html
- IEA AMF, gasoline fuel properties (LHV 43 MJ/kg; density 720–775 kg/m³). https://iea-amf.org/content/fuel_information/diesel_gasoline/fuel_properties
- NPTEL, properties of liquid fuels (gasoline LHV 43.5 MJ/kg; heat of vaporisation 380 kJ/kg). https://archive.nptel.ac.in/content/storage2/courses/101104014/lecture3/3_4.htm
- Sandia ECN, fuel properties table (iso-octane density 690.3 kg/m³; enthalpy of vaporisation 308.4 kJ/kg). https://ecn.sandia.gov/?p=57
- Metghalchi and Keck (1982), full text read; PDF hosted by the James Keck memorial collection (power-law form, exponents and isooctane parameters). https://james-keck-memorial-collection.unibs.it/JCKeck-papers/MetghalchiKeck-CombustionFlame-48-191-1982.pdf
- Colorado State, engine heat transfer correlations (Annand form and coefficient range 0.35–0.8). https://www.engr.colostate.edu/~allan/heat_trans/page7aa/page7aa.html
- OpenModelica documentation, Annand (1963) citation, Proc. IMechE 177(36). https://build.openmodelica.org/Documentation/ThermoCycle.Components.Units.ExpansionAndCompressionMachines.Reciprocating.HeatTransfer.Annand1963.html
- x-engineer.org, rod ratio conventions and small-engine range 3–4. https://x-engineer.org/?p=2358
- Engine heat-transfer lecture notes (order of hottest components; 1–3 MW/m² peak heat flux). Found through search; university notes, not read in full.
- Engineering ToolBox, minor or dynamic loss coefficients for pipe components (Δp = ξ ρ v² / 2; read 2026-11-15, used in section 6.6). https://www.engineeringtoolbox.com/minor-loss-coefficients-pipes-d_626.html
- ATG engine-sim source, signed compressible flow between two gas systems (`GasSystem::flowRate`). Local copy at `docs/cbr250rr_references/local/atg_source/gas_system.cpp` (used in section 6.6).


## Read in full text (second and third passes)
- Qasemian, A. and Rezaei, M. (2020). Improving combustion chamber heat transfer correlation of an HCCI engine in order to achieve a more accurate thermodynamic model. IOP Conf. Ser.: Mater. Sci. Eng. 671, 012019 (open access). Local copy: `docs/papers/Qasemian_2020_IOP_Conf._Ser.__Mater._Sci._Eng._671_012019.pdf`. Read in full. Gives the Woschni equations, the per-phase C1 and C2 values, and the original constant table; the paper is about HCCI and modifies the constants.
- Metghalchi, M. and Keck, J. C. (1982). Burning velocities of mixtures of air with methanol, isooctane, and indolene at high pressure and temperature. Combustion and Flame 48, 191–210. Full text read: https://james-keck-memorial-collection.unibs.it/JCKeck-papers/MetghalchiKeck-CombustionFlame-48-191-1982.pdf
- Tadros, A. et al. (2025). Engine optimization model for accurate prediction of friction model in marine dual-fuel engine. Algorithms 18(7), 415 (open access). Read for its Chen–Flynn "standard" set (Table 4). https://www.mdpi.com/1999-4893/18/7/415
- Open-source engine-simulation issue #26 (Woschni heat-transfer implementation; no cited source). https://github.com/thegoodcorg/Engine-Simulation/issues/26

## Cited by Qasemian and Rezaei (2020), not read
- Chang, J., Guralp, O., Filipi, Z., Assanis, D. (2004). New heat transfer correlation for an HCCI engine derived from measurements of instantaneous surface heat flux. SAE 2004-01-2996. (Chang's HCCI Woschni variant.)
- Annand, W. J. D. and Ma, T. H. (1970–71). Instantaneous heat transfer rates to the cylinder head surface of a small compression-ignition engine. Proc. IMechE 185, 976–987.
- Hohenberg, G. F. (1979). Advanced approaches for heat transfer calculations. SAE 790825.
- Hensel, S., Sarikoc, F. et al. (2009). A new model to describe the heat transfer in HCCI gasoline engines. SAE Int. J. Engines 2, 33–47.
- Soyhan, H. S., Yasar, H. et al. (2008/2010). Evaluation of heat transfer correlations for HCCI engine modelling.
- Neshat, E. et al. (2015). Multi-zone HCCI model with a new convective heat-transfer relation.
- Fathi, M. et al. (2017). Single-zone and multi-zone modelling of DI-HCCI engines.

## Local copies in `docs/papers/` (read in full where stated)
- Heywood, J. B., *Internal Combustion Engine Fundamentals* (McGraw-Hill, 1988). Local copy `docs/papers/DE0047750EE23D1A6E5E3C1257832006912D0.pdf` is only the front matter and contents (9 pages). Useful for the chapter page map (chapter 9 p. 402; chapter 12 p. 668; chapter 13 p. 715+). The chapter text is not in the copy.
- Reitz, R. D. (2018). Internal combustion engines I: fundamentals and performance metrics. Princeton-Combustion Institute Summer School, Hour 3 (UW-Madison). Local copy `docs/papers/reitz_princeton-day1-hour3-2018.pdf`. Read in full. Gives the Chen–Flynn friction form and values (C = 0.25 bar, PF = 0.005, MPSF = 0.1, MPSSF = 0; units not stated), the Wiebe and Woschni model list, and cites Woschni (SAE 670931) and Chen–Flynn (SAE 650733).
- MIT OpenCourseWare, 2.61 Internal Combustion Engines (Spring 2017), reading list: https://ocw.mit.edu/courses/2-61-internal-combustion-engines-spring-2017/pages/readings/. All lecture readings are chapters of Heywood. Lecture 18 is heat transfer (Chapter 12); Lecture 19 is friction (Chapter 13); Lecture 9 is SI combustion (Chapter 9.1–9.5).
- MIT OpenCourseWare, corrections to Heywood (dated 10/29/01), read in full: https://ocw.mit.edu/courses/2-61-internal-combustion-engines-spring-2017/b787d2863a9a55bce2df6c4c8c8d5b16_corrections.pdf. Relevant items: isooctane enthalpies (p. 77), Fig. 12-5 conductivity scale (p. 679), Eq. 9.27 sign (p. 388).
- MIT OpenCourseWare annotated bibliography (not opened): https://ocw.mit.edu/courses/2-61-internal-combustion-engines-spring-2017/resources/ice_bibliography/

## Added in the valvetrain geometry pass (t_45c3de4e, accessed 2026-11-20)
Used in `research_notes/valvetrain_geometry_brief.md` (finger / bucket / desmo archetypes). OEM = manufacturer publication; teardown = reputable measured teardown.
- Honda News (US), 2021 CBR1000RR-R Features and Benefits (OEM; finger-follower actuation, DLC lobes, −75% valvetrain inertia, 14,500 rpm). https://hondanews.com/en-US/powersports/releases/release-47ef5ef525f391ae783334075a03517c-2021-honda-cbr1000rr-r-features-and-benefits
- Honda Canada, 2020 CBR1000RR-R Fireblade SP press release (OEM; IN 32.5 mm / EX 28.5 mm valves, IN valve angle 11°→9°, CR 13.0). https://hondanews.ca/en-CA/releases/release-b6701d6c6a3ec3934c67bf479d61e09a21b3cd41-2020-honda-cbr1000rr-r-fireblade-sp
- Honda Japan Factbook, CBR1000RR-R Press Information 2020.03 (OEM PDF; 9° IN valve angle diagram, semi-cam gear train, JDM specs). https://www.honda.co.jp/factbook/motor/CBR1000RR-R/202003/202003_CBR1000RR-R.pdf
- Honda Japan Factbook, CBR250RR Press Information 2017.04 (OEM PDF; MC51 IN 24.5 mm / EX 21.0 mm valves, CR 11.5, double-pivot cam-chain tensioner). https://www.honda.co.jp/factbook/motor/CBR250RR/201704/201704_CBR250RR.pdf
- Honda JDM parts catalogue 11MKRL01, CBR1000RR-R 2020 (OEM; dual IN/EX valve springs, rocker arms A/B, rocker shafts R/L/center, KT7 shim family). https://2rom-prd-data.hondamotopub.com/pc/HMJ/CBR1000RR-R%20FIREBLADE%2CFIREBLADE%20SP/2020/11MKRL01_motopub.pdf
- Boon Siew Honda, CBR250RR parts catalogue 2020, 13K64L01 (OEM English; LIFTER,VALVE ×8, SHIM,TAPPET ×8, single SPRING,VALVE ×8, COTTER ×16). https://boonsiewhonda.com.my/wp-content/uploads/2023/08/CBR250RR-Parts-Catalogue-2020.pdf
- Honda JDM parts catalogue 11K64H03, CBR250RR MC51 2017 (OEM Japanese; same E-3 valvetrain set + cam chain data 34T/17T/114L). https://2rom-prd-data.hondamotopub.com/pc/HMJ/CBR250RR/2017/11K64H03_motopub.pdf
- HRC, 2024 CBR1000RR-R SB kit set-up manual & parts list 00X30-NLT-G310 (official HRC; valve timing IN 18°BTDC–48°ABDC / EX 48°BBDC–9°ATDC, tappet clearance 0.16/0.30 mm, 1.16/1.30 mm check lift). https://2rom-prd-data.hondamotopub.com/al/HRC/CBR1000RR-R/2024/8/00X30_NLT_G310_2024_CBR1000RR-R_SB_KIT.pdf
- Honda Web Owner's Manual, CBR250RR 2023 (8BK-MC51) specifications (OEM; 62.0 × 41.3 mm, CR 12.5). https://webom.hondamotopub.com/webom/HMJ/K64231/html/JSC002001.html
- Wahana Honda (Indonesia), CBR250RR owner's manual (OEM dealer host; valve clearance listed as maintenance item without value). https://www.wahanahonda.com/assets/upload/buku_manual/honda-cbr250rr.pdf
- Helm Incorporated, Honda Genuine Service Manual 61MKR01 for 2021–2023 CBR1000RR-R (purchase page; the paid source for RR-R stem/guide/spring dimensions). https://www.helminc.com/helm/product2.asp?class_2=AHC&Sku=61MKR01&itemtype=N
- Ducati, Desmosedici Stradale official microsite, Wayback capture 2020-02-05 (OEM, archived; 34/27.5 mm valves, desmo rationale; live URL desmosedicistradale.ducati.com no longer resolves). https://web.archive.org/web/20200205155459/http://desmosedicistradale.ducati.com/en_us/
- MOTORRAD International, "Ducati Desmosedici Stradale revealed" (full reprint of Ducati's official 2017 press release; 90° V4 at 42°, 70° pins, 14:1, 24,000 km Desmo Service). https://www.motorcycle-magazine.com/ducati-desmosedici-stradale-revealed
- Cycle World, "Desmo or Not: Ducati's V-4 Panigale and Granturismo" (teardown, Bruno dePrato; V4 included angle 25.5° = 12° IN + 13.5° EX, lifts 0.488/0.425 in, timing IN 18/57.5 EX 60/27, hairpin closing-fork springs, finger opener + fork closer, 3 cam bearings, crankpin 34 mm / mains 37.5 mm). https://www.cycleworld.com/story/motorcycle-news/ducati-v-4-panigale-and-granturismo-engines-explained/
- Cycle World, "2021 CBR1000RR-R Is Honda's Response To The Ducati V4 R" (Kevin Cameron; five plain cam bearings per shaft, followers pivot on two rocker-arm shafts). https://www.cycleworld.com/2021-cbr1000rr-r-is-hondas-response-to-ducati-v4-r/
- Cycle World, "About Those Finger Followers On Sportbike Engines" (Kevin Cameron; finger-follower design definition). https://www.cycleworld.com/about-those-finger-followers-on-sportbike-engines/
- Cycle World Jan 2018, "Best of Bologna" (Kevin Cameron; V4 counter-figure of 26° overlap, springless desmo, 15,000-mile clearance interval). https://magazine.cycleworld.com/article/2018/1/2/best-of-bologna
- Dirt Bike Magazine, "Desmo 4 Dummies" (interview with Ducati Technical Director Off-Road Davide Perni; two cam profiles + opening/closing rockers per valve, 16,500 rpm V4 limiter). https://dirtbikemagazine.com/desmo-4-dummies-all-about-ducatis-desmodromic-valve-system/
- TRAP (do not use for MC51): "Honda CBR250RR Service Manual EN" PDF is the 1990s MC22 CBR250FOUR/CBR250R(R) inline-four manual. https://static1.squarespace.com/static/6231946072f2dc69c743070b/t/632e3cdadd383d3cb75123ea/1663974660496/Honda-CBR250RR-Service-Manual-EN.pdf
- Scanned, OCR follow-up candidate: HRC CBR250RR (K64) 2021 race setup manual (no text layer). http://www.battle.co.jp/partslist/honda/cbr250rr/21k64hrc.pdf

## Added in the V4 desmo / RR-R finger-arm follow-up pass (t_2745327e, accessed 2026-11-21)
Used in `research_notes/v4_desmo_rrr_geometry_note.md` (desmo opener/closer geometry + RR-R lever-arm ESTIMATE confirmation). Journalism = reputable technical editor; OEM = manufacturer publication; patent = primary filing.
- Cycle World, "Valve Control 101 - Part 2 of 3: Desmodromics" (Kevin Cameron, 2013-12-26; modern desmo geometry: opening cam lobe "almost directly above the valve stem" via pivoted finger follower; half-moon closing lobe acts on L-shaped lever with pad end + forked end under a stem fitting; matched-pair cam accuracy; closer levers bending-loaded like springs). https://www.cycleworld.com/2013/12/26/valve-control-101-desmodromics-part-2-of-3-by-kevin-cameron/
- Cycle World May 2014, "Why Desmo?" (Kevin Cameron; opening finger follower + complementary closing lobe on the same camshaft driving L-shaped lever with clevis end under a collar fixed to the valve stem). https://magazine.cycleworld.com/article/2014/5/1/why-desmo
- Cycle World, "Kevin Cameron Examines Ducati's Prototype Desmo450 MX" (current-generation desmo: lobe 1 opens via finger follower, lobe 2 closes via L-lever; helper springs on closing rocker for start/idle; 4-valve "identical in theory"; Desmo450 head expected to mimic the Panigale's; valve drive a small fraction of race-engine friction). https://www.cycleworld.com/bikes/kevin-cameron-examines-ducati-desmo450-mx-motocross/
- Cycle World Aug 2007, "Tales of the Testastretta" (Kevin Cameron; Ducati desmo valvetrain dynamics research: rotary encoders on cams + laser displacement gauges on valves; opening levers lightened 50% / L-shaped closers 20% via FEA; larger hollow camshafts; plain bearings replace ball bearings). https://magazine.cycleworld.com/article/2007/8/1/tales-of-the-testastretta
- US4754728A, "Four-valve cylinder head of desmodromic operation" (patent, Ducati Motor Holding / Ducati Meccanica; Bordi & Mengoli; filed 1987; pair of rockers per valve on separate support pins, parallel camshafts, opening rocker slidable along pin against spring; closing rockers loaded by axial + torsion spring held on the cam). https://patents.google.com/patent/US4754728A/en
- US4784094A, "Cylinder head with desmodromic valve operation" (patent, Ducati; Bordi & Mengoli; filed 1987; lash via "calibrated registers" on the valve stem; opening rocker with two degrees of freedom on its pin for register access). https://patents.google.com/patent/US4784094A/en
- Honda Global, "CBR1000RR-R FIREBLADE Engineers Talk" (OEM interview series; finger rocker followers DLC-coated; reciprocating-system basic dimensions carried over from RC213V; near-identical to RC213V-S with spring valves). https://global.honda/en/tech/CBR1000RR-R_FIREBLADE/
- Ducati official, "Desmosedici Stradale" engine page (OEM; Panigale V4 R camshafts have "a different profile that delays the exhaust valve opening"; camshaft lightening). https://www.ducati.com/us/en/company/product-innovation/engines/desmosedici-stradale
- Ducati, Panigale V4 R MY2019 brochure (OEM PDF; dedicated desmo cam profiles "offer greater valve lift (the intake valves in titanium)"; limiter 16,000 rpm, 16,500 in sixth gear). https://assets.ctfassets.net/x7j9qwvpvr5s/78niuHcRyAx4HTPXT5zi9K/1af1772ea08dc2f9f723a9ec43631a43/Panigale_V4R_MY2019_ENG.pdf
- Ducati, Panigale V4 MY21 brochure (OEM PDF; Euro 5 retains same max power/torque; valve clearance check 24,000 km). https://assets.ctfassets.net/x7j9qwvpvr5s/3dttWusRKXI8VEuLlXcZ9I/0a28fca0e859c95569a04fad99f778b2/Brochure_MY21_Panigale_V4_ENG.pdf
- Negative results logged this pass (do not re-search blindly): HRC SB Kit manual 00X30-NLT-G310 fully text-extracted — no rocker/finger dimensions, no lobe lift (timing/clearance/check-lift only); no Ducati desmo-head patent published post-2015 (Google Patents assignee search; US20020166525A1 is Folino, GB2593935A is Pattakos — neither Ducati); FIM publishes only the homologated-model list, not per-model spec forms; no aftermarket cam card exposing SC82 lobe-vs-valve lift; Honda factbook PDF text layer garbled (CID fonts, visual only). V4 desmo numeric rocker geometry and RR-R finger lever arms are therefore confirmed unobtainable free — paid routes only (Ducati workshop manual dealer portal; Helm 61MKR01).

## Added in the SC82 factory-figures pass (t_67dce8e5, accessed 2026-11-21)
Used in `research_notes/fireblade_sc82_factory_figures_brief.md` (2020 cam card / exhaust torque-valve schedule / header geometry / intake runner length — sourced figures + named gaps G1–G4). OEM = Honda/HRC factory publication.
- HRC, 2020 CBR1000RR-R ST Racing Kit Set-up Manual & Parts List 00X30-NLT-000 (OEM, Japanese, 50 pp; NO valve timing — full text extracted; defers all maintenance data to Honda service manual 60MKR00, named verbatim in the customer notice). https://2rom-prd-data.hondamotopub.com/al/HRC/CBR1000RR-R/2020/1/20_00X30_NLT_000_Set-up_Manual_Parts%20_List.pdf
- HRC, 2022 CBR1000RR-R ST Racing Kit Set-up Manual & Parts List 00X30-NLT-J00 (OEM, 51 pp; NO valve timing — full text extracted). https://2rom-prd-data.hondamotopub.com/al/HRC/CBR1000RR-R/2022/1/22_00X30_NLT_J00_Set-up_Manual%26Parts%20List%20ST_240709.pdf
- HRC, 2024 CBR1000RR-R ST Kit manual 00X30-NLT-G210 (OEM; no timing — timing only in the SB manual below). https://2rom-prd-data.hondamotopub.com/al/HRC/CBR1000RR-R/2024/5/00X30_NLT_G210_2024_CBR1000RR-R%20ST_KIT.pdf
- HRC, 2024 CBR1000RR-R SB Kit manual 00X30-NLT-G310, re-extracted this pass (OEM; valve timing IN open 18°BTDC / close 48°ABDC at 1.16 mm check lift, tappet clearance 0.16 mm; EX open 48°BBDC / close 9°ATDC at 1.30 mm, clearance 0.30 mm — the card-body figure "1.44/1.00 mm" does NOT appear in the document; no max valve lift given). Same URL as the t_45c3de4e entry above.
- HRC, Data Setting Tool MANUAL CBR1000RR-R 2020 (OEM, 95 pp; race-ECU maps = power/TC/EB/QS/throttle-butterfly only; NO exhaust-valve parameters). https://2rom-prd-data.hondamotopub.com/al/HRC/CBR1000RR-R/2020/5/Data%20Setting%20Tool%20MANUAL_CBR1000RR_R%202020.pdf
- HRC, 2022 CBR1000RR-R STD Data Setting Tool Manual supplement (OEM, 24 pp; throttle butterfly only). https://2rom-prd-data.hondamotopub.com/al/HRC/CBR1000RR-R/2022/5/ (2022 CBR1000RR-R_STD用 データセッティングツールマニュアル(追補版).pdf)
- Honda Motor Europe, 20YM CBR1000RR-R Fireblade press release, 2019-11-04 (OEM; spec table 13.0:1 / 81×48.5 / 999.9 cm³; throttle 48→52 mm; port volume butterfly→valve-seat −13 % vs SC77; eccentric bell-mouth funnel; 4-2-1 ovalized downpipes; catalyser +10 mm; Akrapovič titanium end-can, exhaust valve w/ valve stopper patent-pending, muffler volume −38 %). https://hondanews.eu/eu/en/motorcycles/media/pressreleases/196422/2020-honda-cbr1000rr-r-fireblade
- Honda Motor Europe, 22YM CBR1000RR-R Fireblade press release, 2021-11-23 (OEM; slash-cut funnels #2/#3 −15 mm; 4-2-1 "2" mid-section + catalyser redesigned; compression "from 13.2:1 to 13.4:1" — conflicts with the 20YM EU table's 13.0). https://hondanews.eu/eu/en/motorcycles/media/pressreleases/351770/22ym-honda-cbr1000rr-r-fireblade
- Honda Motor Europe, 24YM CBR1000RR-R Fireblade SP press release, 2023-11-07 (OEM; "valve timing – duration and lift – have been revised for 24YM", compression 13.4→13.6 — factory proof 2024 cam ≠ 2020/2022 cam; exhaust valve switching noise reduced). https://hondanews.eu/eu/en/motorcycles/media/pressreleases/456839/24ym-honda-cbr1000rr-r-fireblade-sp
- Honda Japan, CBR1000RR-R features page (OEM; φ52 mm throttle body; 2024 cam timing+lift changed; valve-stopper exhaust valve patent now granted 特許取得済). https://www.honda.co.jp/CBR1000RRR/features01.html
- Commission Implementing Regulation (EU) No 901/2014, Annex I (regulation; type-approval information folder items 3.2.1.7.2 "Valve timing or equivalent data", 3.2.1.7.3 "Maximum lift of valves, angles of opening and closing…", 3.2.1.7.1 port minimum cross-sectional areas, 3.2.1.7.4 reference/setting ranges — the SC82 cam card exists in the EU approval folder, held by the authority, not published). https://eur-lex.europa.eu/eli/reg_impl/2014/901/2016-10-16
- Helm Inc., 2021 CBR1000RR-R service manual 61MKR00 and 2021–2023 CBR1000RR-R service manual 61MKR01 (purchase pages; 61MKR01 = 606 pp with General Information specifications — the paid home of the G1 cam card). https://www.helminc.com/helm/product2.asp?class_2=AHC&Sku=61MKR00&itemtype=N ; https://www.helminc.com/helm/product2.asp?class_2=AHC&Sku=61MKR01&itemtype=N ; reseller PDF $34.95: https://servicemanualwarehouse.com/honda-2023-cbr1000rr-r-fireblade-service-manual/
- eManualOnline, SC57 CBR1000RR service-manual preview (format precedent only — shows the Honda spec-table row style "Intake opens: at 1 mm lift …°BTDC"; the figures in the preview are the 2004-2008 bike's, NOT SC82). https://www.emanualonline.com/motorbikes/honda/cbr-series/cbr1000rr-fireblade/honda-cbr1000rr-service-repair-manual-emo-224051
- EXCLUDED (non-factory, logged as observational only, never cite for numbers): yamamotosinya livedoor blog 2021-05-12 — owner observation that the SC82 exhaust valve switches ≈7,000+ rpm in town and opens ≈88 km/h in 4th–6th gear (rpm+load dependent; speculates 7,250 rpm stationary-noise test point). https://yamamotosinya.livedoor.blog/archives/52562919.html
- Negative results logged this pass (do not re-search blindly): no free/leaked copy of 60MKR00/61MKR00/61MKR01 anywhere (ManualsLib, Scribd, idoc.pub, vdocuments, eManualOnline, reseller previews all checked); JDM webom service-data page for RR-R is owner-level only (tyres/plugs/oil — no valve timing); no SC82-specific Honda patent found exposing the exhaust-valve schedule or intake-runner/header dimensions (EN+JP queries); honda.co.jp factbook hotlink 403s to bare fetchers (browser opens; text extractable via pymupdf despite earlier "garbled" note — CID issue was pdftotext-specific). hondamotopub document URLs are enumerable via the public ajax API (`/ajax/get_data_model_code/HRC/all/CBR1000RR-R/<year>/` → model codes MKR20J/MKR22J/NLT24J; S3 bucket listing itself denied).

