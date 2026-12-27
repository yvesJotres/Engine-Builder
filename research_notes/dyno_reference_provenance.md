# Dyno Reference Provenance Inventory

**Purpose**: Assess whether the five measured curves in `assets/dyno/*.json` are trustworthy enough to validate a simulation at ±5 % mean error.  
**Rule**: A source is GOOD ENOUGH only if it states dyno type, correction standard (SAE J1349, DIN 70020, ECE, or uncorrected), and ambient conditions (or explicitly says uncorrected). Magazine charts accepted only with all three. Factory/homologation documents accepted if they cite the standard.  
**Verdict key**: GOOD ENOUGH = meets rule; UNVERIFIED = no defensible source found; NOT GOOD ENOUGH = source exists but misses rule criteria.

---

## 1. Honda CBR1000RR-R SP (2020/2021)

| Field | Value |
|-------|-------|
| **Source URL** | https://www.bennetts.co.uk/bikesocial/reviews/bikes/honda/honda-cbr1000rr-r-fireblade-sp-2020-review-price-spec |
| **Publisher** | Bennetts BikeSocial (UK) — test conducted at BSD Performance Engineering, Eye, UK |
| **Measurement point** | Rear wheel (4th gear, 1600 miles, stock) |
| **Correction standard stated** | DIN — **only** “as printed on chart” per repo metadata; article text does not state it. Ambient conditions **not published**. |
| **RPM range covered** | ~4,000–13,900 rpm (per digitised curve in repo) |
| **Peak figures (rear wheel)** | 199.76 hp @ 13,900 rpm (printed); 78.96 lb-ft @ 12,500 rpm (printed) |
| **Verdict** | **NOT GOOD ENOUGH** — correction standard only claimed via chart watermark, no ambient data, dyno model not named in article. Fails the three-part rule. |

---

## 2. Honda CBR250RR (2020)

Update 2026-12-23: the power samples had followed the torque line below 11,393 rpm; swapped back (power = torque x rpm within 3.4%).

| Field | Value |
|-------|-------|
| **Source URL** | https://pandulaju.com.my/perbandingan-data-dyno-kawasaki-ninja-zx-25r-vs-honda-cbr250rr/ (Indonesian blog) — original test by Akrapovic on SuperFlow WinDyn V, also reproduced at https://tmcblog.com/2020/06/15/kawasaki-ninja-zx-25r-vs-honda-cbr250rr-komparasi-data-power-on-wheel/ |
| **Publisher** | Pandulaju / TMCBlog (secondary); primary operator Akrapovic (exhaust manufacturer) |
| **Measurement point** | Rear wheel (SuperFlow WinDyn V) |
| **Correction standard stated** | **Not stated** in either article. Ambient conditions **not published**. |
| **RPM range covered** | ~4,000–13,400 rpm (per digitised curve in repo) |
| **Peak figures (rear wheel)** | 35.1 hp @ 12,850 rpm (printed); 21.7 N·m @ 10,300 rpm (printed) |
| **Verdict** | **NOT GOOD ENOUGH** — no correction standard, no ambient data, source is a blog repost of a manufacturer test without methodology disclosure. Fails the three-part rule. |

---

## 3. Honda CBR250RR SP (quickshifter version)

| Field | Value |
|-------|-------|
| **Source URL** | *(none — repo field `source_url` is empty)* |
| **Publisher** | *(none — repo describes “average of SuperFlow stock and Dynojet Sport+ wheel curves (points read by eye)” from “images supplied by the user”)* |
| **Measurement point** | Rear wheel (two different dynos, averaged) |
| **Correction standard stated** | **Not stated on either chart** (per repo metadata) |
| **RPM range covered** | 7,000–13,000 rpm (1000 rpm steps, per repo) |
| **Peak figures (rear wheel)** | 33.1 hp @ 13,250 rpm (repo); 21.5 N·m @ 10,000 rpm (repo) |
| **Verdict** | **UNVERIFIED** — no citable source, no dyno identification, no correction standard, no ambient data, curve is an intentional average of two unidentified runs digitised by eye. Cannot be defended at all. |

---

## 4. Kawasaki Ninja 300 (2013)

Update 2026-12-23: the estimated curve was replaced by one traced from Cycle World's Dynojet chart (https://www.cycleworld.com/2012/10/05/2013-kawasaki-ninja-300-dyno-test/): 34.95 hp @ 10,860 rpm, 18.00 lb-ft @ 8,370 rpm, rear wheel. Correction standard still not stated. The table below describes the old source.

| Field | Value |
|-------|-------|
| **Source URL** | https://www.motorcyclistonline.com/2013-kawasaki-ninja-300-small-bikes-rule/ |
| **Publisher** | Motorcyclist magazine (US) |
| **Measurement point** | Rear wheel (SuperFlow dyno) |
| **Correction standard stated** | **Not stated** in article. Ambient conditions **not published**. |
| **RPM range covered** | Article quotes only peak figures: 33 hp @ 11,000 rpm; 16.9 lb-ft @ 9,800 rpm. Repo curve is “estimated from typical Ninja 300 dyno curve shape” (±1 hp), not digitised from the Motorcyclist chart. |
| **Peak figures (rear wheel)** | 33 hp @ 11,000 rpm (printed); 22.9 N·m @ 9,800 rpm (printed) |
| **Verdict** | **NOT GOOD ENOUGH** — correction standard and ambient conditions not stated; repo curve is a synthetic estimate, not a digitised trace. Fails the three-part rule. |

---

## 5. Yamaha YZF-R1M (2015–2019)

| Field | Value |
|-------|-------|
| **Source URL (repo primary)** | https://www.motorcycle.com/manufacturer/yamaha/yamaha-r1/2015-yamaha-yzf-r1-tested-dyno.html (Motorcycle.com / Attack Performance) |
| **Source URL (independent cross-check)** | https://www.cycleworld.com/2015/05/01/2015-yamaha-yzf-r1-sportbike-motorcycle-dyno-run-video-and-performance-chart/ (Cycle World, Dynojet) |
| **Publisher** | Motorcycle.com (Attack Performance shop) / Cycle World (in-house) |
| **Measurement point** | Rear wheel (Dynojet 250i at Attack Performance; Cycle World also Dynojet) |
| **Correction standard stated** | Chart does not print a correction factor; the article states the test used a Dynojet 250i and discusses SAE versus STD correction, with no ambient conditions published. |
| **RPM range covered** | ~4,200–14,200 rpm (Attack Performance digitised trace in repo) |
| **Peak figures (rear wheel)** | Attack Performance: 178.2 hp @ 12,700 rpm (chart); 80.4 lb-ft @ 8,800 rpm (chart). Cycle World: 167.4 hp @ 12,270 rpm (printed); 77 lb-ft @ 8,810 rpm (printed). Third test (Moto Shop “Heartbreaker”): 158.2 hp (printed). **Spread ≈ 20 hp (12 %)**. |
| **Verdict** | **NOT GOOD ENOUGH** — correction factor not published on the primary chart; three independent Dynojet tests of the same model year disagree by ~12 %; ambient conditions not published. Fails the three-part rule and shows poor inter-lab repeatability. |

---

## Summary Table

| Machine | Source domain | Correction standard stated? | Verdict |
|---------|---------------|----------------------------|---------|
| Honda CBR1000RR-R SP | bennetts.co.uk | **No** (only “DIN as printed on chart”, no ambient) | NOT GOOD ENOUGH |
| Honda CBR250RR (2020) | pandulaju.com.my / tmcblog.com | **No** | NOT GOOD ENOUGH |
| Honda CBR250RR SP QS | *(none)* | **No** | **UNVERIFIED** |
| Kawasaki Ninja 300 | motorcyclistonline.com | **No** | NOT GOOD ENOUGH |
| Yamaha YZF-R1M | motorcycle.com / cycleworld.com | **No** | NOT GOOD ENOUGH |

---

## Machines where the repo curve cannot be defended at all

**Honda CBR250RR SP (quickshifter version)** — no source URL, no identifiable dyno, no correction standard, curve is an ad-hoc average of two unidentified charts digitised by eye. Labelled **UNVERIFIED** in the inventory above.