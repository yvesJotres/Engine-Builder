class_name LayerBank
extends RefCounted

# Scale each source before mixing. EngineSound takes the starter separately
# so that its relay and brushes do not drive the running engine compressor.

const GAIN_VALVETRAIN := 0.055 # valve impact and cam chain level with the live pipe, estimated from stock ZX-25R recordings
const GAIN_MECHANICAL := 0.5
const GAIN_DRIVELINE := 0.08
const GAIN_TURBO := 0.4
const GAIN_KNOCK := 0.4
const GAIN_SUPERCHARGER := 1.0 # the layer's own amplitude already sets its level
const GAIN_STARTER := 2.0
const GAIN_DYNAMO := 1.0 # the layer's own amplitude already sets its level
const GAIN_STRUCTURE := 1.0 # structure-borne combustion noise; level anchored to the Ninja idle engine-mic (doc 25)

var enabled := true # false switches every layer off, for comparing against the plain engine sound
var _layers: Array[SoundLayer] = []
var _gains: Array[float] = []
var _names: Array[String] = []
var _tuned: Array[float] = [] # the gain each layer was tuned to, so a level scales it
var _mix := PackedFloat32Array()
var starter_mix := PackedFloat32Array()


# The standard set. The same on every platform: the sound must not depend on the device.
static func standard() -> LayerBank:
	var bank := LayerBank.new()
	bank.add(ValvetrainLayer.new(), GAIN_VALVETRAIN, "valvetrain")
	bank.add(MechanicalLayer.new(), GAIN_MECHANICAL, "mechanical")
	bank.add(DrivelineLayer.new(), GAIN_DRIVELINE, "driveline")
	bank.add(TurboLayer.new(), GAIN_TURBO, "turbo")
	bank.add(KnockLayer.new(), GAIN_KNOCK, "knock")
	bank.add(SuperchargerLayer.new(), GAIN_SUPERCHARGER, "supercharger")
	bank.add(StarterLayer.new(), GAIN_STARTER, "starter")
	bank.add(DynamoLayer.new(), GAIN_DYNAMO, "dynamo")
	bank.add(StructureLayer.new(), GAIN_STRUCTURE, "structure")
	return bank


func add(layer: SoundLayer, gain: float, layer_name: String) -> void:
	_layers.append(layer)
	_gains.append(gain)
	_names.append(layer_name)
	_tuned.append(gain)


# Scales a layer by name against its tuned gain. A scale of 0 silences it; a missing name does nothing.
func set_scale(layer_name: String, scale: float) -> void:
	var index := _names.find(layer_name)
	if index >= 0:
		_gains[index] = _tuned[index] * scale


func configure(spec: EngineSpec) -> void:
	for layer in _layers:
		layer.configure(spec)


func reset() -> void:
	for layer in _layers:
		layer.reset()


# Sets one layer's gain by its index in the order they were added. A gain of 0 turns it off.
func set_gain(index: int, gain: float) -> void:
	if index >= 0 and index < _gains.size():
		_gains[index] = gain


func layer_count() -> int:
	return _layers.size()


# Renders frames mono samples: every layer, scaled by its gain, summed.
func render(frames: int, c: SoundContext, split_starter := false) -> PackedFloat32Array:
	if _mix.size() != frames:
		_mix.resize(frames)
	_mix.fill(0.0)
	if split_starter:
		starter_mix.resize(frames)
		starter_mix.fill(0.0)
	if not enabled or frames <= 0:
		return _mix
	for index in _layers.size():
		var gain := _gains[index]
		if gain <= 0.0:
			continue
		var block := _layers[index].render(frames, c)
		if split_starter and _names[index] == "starter":
			for i in frames:
				starter_mix[i] = block[i] * gain
		else:
			for i in frames:
				_mix[i] += block[i] * gain
	return _mix
