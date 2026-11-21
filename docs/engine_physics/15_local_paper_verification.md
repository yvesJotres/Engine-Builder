# Local paper verification — 2026-11-15

This is a targeted comparison of the local PDFs, the indicated source files, and focused tests. Formula agreement does not establish measured engine accuracy. PDF page numbers below count from the first page of each file.

## Papers available

- Qasemian and Rezaei, *Improving combustion chamber heat transfer correlation of an HCCI engine* (2020), `docs/papers/Qasemian_2020_IOP_Conf._Ser.__Mater._Sci._Eng._671_012019.pdf`: 12 pages. Equations 12–15 and the coefficient discussion appear on PDF pages 6–7; Table 2 is on page 9. The paper fits its modified correlation to an HCCI engine and is a secondary account of Woschni, not the original SAE 670931 paper.
- Reitz, *Internal Combustion Engines I: Fundamentals and Performance Metrics* (2018), `docs/papers/reitz_princeton-day1-hour3-2018.pdf`: 30 slides. Slide 9 gives the Chen–Flynn form and listed coefficient values; it does not state the speed-factor units. [Princeton's copy](https://cefrc.princeton.edu/sites/g/files/toruqf1071/files/reitz_princeton-day1-hour3-2018.pdf).
- `docs/papers/DE0047750EE23D1A6E5E3C1257832006912D0.pdf`: nine pages of Heywood front matter and contents. It cannot verify the body chapters' equations.

## Checks

| Claim | Comparison and limit | Evidence |
| --- | --- | --- |
| Woschni heat-transfer form | Qasemian Eq. 14 has pressure and gas-speed exponents 0.8, bore -0.2 and temperature -0.55; Eq. 15 has the reference-state pressure-rise term. `Cylinder.woschni_h` uses that structure, with pressure converted from Pa to kPa. Its 1 m/s gas-speed floor and isentropic motored-pressure estimate are implementation choices, not established by these equations. | `scripts/engine/cylinder.gd`, `gdextension/src/cylinder_kernel.cpp`; `tests/unit/engine/woschni_validation_test.gd` passed motored, fired and gas-exchange hand calculations. |
| Woschni coefficients | The paper reports C1/C2 of 6.18/0 for gas exchange, 2.28/0 for compression, and 2.28/0.00324 for combustion/expansion. Its Table 2 lists 0.013 for the original prefactor but does not explicitly state the pressure unit beside the correlation. If the 0.013 prefactor uses Pa, conversion to kPa gives 0.013 × 1000^0.8 = 3.265, close to the implemented 3.26. | Same implementation and test. The pressure-unit assumption and applicability to a motorcycle SI engine remain unverified. |
| Chen–Flynn friction | Reitz slide 9 lists 0.25, 0.005, 0.1 and 0 for the constant, peak-pressure, speed and squared-speed factors. The four-stroke runtime uses those numerical values. The slide does not state the speed-factor units; the runtime's interpretation of 0.1 bar per m/s and transfer of this set to each engine remain unverified. Two-strokes use a different friction path. | `scripts/sim/engine_sim.gd`; `tests/unit/engine/friction_fmep_test.gd` passed the implemented interpretation, not an independent confirmation of the units. |
| Brake and indicated power | Work per cycle divided by displacement gives mean effective pressure; combining this definition with shaft power gives BMEP = torque × 4π / displacement for a four-stroke and × 2π / displacement for a two-stroke. The metrics use the respective cycle lengths. Reitz slide 9 distinguishes gross indicated work, pumping and friction; use net indicated work when comparing directly with brake work. | `scripts/sim/engine_metrics.gd`, `gdextension/src/engine_metrics.cpp`; `tests/unit/engine/engine_metrics_test.gd` passed the two cycle-frequency and power-reconstruction checks. |
| HCCI double-Wiebe | Qasemian Eq. 12 uses two weighted Wiebe terms and gives a slow fraction of 0.155 and duration ratio of 10 for its HCCI discussion. These are not verified SI parameters and are not a reason to change the existing SI burn model. | PDF page 6 and `07_combustion.md`. |

`tests/unit/engine/flame_speed_test.gd` and `research_conformance_test.gd` also passed. The former checks the separately sourced Metghalchi–Keck fit; that original paper is not one of the local PDFs above. None of these tests compares heat flux, friction, or whole-engine output against measured motorcycle data. `research_conformance_test.gd` reports that burn duration is still an empirical RPM formula and intake charge heating is not modeled.

## Follow-up: friction units and cycle-average reporting

[Dragos et al. (2023)](https://www.frontiersin.org/journals/mechanical-engineering/articles/10.3389/fmech.2023.1291108/full), section 3.1, explicitly use 0.1 bar per m/s as a mean-piston-speed factor in a modified Chen–Flynn model for a diesel engine. This independently supports that the unit interpretation is plausible; it does not establish Reitz's omitted unit or a measured motorcycle friction coefficient.

The metrics now distinguish an unavailable cycle average from a completed average of exactly zero by using `cycle_ready`. Before this correction, an exactly zero cycle-mean torque was replaced with the instantaneous torque, giving inconsistent brake power and BMEP. The four- and two-stroke metric tests cover both a completed zero-torque cycle and the fallback before the first cycle. This changes reported metrics, not the forces driving the engine.
