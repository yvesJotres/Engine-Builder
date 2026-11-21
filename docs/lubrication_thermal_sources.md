# Lubrication and thermal model evidence

## CBR250RR

Honda's [2020 Indonesian parts catalogue](https://2rom-prd-data.hondamotopub.com/pc/AHJ/CBR250RR/2020/PC%20CBR250RR_%282020%29.pdf), E-14, lists an oil pump, oil pan, filter and 43-tooth driven gear. It does not state the pump displacement, relief pressure, gallery dimensions or bearing clearances. Gear tooth count alone does not determine pump speed without establishing its complete drive path.

Honda's [Japanese 8BK-MC51 owner's specifications](https://webom.hondamotopub.com/webom/HMJ/K64231/html/JSC002001.html) specify 1.9 L at oil change, 2.1 L with filter change, 2.4 L total, 10W-30 oil and 0.80 L total coolant. These are service quantities for that variant; they are not necessarily the instantaneous sump volume, oil density, heat capacity, viscosity curve, radiator capacity or block thermal mass. Applicability to other MC51 model years needs confirmation.

## Model design constraints

[SAE 981404](https://saemobilus.sae.org/papers/connecting-rod-bearing-operation-aerated-lube-oil-981404) describes oil supply to rod bearings through main bearings and rotating crankshaft passages, with a gallery-pressure requirement affected by crankshaft rotation. Its abstract does not provide MC51 coefficients. [SAE 2011-01-0402](https://saemobilus.sae.org/articles/development-analytical-model-design-gerotor-oil-pump-experimental-validation-2011-01-0402) describes an experimentally validated gerotor-pump analysis, but its abstract does not establish this engine's pump geometry or delivery.

[Corti et al. (2018)](https://cris.unibo.it/bitstream/11585/656627/1/1-s2.0-S1876610218304284-main.pdf) calibrate a motorcycle V4 thermal model against idle and high-speed measurements and evaluate it against additional data. Its engine-specific capacities and conductances cannot be transferred to the CBR250RR from coolant volume alone.

No stock lubrication pressure or thermal coefficients are justified by these sources. A future model needs pump speed and displacement, leakage/relief characteristics, oil temperature-dependent viscosity, gallery and bearing flow data, and measured pressure and temperature across warm-up and speed/load points. Oil heat balance additionally needs oil mass and heat capacity and measured heat exchange with engine, coolant and ambient. Supply pressure alone does not establish bearing oil-film thickness or friction.

## Optional steady calculation

`scripts/sim/oil_pressure.gd` provides a parameterized steady calculation. The runtime can opt in through the `oil_pressure_*` and associated `oil_*` spec fields; no stock preset enables it. `EngineSim.oil_pressure_result` is a dictionary of gauge pressure and pump, gallery and relief flows in SI units, or empty when disabled, invalid, or outside the supplied oil-temperature interval. The pump ratio converts engine rpm to pump rpm. Runtime uses a **constant supplied viscosity and conductance** within that interval; it does not interpolate a viscosity curve. Oil temperature remains the existing approximate warm-up model. A narrow temperature interval justified by measurements is needed; an empty result means unavailable, not zero pressure.

Supply is displacement × revolutions per second × efficiency. Gallery flow is linear with pressure and inversely proportional to viscosity; relief flow is linear in pressure above cracking. Their sum equals pump delivery. This is a deliberately simplified network, not a verified description of MC51 hardware: real pump leakage depends on pressure and temperature, bearing clearances and supply vary, and relief dynamics, aeration, pickup starvation and viscosity-dependent relief behavior are omitted. The solver does not calculate oil temperature, film thickness or friction, and its result does not feed back into engine behavior. Synthetic tests exercise the balance and valve transition, not real-engine accuracy.
