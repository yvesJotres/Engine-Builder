class_name SplMeter
extends RefCounted

# Sound pressure level where a real exhaust noise test puts the microphone: 0.5 m from the outlet, 45 degrees off the
# direction of the flow, at the height of the outlet, outboard of the bike so the bodywork does not shadow it, and never
# lower than 0.2 m above the ground. That is the geometry of the JIS D 1030 / SAE J1287 proximity test, i.e. the same
# point the ZX-25R's 90 dB(A) label is measured at, so the number on the dash can be held against a published one.
#
# EngineSound.output_rms estimates pressure at its 1/r reference distance (18 scene units), so what the
# microphone hears is those samples through the free field law over the last 1.3 m:
#     SPL = 20*log10(rms) + REFERENCE_DB + free_field_db(MIC_DISTANCE)
# It deliberately does NOT use SpatialFalloff.gain_db: that carries max_db (the near-field cap that stops a zoomed-in
# camera being blasted) and the max_distance cull, and both are playback guards rather than properties of the source.
# With them, moving the microphone from 1 m to 0.5 m would change the reading by 0 dB; a real meter reads 6.02 dB more
# at half the distance, and a test position that does not do that is a lie.
#
# EngineSound measures the source before playback gain, tone and peak protection.
# The flat meter treats 1 Pa as 94 dB SPL. Auxiliary layer levels are estimates.
# A-weighting cuts the low frequencies where most of an engine's energy sits, so dB(A) comes out BELOW this reading.
const REFERENCE_DB := 94.0 # 1 Pa at EngineSound.UNIT_SIZE
const MIC_DISTANCE := 5.0 # 0.5 m from the outlet; 1 scene unit = 10 cm
const MIC_ANGLE_DEG := 45.0 # off the exhaust flow, the angle the test stands the microphone at
const MIC_MIN_HEIGHT := 2.0 # scene units above the ground: the standard's floor for the microphone
const FLOOR_DB := 30.0 # quieter than a quiet room: the meter shows nothing rather than a number nobody can use


# Level in dB SPL for the RMS of the recent source pressure in pascals.
static func level_db(rms: float) -> float:
	var falloff := SpatialFalloff.free_field_db(MIC_DISTANCE, EngineSound.UNIT_SIZE)
	return linear_to_db(maxf(rms, 1e-9)) + REFERENCE_DB + falloff


# What the dashboard prints: the reading, or a dash when there is nothing to read.
static func text(db: float) -> String:
	return "%d dB" % roundi(db) if db >= FLOOR_DB else "-- dB"
