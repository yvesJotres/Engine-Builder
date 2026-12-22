class_name ExhaustGas
extends RefCounted

# One-dimensional unsteady exhaust gas. Each drawn pipe is a row of cells. Pressure, velocity and
# temperature move with the gas, reflect at area changes, and leave at the open tail. The cylinder
# blows into the primary through the valve; the sound is the tail flow of this same gas.
# The solver is native (gdextension/src/exhaust_gas.cpp). This holds its constants and lets a script run it on a layout.

const GAMMA := 1.3
const R := 287.0
const P0 := 101325.0
const T0 := 300.0
const CELL_M := 0.02 # as in exhaust_gas.h
const AUDIO_RATE := 44100.0
const FLAMMABLE_CHARGE_FRACTION := 0.5 # the charge must be at least this share of the cell's gas: diluted with burnt gas the oxygen falls under the limiting oxygen concentration (about 11 vol percent for hydrocarbons, NFPA 69) at about this share
const IGNITION_K := 900.0 # K, the cell gas temperature at which a flammable cell lights (the hot blowdown of a fired cylinder mixing into the charge); an estimate, the same figure the cylinder used for its wall

var _native := ExhaustNative.new()
var vented_kg: float: # unlit charge that left through the open end unburnt, kg
	get: return _native.vented_kg()
var burned_j: float: # heat released by burning in the pipe since it was built, J
	get: return _native.burned_j()
var record_audio := true:
	set(on):
		record_audio = on
		_native.set_record_audio(on)


func build(layout: ExhaustLayout) -> void:
	_native.build(layout.to_native_dict())


func port_pressure(cylinder_index: int) -> float:
	return _native.port_pressure(cylinder_index)


func port_temperature(cylinder_index: int) -> float:
	return _native.port_temperature(cylinder_index)


# mdot > 0 is gas leaving the cylinder into the pipe. power is the enthalpy flux, watts, same sign.
func apply_valve(cylinder_index: int, mdot: float, power: float) -> void:
	_native.apply_valve(cylinder_index, mdot, power)


# Marks `charge_kg` of unlit fresh charge (fuel and its air) in the port cell of a cylinder; each kg releases q_per_kg joules burning.
func mark_unlit(cylinder_index: int, charge_kg: float, q_per_kg: float) -> void:
	_native.mark_unlit(cylinder_index, charge_kg, q_per_kg)


func unlit_kg() -> float:
	return _native.unlit_kg()


func add_energy(cylinder_index: int, joules: float) -> void:
	_native.add_energy(cylinder_index, joules)


func station_pressure(pipe_index: int) -> float:
	return _native.station_pressure(pipe_index)


func tail_volume_flow() -> float:
	return _native.tail_volume_flow()


func take_flow() -> PackedFloat32Array:
	return _native.take_flow()


func advance(dt: float) -> void:
	_native.advance(dt)


func set_wall_temperature(kelvin: float) -> void:
	_native.set_wall_temperature(kelvin)


func max_wall_temperature() -> float:
	return _native.max_wall_temperature()


static func cell_count(length: float) -> int:
	return maxi(1, int(length / CELL_M))


static func ambient_sound_speed() -> float:
	return sqrt(GAMMA * R * T0)
