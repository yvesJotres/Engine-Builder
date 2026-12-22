class_name PhysicalPipeIr
extends RefCounted

# The exhaust body from the pipe geometry alone: a plane-wave transfer-matrix model of the layout the drawing and the sim build, turned into an impulse
# response. No recording is involved, so a longer pipe rings lower, a wider can moves its chamber modes, and a catalyst or a packed muffler damps what
# its loss figure says.
#
#   - Every pipe is cut into constant-area slices from its radius profile; each slice is a lossy duct (layout loss per metre plus the viscous and thermal
#     boundary-layer loss of the wall, Kirchhoff: alpha = sqrt(w nu / 2) / (r c) x (1 + (gamma - 1) / sqrt(Pr))).
#   - The valve end is a volume-velocity source into the first primary. The other primaries hang on the collector as rigid-ended side branches (their
#     valves are closed most of the cycle). Secondary pipes of a 4-2-1 are the same pipe in parallel.
#   - The outlet is loaded with the radiation impedance of an unflanged open pipe (Levine and Schwinger, low-frequency form).
#   - H(f) = j w U_out / U_source: a mouth radiates pressure in proportion to the rate of change of its volume velocity (a monopole), so the source it
#     is fed is the port volume flow itself (EngineSim.take_blowdown), not its derivative.
#   - Gas temperature per kind is ExhaustIr.GAS_C.
# Assumptions: plane waves (good below about 1.7 kHz for a 55 mm can; above that the response is only a trend), linear, no mean flow, perforations and
# packing only as the loss figure, no end corrections at area steps. Built once per layout (about 2,200 frequencies x about 15 slices, then one FFT) and cached;
# the playback is the existing convolution, so the per-frame cost is the same as any other impulse response.

const RATE := 44100.0
const RHO0 := 1.204 # kg/m3, air at 20 C and 1 atm (101325 / (287 x 293.15)); the monopole's pressure per unit of volume acceleration
const NFFT := 16384
const TAPS := 8192
const F_MAX := 6000.0 # the model is not trusted above this; faded out over its top 1 kHz
const GAMMA := 1.3
const R_GAS := 287.0
const PRANDTL := 0.71
const VT_FACTOR := 1.0 + (GAMMA - 1.0) / 0.8426 # 1 + (gamma - 1) / sqrt(Pr)

static var _cache := {}


# absolute_ref_m > 0 returns the response in pascals per m3/s at that distance (a monopole: p = rho0/(4 pi r) x the transfer). Otherwise
# the response is peak-normalised to 0.9, which is what the existing callers and tests expect.
static func build(layout: ExhaustLayout, absolute_ref_m := 0.0) -> PackedFloat32Array:
	if layout == null or layout.pipes.size() < 2:
		return PackedFloat32Array()
	var key := _key(layout) + ("" if absolute_ref_m <= 0.0 else "|pa%.3f" % absolute_ref_m)
	if _cache.has(key):
		return _cache[key]
	var chain := _chain(layout)
	var half := NFFT / 2
	var re := PackedFloat64Array()
	var im := PackedFloat64Array()
	re.resize(NFFT)
	im.resize(NFFT)
	var bins := mini(half, int(F_MAX / RATE * NFFT))
	for i in range(1, bins + 1):
		var f := float(i) * RATE / NFFT
		var h := _transfer(chain, 2.0 * PI * f)
		var fade := 1.0
		if f > F_MAX - 1000.0:
			fade = 0.5 + 0.5 * cos(PI * (f - (F_MAX - 1000.0)) / 1000.0)
		re[i] = h.x * fade
		im[i] = h.y * fade
		re[NFFT - i] = h.x * fade # Hermitian mirror: a real impulse response
		im[NFFT - i] = -h.y * fade
	_fft(re, im, true)
	var ir := PackedFloat32Array()
	ir.resize(TAPS)
	var peak := 1.0e-12
	for i in TAPS:
		peak = maxf(peak, absf(re[i]))
	var gain := 0.9 / peak
	if absolute_ref_m > 0.0:
		gain = RHO0 / (4.0 * PI * absolute_ref_m)
	for i in TAPS:
		var tail := 1.0
		if i > TAPS - 1024:
			tail = 0.5 + 0.5 * cos(PI * float(i - (TAPS - 1024)) / 1024.0)
		ir[i] = float(re[i] * gain * tail)
	_cache[key] = ir
	return ir


static func clear_cache() -> void:
	_cache.clear()


# The resonances of the model: the frequencies where |H| has a local maximum between lo and hi, strongest first (for tests and the audio lab).
static func resonances(layout: ExhaustLayout, lo := 40.0, hi := 1500.0) -> PackedFloat32Array:
	var chain := _chain(layout)
	var mags := PackedFloat32Array()
	var freqs := PackedFloat32Array()
	var f := lo
	while f <= hi:
		var h := _transfer(chain, 2.0 * PI * f)
		freqs.append(f)
		mags.append(h.length())
		f += 2.0
	var found := []
	for i in range(1, mags.size() - 1):
		if mags[i] > mags[i - 1] and mags[i] >= mags[i + 1]:
			found.append([mags[i], freqs[i]])
	found.sort_custom(func(a, b): return a[0] > b[0])
	var out := PackedFloat32Array()
	for e in found:
		out.append(e[1])
	return out


static func _key(layout: ExhaustLayout) -> String:
	var k := ""
	for p in layout.pipes:
		k += "%s:%.4f:%.6f:%.2f:%d;" % [p.kind, p.length_m(), p.area_m2(p.outer_radii()), p.loss, p.radii.size()]
		for r in p.outer_radii():
			k += "%.4f," % r
	return k


# {src: slices of the first primary, branches: [slices], main: [{slices, par}], tail_r: outlet radius m}. A slice is [length_m, radius_m, kind, loss].
static func _chain(layout: ExhaustLayout) -> Dictionary:
	var src := _slices(layout.pipes[0])
	var branches := []
	var main := []
	var kinds := {}
	for i in range(1, layout.pipes.size()):
		var p: ExhaustLayout.Pipe = layout.pipes[i]
		if p.kind == "primary":
			branches.append(_slices(p))
		elif kinds.has(p.kind):
			main[kinds[p.kind]]["par"] += 1.0 # the same stage again: a parallel pipe
		else:
			kinds[p.kind] = main.size()
			main.append({"slices": _slices(p), "par": 1.0})
	var tail_r := 0.028
	if not main.is_empty():
		var last: Array = main[main.size() - 1]["slices"]
		tail_r = last[last.size() - 1][1]
	return {"src": src, "branches": branches, "main": main, "tail_r": tail_r}


static func _slices(pipe: ExhaustLayout.Pipe) -> Array:
	var out := []
	var total := pipe.length_m()
	var n := maxi(pipe.radii.size() - 1, 1)
	for i in n:
		var r0 := float(pipe.outer_radii()[mini(i, pipe.radii.size() - 1)]) / Units.M_TO_SCENE
		var r1 := float(pipe.outer_radii()[mini(i + 1, pipe.radii.size() - 1)]) / Units.M_TO_SCENE
		var r := 0.5 * (r0 + r1)
		if r <= 0.0:
			r = 0.02
		var seg := total / float(n)
		if not out.is_empty() and absf(out[out.size() - 1][1] - r) < 1.0e-6:
			out[out.size() - 1][0] += seg # a constant-area run is one duct
		else:
			out.append([seg, r, pipe.kind, pipe.loss])
	return out


# Complex 2x2 as [a_re, a_im, b_re, b_im, c_re, c_im, d_re, d_im].
static func _duct(slice: Array, w: float, par: float) -> PackedFloat64Array:
	var temp_k: float = float(ExhaustIr.GAS_C.get(slice[2], 500.0)) + 273.15
	var c := sqrt(GAMMA * R_GAS * temp_k)
	var rho := 101325.0 / (R_GAS * temp_k)
	var r: float = slice[1]
	var nu := 1.458e-6 * pow(temp_k, 1.5) / (temp_k + 110.4) / rho
	var alpha: float = float(slice[3]) + sqrt(w * nu * 0.5) / (r * c) * VT_FACTOR
	var x: float = w / c * float(slice[0])
	var y: float = alpha * float(slice[0])
	var ch := cosh(y)
	var sh := sinh(y)
	# cos(x - j y) and sin(x - j y)
	var cos_re := cos(x) * ch
	var cos_im := sin(x) * sh
	var sin_re := sin(x) * ch
	var sin_im := -cos(x) * sh
	var z0 := rho * c / (PI * r * r * par)
	# [[cos, j z0 sin], [j sin / z0, cos]]
	return PackedFloat64Array([cos_re, cos_im, -z0 * sin_im, z0 * sin_re, -sin_im / z0, sin_re / z0, cos_re, cos_im])


static func _mul(a: PackedFloat64Array, b: PackedFloat64Array) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(8)
	for row in 2:
		for col in 2:
			var re := 0.0
			var im := 0.0
			for k in 2:
				var ar := a[row * 4 + k * 2]
				var ai := a[row * 4 + k * 2 + 1]
				var br := b[k * 4 + col * 2]
				var bi := b[k * 4 + col * 2 + 1]
				re += ar * br - ai * bi
				im += ar * bi + ai * br
			out[row * 4 + col * 2] = re
			out[row * 4 + col * 2 + 1] = im
	return out


static func _run(slices: Array, w: float, par: float) -> PackedFloat64Array:
	var m := PackedFloat64Array([1, 0, 0, 0, 0, 0, 1, 0])
	for s in slices:
		m = _mul(m, _duct(s, w, par))
	return m


static func _cdiv(ar: float, ai: float, br: float, bi: float) -> Vector2:
	var d := br * br + bi * bi
	return Vector2((ar * br + ai * bi) / d, (ai * br - ar * bi) / d)


static func _transfer(chain: Dictionary, w: float) -> Vector2:
	var tm := PackedFloat64Array([1, 0, 0, 0, 0, 0, 1, 0])
	for stage in chain["main"]:
		tm = _mul(tm, _run(stage["slices"], w, stage["par"]))
	var tail_k: float = float(ExhaustIr.GAS_C["tail"]) + 273.15
	var c_t := sqrt(GAMMA * R_GAS * tail_k)
	var rho_t := 101325.0 / (R_GAS * tail_k)
	var a: float = chain["tail_r"]
	var z0 := rho_t * c_t / (PI * a * a)
	var ka := w / c_t * a
	var zr := z0 * 0.25 * ka * ka # real part
	var zi := z0 * 0.6133 * ka
	# collector pressure and volume velocity per unit outlet volume velocity: [p_c; u_c] = Tm [Z; 1]
	var pc_re := tm[0] * zr - tm[1] * zi + tm[2]
	var pc_im := tm[0] * zi + tm[1] * zr + tm[3]
	var uc_re := tm[4] * zr - tm[5] * zi + tm[6]
	var uc_im := tm[4] * zi + tm[5] * zr + tm[7]
	var yb_re := 0.0
	var yb_im := 0.0
	for b in chain["branches"]:
		var mb := _run(b, w, 1.0)
		var y := _cdiv(mb[4], mb[5], mb[0], mb[1]) # rigid-ended branch admittance: C / A
		yb_re += y.x
		yb_im += y.y
	var uc1_re := uc_re + yb_re * pc_re - yb_im * pc_im
	var uc1_im := uc_im + yb_re * pc_im + yb_im * pc_re
	var ts := _run(chain["src"], w, 1.0)
	var uin_re := ts[4] * pc_re - ts[5] * pc_im + ts[6] * uc1_re - ts[7] * uc1_im
	var uin_im := ts[4] * pc_im + ts[5] * pc_re + ts[6] * uc1_im + ts[7] * uc1_re
	var h := _cdiv(1.0, 0.0, uin_re, uin_im) # U_out / U_source
	return Vector2(-w * h.y, w * h.x) # x j w


# In-place radix-2 FFT of re/im (length a power of two); inverse = true scales by 1/n.
static func _fft(re: PackedFloat64Array, im: PackedFloat64Array, inverse: bool) -> void:
	var n := re.size()
	var j := 0
	for i in range(1, n):
		var bit := n >> 1
		while j & bit:
			j ^= bit
			bit >>= 1
		j ^= bit
		if i < j:
			var tr := re[i]
			re[i] = re[j]
			re[j] = tr
			var ti := im[i]
			im[i] = im[j]
			im[j] = ti
	var blk := 2
	while blk <= n:
		var ang := 2.0 * PI / blk * (1.0 if inverse else -1.0)
		var wr := cos(ang)
		var wi := sin(ang)
		for i in range(0, n, blk):
			var cr := 1.0
			var ci := 0.0
			for k in blk / 2:
				var ur := re[i + k]
				var ui := im[i + k]
				var vr := re[i + k + blk / 2] * cr - im[i + k + blk / 2] * ci
				var vi := re[i + k + blk / 2] * ci + im[i + k + blk / 2] * cr
				re[i + k] = ur + vr
				im[i + k] = ui + vi
				re[i + k + blk / 2] = ur - vr
				im[i + k + blk / 2] = ui - vi
				var nr := cr * wr - ci * wi
				ci = cr * wi + ci * wr
				cr = nr
		blk <<= 1
	if inverse:
		for i in n:
			re[i] /= n
			im[i] /= n
