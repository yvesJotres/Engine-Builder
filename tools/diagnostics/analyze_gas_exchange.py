#!/usr/bin/env python3
"""t_64c477db — parse the gas-exchange diagnostic battery into the ranked-cause
evidence table. Reads every *.log in reports/fireblade_calibration/diag/, writes
analysis.json + prints the summary used by FINDINGS.md. No model code touched.

Usage: python tools/diagnostics/analyze_gas_exchange.py
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
D = os.path.join(ROOT, "reports", "fireblade_calibration", "diag")
TAU = 6.283185307179586
HP_PER_KW = 1.0 / 0.7457
DRIVE = 0.93  # preset drivetrain efficiency, same as the probe


def parse(path):
    txt = open(path, encoding="utf-8").read()
    curve, ledger = {}, {}
    section = None
    hdr_c = hdr_l = None
    for line in txt.splitlines():
        if line.startswith("# curve"):
            section = "c"
            continue
        if line.startswith("# ledger"):
            section = "l"
            continue
        if line.startswith("rpm ref_hp"):
            hdr_c = line.split()
            continue
        if line.startswith("rpm tq ve"):
            hdr_l = line.split()
            continue
        if line.startswith(("preset=", "n=", "Godot")) or not line.strip():
            continue
        p = line.split()
        if section == "c" and hdr_c and len(p) == len(hdr_c):
            try:
                curve[float(p[0])] = dict(zip(hdr_c, map(float, p)))
            except ValueError:
                pass
        elif section == "l" and hdr_l and len(p) == len(hdr_l):
            try:
                ledger[float(p[0])] = dict(zip(hdr_l, map(float, p)))
            except ValueError:
                pass
    m = re.search(r"mean_abs_pct=([\d.]+) worst_pct=([+\-\d.]+) at (\d+)", txt)
    stats = ({"mean_abs": float(m.group(1)), "worst": float(m.group(2)),
              "worst_rpm": int(m.group(3))} if m else {})
    return curve, ledger, stats


def main():
    runs = {}
    for f in sorted(os.listdir(D)):
        if f.endswith(".log") and f != "overlap_idle_sweep.log":
            runs[f[:-4]] = parse(os.path.join(D, f))
    ship_c, ship_l, ship_s = runs["ship_diag"]

    out = {"runs": {}}
    print("=== CURVE SUMMARY ===")
    print(f"{'run':26s} {'mean%':>7s} {'4000hp':>8s} {'d4000%':>8s} {'13900hp':>8s} {'d13900%':>8s}")
    for name, (c, l, s) in runs.items():
        if not s:
            continue
        a, b = c.get(4000.0, {}), c.get(13900.0, {})
        print(f"{name:26s} {s['mean_abs']:7.2f} {a.get('sim_wheel_hp', 0):8.2f} "
              f"{a.get('delta_pct', 0):+8.2f} {b.get('sim_wheel_hp', 0):8.2f} {b.get('delta_pct', 0):+8.2f}")
        out["runs"][name] = {"stats": s, "curve": c, "ledger": l}

    print("\n=== ABLATION DELTAS vs SHIP ===")
    out["deltas"] = {}
    for name in ["ship_wave", "ship_exhaust", "ship_wave_exhaust", "ship_bp0",
                 "hrc_diag", "hrc_wave_exhaust", "port_unrestricted"]:
        if name not in runs:
            continue
        c, l, s = runs[name]
        d4 = c[4000.0]["sim_wheel_hp"] - ship_c[4000.0]["sim_wheel_hp"]
        d13 = c[13900.0]["sim_wheel_hp"] - ship_c[13900.0]["sim_wheel_hp"]
        print(f"{name:26s} d4000={d4:+7.2f} hp  d13900={d13:+7.2f} hp  "
              f"mean {ship_s['mean_abs']:.2f}->{s['mean_abs']:.2f}")
        out["deltas"][name] = {"d4000_hp": d4, "d13900_hp": d13,
                               "mean_abs_from": ship_s["mean_abs"], "mean_abs_to": s["mean_abs"]}

    print("\n=== 3-POINT PORT SENSITIVITY (wheel hp = hp_crank x 0.93; refs only load in 'all' mode) ===")
    for name in ["port_k0_3pt", "port_throat2x_3pt"]:
        if name not in runs:
            continue
        c, l, s = runs[name]
        for rpm in sorted(l):
            got = l[rpm]["hp_crank"] * DRIVE
            d = got - ship_c[rpm]["sim_wheel_hp"]
            print(f"{name:22s} {rpm:6.0f}: {got:7.2f} hp ({d:+.2f} vs ship)  "
                  f"VE={l[rpm]['ve']:.3f} mach={l[rpm]['mach_throat']:.3f} fresh={l[rpm]['fresh_mg']:.1f} mg")

    # ---- FMEP-corrected required VE and the Q3 power bound, from the SHIP ledger ----
    print("\n=== REQUIRED VE (FMEP-corrected) + Q3 BOUND ===")
    vd = 999e-6  # m^3, preset displacement_cc
    bound = {}
    for rpm in (4000.0, 13900.0):
        L = ship_l[rpm]
        omega = rpm * TAU / 60.0
        ref_crank_kw = ship_c[rpm]["ref_hp"] * 0.7457 / DRIVE
        bmep_req = ref_crank_kw * 1000.0 / omega * (4.0 * 3.141592653589793) / vd / 1e5
        imep_req = bmep_req + L["fmep_bar"]           # hold model FMEP fixed
        ve_req = L["ve"] * imep_req / L["imep_bar"]
        fresh_req = L["fresh_mg"] * imep_req / L["imep_bar"]
        # VE=1.0 ceiling with the measured imep-per-mg and fmep of this rpm
        imep_per_mg = L["imep_bar"] / L["fresh_mg"]
        fresh_ve1 = L["fresh_mg"] / L["ve"]
        bmep_ve1 = fresh_ve1 * imep_per_mg - L["fmep_bar"]
        hp_ve1_crank = bmep_ve1 * 1e5 * vd / (4.0 * 3.141592653589793) * omega / 1000.0 * HP_PER_KW
        bound[rpm] = {"bmep_req_bar": bmep_req, "imep_req_bar": imep_req,
                      "ve_req": ve_req, "fresh_req_mg": fresh_req,
                      "imep_per_mg_bar": imep_per_mg, "hp_crank_at_ve1": hp_ve1_crank,
                      "hp_wheel_at_ve1": hp_ve1_crank * DRIVE}
        print(f"{rpm:6.0f}: bmep_req={bmep_req:6.2f} bar imep_req={imep_req:6.2f} bar "
              f"VE_req={ve_req:.3f} fresh_req={fresh_req:6.1f} mg | "
              f"VE=1.0 ceiling: {hp_ve1_crank:.1f} hp crank / {hp_ve1_crank*DRIVE:.1f} wheel "
              f"(ref {ship_c[rpm]['ref_hp']:.1f} wheel)")
    out["bound"] = bound

    # imep/mg flatness across the band (combustion per fresh charge)
    print("\n=== IMEP-per-fresh-mg (ship) ===")
    vals = [(r, ship_l[r]["imep_bar"] / ship_l[r]["fresh_mg"]) for r in sorted(ship_l)]
    for r, v in vals:
        print(f"{r:6.0f}: {v:.5f} bar/mg")
    lo, hi = min(v for _, v in vals), max(v for _, v in vals)
    print(f"spread {lo:.5f}..{hi:.5f} = {(hi/lo-1)*100:.1f}%")
    out["imep_per_mg_spread_pct"] = (hi / lo - 1) * 100

    # throat Mach at the REQUIRED top-end flow (is factory area geometrically enough?)
    L = ship_l[13900.0]
    fresh_req = bound[13900.0]["fresh_req_mg"]
    # scale the measured peak throat Mach by the flow ratio (same density/area):
    mach_req = L["mach_throat"] * fresh_req / L["fresh_mg"]
    print(f"\n13900 required-flow peak throat Mach ~ {mach_req:.3f} (measured {L['mach_throat']:.3f} at {L['fresh_mg']:.1f} mg)")
    out["mach_req_13900"] = mach_req

    with open(os.path.join(D, "analysis.json"), "w", encoding="utf-8") as fh:
        json.dump(out, fh, indent=1)
    print("\nwrote", os.path.join(D, "analysis.json"))

    # ---- counterfactual mean attribution (non-additive; measured curves only) ----
    print("\n=== COUNTERFACTUAL MEANS (21-pt mean_abs, measured curves) ===")
    def mean_abs(c, zero_below=None, base=None):
        vals = []
        for rpm, row in c.items():
            d = row["delta_pct"]
            if zero_below is not None and rpm <= zero_below:
                d = 0.0
            vals.append(abs(d))
        return sum(vals) / len(vals)
    cf = {
        "ship": mean_abs(ship_c),
        "ship_wave (intake waves on)": mean_abs(runs["ship_wave"][0]),
        "ship_exhaust (1D exhaust on)": mean_abs(runs["ship_exhaust"][0]),
        "ship_wave_exhaust": mean_abs(runs["ship_wave_exhaust"][0]),
        "ship + low-rpm reversion fixed (delta<=7500 zeroed)": mean_abs(ship_c, 7500.0),
        "ship_wave + low-rpm fixed (delta<=7500 zeroed)": mean_abs(runs["ship_wave"][0], 7500.0),
    }
    for k, v in cf.items():
        print(f"{k:58s} {v:6.2f}%")
    out["counterfactual_means"] = cf

    print("\n=== 13900 LEDGER: ship vs wave vs exhaust vs wave+exhaust ===")
    cols = ["ve", "fresh_mg", "resid_frac", "ovpush_mg", "exback_mg", "ivc_p_kpa",
            "ivc_t_c", "imep_bar", "fmep_bar", "bp_kpa", "portp_min_kpa", "mach_throat", "egt_c"]
    print(f"{'col':16s}" + "".join(f"{n:>18s}" for n in ["ship", "wave", "exhaust", "wave+exhaust"]))
    for col in cols:
        row = [ship_l[13900.0][col], runs["ship_wave"][1][13900.0][col],
               runs["ship_exhaust"][1][13900.0][col], runs["ship_wave_exhaust"][1][13900.0][col]]
        print(f"{col:16s}" + "".join(f"{v:18.3f}" for v in row))
    for n, l in [("ship", ship_l), ("wave", runs["ship_wave"][1]),
                 ("exhaust", runs["ship_exhaust"][1]), ("wave+exhaust", runs["ship_wave_exhaust"][1])]:
        L = l[13900.0]
        print(f"imep/mg {n:14s} {L['imep_bar']/L['fresh_mg']:.5f} bar/mg")

    print("\n=== SHIP 21-POINT DELTA TABLE ===")
    for rpm in sorted(ship_c):
        r = ship_c[rpm]
        print(f"{rpm:6.0f} ref={r['ref_hp']:7.2f} sim={r['sim_wheel_hp']:7.2f} delta={r['delta_pct']:+7.2f}%")


if __name__ == "__main__":
    sys.exit(main())
