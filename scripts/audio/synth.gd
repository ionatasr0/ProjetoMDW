class_name Synth
extends RefCounted
## Síntese procedural de áudio (efeitos e trilhas originais, gerados em tempo de execução).
## PROVISÓRIO: substituível por áudio gravado/composto em assets/audio — ver ASSET_MANIFEST.md.

const RATE := 22050


static func to_stream(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, v)
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = bytes
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = samples.size()
	return s


static func _env(t: float, dur: float, attack: float, release: float) -> float:
	if t < attack:
		return t / maxf(attack, 0.0001)
	var rel_start := dur - release
	if t > rel_start:
		return maxf(0.0, (dur - t) / maxf(release, 0.0001))
	return 1.0


## Ruído filtrado (passa-baixa simples) com envelope.
static func noise_burst(dur: float, cutoff: float, attack: float = 0.002, release: float = 0.08, gain: float = 0.8, seed_v: int = 1) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var a := clampf(cutoff / RATE * 6.28, 0.001, 1.0)
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		y += a * (rng.randf_range(-1.0, 1.0) - y)
		out[i] = y * gain * _env(t, dur, attack, release)
	return to_stream(out)


## Tom com glissando de frequência (f0 -> f1).
static func tone(dur: float, f0: float, f1: float, wave: String = "sine", gain: float = 0.5, attack: float = 0.005, release: float = 0.1) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := lerpf(f0, f1, t / dur)
		phase += f / RATE
		var v := 0.0
		match wave:
			"square":
				v = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
				v *= 0.5
			"saw":
				v = fmod(phase, 1.0) * 2.0 - 1.0
				v *= 0.6
			"tri":
				v = absf(fmod(phase, 1.0) * 4.0 - 2.0) - 1.0
			_:
				v = sin(phase * TAU)
		out[i] = v * gain * _env(t, dur, attack, release)
	return to_stream(out)


## Impacto: ruído + tom grave.
static func impact(dur: float, f0: float, noise_cut: float, gain: float = 0.8) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f0 * 13.0)
	var a := clampf(noise_cut / RATE * 6.28, 0.001, 1.0)
	var y := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var e := exp(-t * 18.0 / dur)
		y += a * (rng.randf_range(-1.0, 1.0) - y)
		phase += lerpf(f0, f0 * 0.5, t / dur) / RATE
		out[i] = (y * 0.7 + sin(phase * TAU) * 0.6) * e * gain
	return to_stream(out)


## Loop de ruído ambiente (chuva, vento, mar).
static func ambience(kind: String, dur: float = 4.0) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	var y := 0.0
	var y2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		match kind:
			"rain":
				y += 0.35 * (w - y)
				var drop := 0.0
				if rng.randf() < 0.0015:
					drop = rng.randf_range(0.3, 0.7)
				out[i] = y * 0.35 + drop
			"wind":
				y += 0.02 * (w - y)
				var m := 0.6 + 0.4 * sin(t * TAU / dur * 2.0)
				out[i] = y * 2.2 * m
			"sea":
				y += 0.05 * (w - y)
				y2 += 0.3 * (w - y2)
				var swell := 0.5 + 0.5 * sin(t * TAU / dur)
				out[i] = (y * 1.5 + y2 * 0.15) * (0.3 + 0.7 * swell * swell)
			"night":
				y += 0.03 * (w - y)
				var chirp := 0.0
				var cyc := fmod(t * 3.1, 1.0)
				if cyc < 0.08:
					chirp = sin(t * TAU * 4200.0) * 0.08 * sin(cyc / 0.08 * PI)
				out[i] = y * 0.6 + chirp
			"machine":
				y += 0.1 * (w - y)
				out[i] = sin(t * TAU * 55.0) * 0.25 + sin(t * TAU * 110.0) * 0.1 + y * 0.2
			_:
				out[i] = 0.0
	# crossfade nas pontas para o loop não estalar
	var fade := int(0.05 * RATE)
	for i in fade:
		var k := float(i) / fade
		out[i] *= k
		out[n - 1 - i] *= k
	return to_stream(out, true)


## Trilha generativa: pad de acordes + notas esparsas. mood: calm, tension, hope, menu.
static func music_loop(mood: String) -> AudioStreamWAV:
	var progressions := {
		"menu": [[57, 60, 64], [53, 57, 60], [55, 59, 62], [52, 55, 59]],
		"calm": [[50, 53, 57], [46, 50, 53], [48, 52, 55], [45, 48, 52]],
		"tension": [[45, 48, 51], [44, 47, 51], [45, 48, 51], [46, 49, 53]],
		"hope": [[48, 52, 55], [53, 57, 60], [55, 59, 62], [48, 52, 55]],
	}
	var prog: Array = progressions.get(mood, progressions["calm"])
	var chord_dur := 4.0
	var dur := chord_dur * prog.size()
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = mood.hash()
	for ci in prog.size():
		var chord: Array = prog[ci]
		var start := int(ci * chord_dur * RATE)
		var len_s := int(chord_dur * RATE)
		for note in chord:
			var f := 440.0 * pow(2.0, (float(note) - 69.0) / 12.0)
			var ph := rng.randf()
			for i in len_s:
				var t := float(i) / RATE
				var e := minf(t / 1.2, 1.0) * minf((chord_dur - t) / 1.2 + 0.25, 1.0)
				ph += f / RATE
				var v := sin(ph * TAU) * 0.6 + sin(ph * TAU * 2.003) * 0.15 + sin(ph * TAU * 0.5) * 0.2
				var idx := start + i
				if idx < n:
					out[idx] += v * e * 0.07
		# melodia esparsa
		if mood != "tension" or ci % 2 == 0:
			var mel_note: int = int(chord[rng.randi() % chord.size()]) + 12
			var mf := 440.0 * pow(2.0, (float(mel_note) - 69.0) / 12.0)
			var mstart := start + int(rng.randf_range(0.5, 2.0) * RATE)
			var mlen := int(1.6 * RATE)
			var mph := 0.0
			for i in mlen:
				var t := float(i) / RATE
				mph += mf / RATE
				var idx := mstart + i
				if idx < n:
					out[idx] += sin(mph * TAU) * exp(-t * 2.2) * 0.09
	if mood == "tension":
		var ph2 := 0.0
		for i in n:
			var t := float(i) / RATE
			ph2 += 41.2 / RATE
			out[i] += sin(ph2 * TAU) * 0.05 * (0.5 + 0.5 * sin(t * TAU * 0.5))
	var fade := int(0.3 * RATE)
	for i in fade:
		var k := float(i) / fade
		out[i] *= k
		out[n - 1 - i] *= k
	return to_stream(out, true)


static func _buf(dur: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(dur * RATE))
	return out


## Dobradiça velha: tom áspero que treme e sobe.
static func creak(dur: float) -> AudioStreamWAV:
	var out := _buf(dur)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var ph := 0.0
	var jit := 0.0
	for i in out.size():
		var t := float(i) / RATE
		jit += 0.02 * (rng.randf_range(-1.0, 1.0) - jit)
		ph += (210.0 + 190.0 * t / dur + 60.0 * sin(t * 31.0) + jit * 900.0) / RATE
		var saw := fmod(ph, 1.0) * 2.0 - 1.0
		var grit := 0.5 + 0.5 * signf(sin(t * TAU * (24.0 + 20.0 * t)))
		out[i] = saw * grit * 0.3 * _env(t, dur, 0.04, 0.2)
	return to_stream(out)


## Faísca elétrica: estalos curtos.
static func crackle(dur: float) -> AudioStreamWAV:
	var out := _buf(dur)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var e := 0.0
	for i in out.size():
		var t := float(i) / RATE
		if rng.randf() < 0.004:
			e = rng.randf_range(0.4, 1.0)
		e *= 0.994
		out[i] = (rng.randf_range(-1.0, 1.0) * 0.7 + 0.3 * signf(sin(t * TAU * 120.0))) * e * 0.7 * _env(t, dur, 0.002, 0.15)
	return to_stream(out)


## Rádio fora do ar: chiado com bipes do Orion por baixo.
static func radio(dur: float) -> AudioStreamWAV:
	var out := _buf(dur)
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var y := 0.0
	for i in out.size():
		var t := float(i) / RATE
		y += 0.45 * (rng.randf_range(-1.0, 1.0) - y)
		var gate := 0.35 + 0.65 * float(fmod(t * 3.7, 1.0) < 0.55)
		var bip := sin(t * TAU * (720.0 + 240.0 * floorf(fmod(t * 6.0, 3.0)))) * float(fmod(t * 6.0, 1.0) < 0.35) * 0.12
		out[i] = (y * 0.3 * gate + bip) * _env(t, dur, 0.05, 0.4)
	return to_stream(out)
