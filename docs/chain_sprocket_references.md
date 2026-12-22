# Chain, sprocket and belt references

Checked 2026-12-22. No ISO 606 text and no OEM manual could be opened, so every figure here is secondary.

## Chain sizes (mm)

| Size | Pitch | Roller dia | Inner width | Pin dia | Plate height | Plate thickness |
|---|---|---|---|---|---|---|
| 428 | 12.70 | 8.51 | 7.75 | 4.45 | 11.8 | 1.6 |
| 520 | 15.875 | 10.16 | 6.35 | 5.08 | 15.0 | 2.0 |
| 525 | 15.875 | 10.16 | 7.95 | 5.08 | 15.0 | 2.0 |
| 530 | 15.875 | 10.16 | 9.53 | 5.08 | 15.0 | 2.0 |

- [Go-kart USA chain size chart](https://gokartsusa.biz/pages/chain-size-chart), [Gearing Commander](https://gearingcommander.com/gc_techinf.htm), [JT chain spec sheet 2025](https://www.jtsprockets.com/fileadmin/files/JT%20Drive%20Chain%20Spec%20Sheet%202025.pdf), [US Tsubaki table](https://catalog.ustsubaki.com/view/303480282/112/) (08B, 428 equivalent).
- Sprocket pitch radius P / 2 sin(180/N) and tip diameter P (0.6 + cot(180/N)) are the usual roller-chain formulas; the standard text was not read.

## Per-preset gearing

| Preset | Size | Teeth | Links | Source and confidence |
|---|---|---|---|---|
| YZF-R6 | 525 | 16/45 | 114 | [JT catalogue](https://www.jtsprockets.com/catalogue/model/s3332), opened |
| YZF-R1M | 525 | 16/41 | 114 | [JT R1 2015-2021](https://www.jtsprockets.com/catalogue/model/s3487), opened; R1M not listed separately |
| MT-07 | 525 | 16/43 | 108 | [JT 2024 MT-07](https://www.jtsprockets.com/catalogue/model/s3369/), opened |
| ZX-25R, SE | 520 | 14/48 | 114 | Search summaries only; 114 carried over from the ZX-4RR |
| CBR250RR, 2020, SP QS | 520 | 14/41 | unchanged (102) | Indonesian seller listings; link count conflicts (112/118/120). 2022 facelift is reported as 14/42 |
| CBR150R, K45R | 428 | 15/45 | 120 | [Satu Piston](https://www.satupiston.com/2022/06/ukuran-gear-standar-cbr150r-facelift.html) search summary for teeth; links conflict (120/132), 120 keeps a plausible swingarm |
| Ninja 150RR | 520 | 14/39 | unchanged (102) | [Motor Nation](https://www.motornation.id/bongkar-tuntas-ukuran-gear-belakang-ninja-rr-original-menguak-rahasia-performa-legendaris-dari-pabrikan/) search summary; it says 428, Otomotifnet says 520 |
| CBR1000RR-R SP | 525 | 16/40 | 118 | JT search summary, page not opened |
| Ninja H2R | 525 | 18/42 | 116 | Kawasaki part listings and kits, pages not opened |
| Panigale V4 | 525 | 16/41 | unchanged (102) | Aftermarket and spec-site listings (search summaries). Final drive changed 2.206 to 2.563 on 2026-12-22; listed link counts conflict (110/114) |
| Sportster 883 | unchanged (chain) | estimated | unchanged | [Harley 2017 Iron 883 sheet](https://my2017.h-dmediakit.com/assets/documents/my17-bikes/specs/Iron-883.pdf) (search summary): 29/68 belt, 137T, 14 mm pitch. Final drive changed 2.6 to 2.345 (68/29) on 2026-12-22. Switching the model to belt makes the pulley cut into the crankcase cover, so it still draws a chain |

Tooth counts are used only when within 3% of the preset's `final_drive`; otherwise the model estimates them.

## Gaps

- Not sourced, gearing left estimated: CBR250RR MC14, RD350, Ninja 300 (listings say 14/42, preset ratio is 2.8), V3R 900, custom preset.
- TRX520 is a shaft-drive ATV; the model still draws a chain.
- Plate waist shape, pin length, sprocket tooth width and flank profile, lightening holes and carrier are not dimensioned by any source.
- Belt pulleys are plain discs with no teeth.
