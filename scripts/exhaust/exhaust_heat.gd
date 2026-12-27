class_name ExhaustHeat
extends RefCounted

# First-order wall model. Thermal response and effective visible emissivity
# are estimates for exhaust finishes, not measured properties of each preset.
const AMBIENT_C := 20.0
const VISIBLE_ONSET_C := 550.0
const MATERIALS := {
	"steel": {"emissivity": 0.65, "lag_s": 12.0, "ratio": 0.84},
	"stainless": {"emissivity": 0.32, "lag_s": 14.0, "ratio": 0.84},
	"titanium": {"emissivity": 0.28, "lag_s": 10.0, "ratio": 0.85},
	"shielded": {"emissivity": 0.0, "lag_s": 28.0, "ratio": 0.35},
}

var wall_c := AMBIENT_C
var emissivity: float
var _lag_s: float
var _ratio: float


func _init(material_name := "steel") -> void:
	var profile: Dictionary = MATERIALS.get(material_name, MATERIALS["shielded"])
	emissivity = profile.emissivity
	_lag_s = profile.lag_s
	_ratio = profile.ratio


func step(gas_c: float, delta: float, coupling := 1.0, ambient_c := AMBIENT_C, exchange_scale := 1.0) -> void:
	var target := ambient_c + maxf(gas_c - ambient_c, 0.0) * _ratio * coupling
	wall_c = lerpf(wall_c, target, 1.0 - exp(-maxf(delta, 0.0) * exchange_scale / _lag_s))


func glow_strength() -> float:
	# Keep the visibility curve in sync with exhaust_incandescence.gdshader.
	return emissivity * smoothstep(VISIBLE_ONSET_C, 650.0, wall_c) * exp(22135.0 * (1.0 / 1273.15 - 1.0 / (clampf(wall_c, VISIBLE_ONSET_C, 1100.0) + 273.15)))
