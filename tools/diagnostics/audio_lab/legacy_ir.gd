extends RefCounted

# Historical reference for comparing old sound designs. Never loaded by the game.
const RATE := 44100.0
const MAX_TAPS := 16384
const IR_MUFFLER := "res://assets/ir/mild_exhaust.wav"
const IR_OPEN := "res://assets/ir/sharp_01.wav"
static var _kernels := {}
static var _generated_irs := {}


# Measured per-bike override wins. Otherwise the recorded base is modified by the engine's own pipe geometry,
# so every engine gets a distinct effective body instead of sharing one muffler can.
static func _load_ir(spec: EngineSpec, layout: ExhaustLayout) -> PackedFloat32Array:
	if spec.exhaust_ir_path != "":
		return _kernel(spec.exhaust_ir_path)
	var base_path := _base_ir_path(layout)
	var key := _ir_key(spec, layout, base_path)
	if _generated_irs.has(key):
		return _generated_irs[key]
	var base := _kernel(base_path)
	var body := ExhaustIr.modify(base, spec, layout)
	if body.is_empty():
		body = base
	_generated_irs[key] = body
	return body


static func _base_ir_path(layout: ExhaustLayout) -> String:
	if layout == null:
		return IR_MUFFLER
	for pipe in layout.pipes:
		if pipe.kind == "muffler":
			return IR_MUFFLER
	return IR_OPEN


static func _ir_key(spec: EngineSpec, layout: ExhaustLayout, base_path: String) -> String:
	var layout_key := ""
	if layout != null:
		for pipe in layout.pipes:
			layout_key += "%s:%.4f:%.6f;" % [pipe.kind, pipe.length_m(), pipe.area_m2()]
	return "%s|%d|%.2f|%.2f|%.2f|%s|%.2f|%s|%.1f|%s" % [
		base_path, spec.cylinders, spec.displacement_cc, spec.bore_mm, spec.stroke_mm, spec.header,
		spec.header_primary_mm, spec.muffler_style, spec.redline_rpm, layout_key,
	]


static func generated_ir_count() -> int:
	return _generated_irs.size()


static func clear_generated_irs() -> void:
	_generated_irs.clear()


static func _kernel(path: String) -> PackedFloat32Array:
	if _kernels.has(path):
		return _kernels[path]
	var pcm := _read_wav(path)
	var taps := MAX_TAPS
	if not pcm.is_empty():
		taps = mini(pcm.size(), MAX_TAPS)
	var kernel := PackedFloat32Array()
	kernel.resize(taps)
	if pcm.is_empty():
		for i in taps:
			var t := float(i) / RATE
			kernel[i] = exp(-t * 90.0) * sin(TAU * 240.0 * t)
	else:
		# the recording plays at the output rate: every sample is a tap, up to MAX_TAPS
		for i in taps:
			kernel[i] = pcm[i]
	var weight := 0.0
	for i in taps:
		weight += absf(kernel[i])
	if weight > 0.0:
		for i in taps:
			kernel[i] /= weight
	_kernels[path] = kernel
	return kernel


static func _read_wav(path: String) -> PackedFloat32Array:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return PackedFloat32Array()
	file.get_buffer(12)
	var pcm := PackedByteArray()
	var bits := 16
	while file.get_position() + 8 <= file.get_length():
		var chunk := file.get_buffer(4).get_string_from_ascii()
		var size := file.get_32()
		if chunk == "fmt ":
			file.get_16()
			file.get_16()
			file.get_32()
			file.get_32()
			file.get_16()
			bits = file.get_16()
			if size > 16:
				file.seek(file.get_position() + size - 16)
		elif chunk == "data":
			pcm = file.get_buffer(size)
			break
		else:
			file.seek(file.get_position() + size)
	file.close()
	if bits != 16 or pcm.size() < 2:
		return PackedFloat32Array()
	var count := pcm.size() >> 1
	var samples := PackedFloat32Array()
	samples.resize(count)
	var end := 0
	for i in count:
		var value := pcm[i * 2] | (pcm[i * 2 + 1] << 8)
		if value >= 32768:
			value -= 65536
		samples[i] = float(value)
		if value != 0:
			end = i + 1
	# keep the whole recording: the quiet tail is the sound of the canister and the room, and trimming it at an
	# absolute level (-50 dBFS here) was throwing away the part that gives the pipe its depth
	end = clampi(end, 0, mini(count, MAX_TAPS))
	if end == 0:
		return PackedFloat32Array()
	return samples.slice(0, end)
