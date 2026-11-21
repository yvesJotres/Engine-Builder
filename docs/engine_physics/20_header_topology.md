# 20 — Header topology: what "stock" resolves to, and the V4 bank pairing

Owner: physics. Code: `scripts/exhaust/exhaust_layout.gd` (`resolve_header`, `build`).
Gate: `tests/unit/exhaust/header_topology_test.gd`. Card: t_6a7eb181.

## The rule

`ExhaustLayout.resolve_header(spec)` maps the preset's `header` tag to a topology:

| spec.header | cylinders | resolves to | topology |
|---|---|---|---|
| `stock` | 1 | `stock` | 1-1: primary straight into the cat/mid line |
| `stock` | 2 | `stock` | 2-1: both primaries into one collector |
| `stock` | 3 | `stock` | direct merge (no sourced stock topology; unchanged behaviour) |
| `stock` | >= 4 | `4-2-1` | paired primaries -> two secondaries -> one collector |
| `4-1`, `4-2-1`, `turbo`, `twin_turbo`, `expansion` | any | pass-through | explicit tags are never rewritten |

Before this rule, `stock` meant "no secondaries" for every engine, so every stock
four-cylinder silently built a flat 4-1 (four primaries into one collector). The gate
in `header_topology_test.gd` section 6 fails any shipped stock >=4-cyl four-stroke
that builds a single-collector merge, so the fallback cannot return unnoticed.

## Why stock fours are 4-2-1

A paired-primary header uses the pressure pulse of one cylinder to help scavenge its
partner during valve overlap: the negative pressure wave behind the partner's blowdown
pulse arrives at the merging cylinder's exhaust valve while it is still open. Pairing
cylinders whose exhaust strokes are adjacent in the firing order (the standard
inline-four 1-3-4-2 pairs 1&4 / 2&3 at the crank, adjacent indices in this code's
port order) keeps the pulses from fighting in a common collector. This is the usual
reason OEM sport bikes ship 4-2-1 headers while race systems may run 4-1 (peak-power
tuning at the cost of mid-range) — the layout is a tuning choice, not a cosmetic one.
The 1D solver (`exhaust_gas.gd` / native exhaust) reads the junction structure from
`to_native_dict()`, so the pairing changes the simulated wave dynamics and the audio
(the pipe you see is the pipe you hear), not just the drawing.

## The V4 pairs WITHIN banks, not adjacent indices

The Desmosedici Stradale's cylinder indices interleave the banks: odd cylinders (1, 3)
are the rear bank, even (2, 4) the front bank (`scripts/model/engine/engine_model.gd`
cylinder layout; `scripts/engine/firing_orders.gd` V4 table). Measured on the real
model ports (probe `tools/diagnostics/header_topology_probe.gd`, mode=topology):
cyl 1/3 at z = crank.z − 1.290 (rear), cyl 2/4 at z = crank.z + 2.003 (front).

Adjacent pairing ([1,2] / [3,4]) would merge each crankpin pair — one cylinder per
bank — so the two primaries of every secondary cross the V valley. That crossing was
the rendering defect Yves reported. The stock V4 instead pairs [1,3] and [2,4]:
two bank-local secondaries feeding one collector. `build()` applies this override
when `layout == "V" and cylinders == 4` and the resolved header is `4-2-1`.

### Sources (verified 2026-11-22)

Ducati MY21 Panigale V4 brochure (official, January 2021):
https://assets.ctfassets.net/x7j9qwvpvr5s/3dttWusRKXI8VEuLlXcZ9I/0a28fca0e859c95569a04fad99f778b2/Brochure_MY21_Panigale_V4_ENG.pdf

- Technical data table, V4 / V4 S / V4 SP: **"Exhaust: 4-2-1-2 system, with 2
  catalytic converters and 4 lambda probes."** The OEM designation itself states
  4 primaries -> 2 secondaries -> 1 collector; the trailing "-2" is the downstream
  dual-catalyst stage.
- Euro 5 engine section: **"the lengths and dimensions of the exhaust primaries of
  the rear bank have been optimised ... the rear bank manifolds have been shortened
  by 100 mm and reduced in diameter, going from 42 mm to 38 mm."** Per-bank manifolds
  with per-bank primary sizing, i.e. the banks do not share primaries.
- Twin Pulse section: ignition at **0°, 90°, 290°, 380°**, "the rapid firing of the
  two cylinders on the left side and then on the right side" — bank-paired firing.

Inline-four stock 4-2-1 headers (CBR250RR MC14, ZX-25R, YZF-R1M): OEM fitment,
cross-checked against the presets' own documented exhaust references in
`assets/engines/*.json` and `docs/vehicle_wheel_sources.md` (@researcher). No
per-bank subtlety: an inline-four has one bank, adjacent pairing applies.

## Modelling gaps (declared, not fudged)

1. The OEM V4 system is **4-2-1-2** (two catalysts). The current layout builds one
   catalyst canister for every bike. The header topology (4-2-1) is now correct; the
   downstream split is a separate geometry task, not silently approximated away.
2. Sourced rear-bank primary diameter: Ø42 mm (Euro 4) / Ø38 mm (Euro 5); front bank
   not stated in the brochure. The preset carries `header_primary_mm = 40` — an
   ESTIMATE between the two sourced rear-bank figures, applied to all four primaries.
   Refining it needs a front-bank source; flagged, not guessed.
3. Triples (`stock`, 3 cyl) keep the direct merge: no sourced stock topology in the
   current preset set (honda_v3r900). The rule deliberately does not invent one.

## Consequences for the gates

- The native exhaust and the IR cache key on the layout (`engine_sim.gd
  set_audio_layout` rebuilds the native solver immediately; `engine_sound.gd` /
  `exhaust_ir.gd` include the layout key), so a topology change propagates to torque
  curve and sound with no stale cache.
- Stock fours affected by the rule change: ducati_panigale_v4 (preset now explicitly
  `4-2-1`), honda_cbr250rr_mc14, kawasaki_zx25r, kawasaki_zx25r_se, yamaha_yzf_r1m
  (remain `stock`, resolved). Their dyno/golden-trace deltas are measured and reported
  on the card, not absorbed into fixtures without explanation.
