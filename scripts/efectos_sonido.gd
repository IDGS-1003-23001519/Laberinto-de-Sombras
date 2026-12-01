extends Node
const RATE := 22050

var streams := {}
var pool: Array[AudioStreamPlayer] = []
var ambient: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	ambient = AudioStreamPlayer.new()
	add_child(ambient)
	_build()

func _buf(duration: float) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(int(duration * RATE))
	return a

func _make(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w

func _build() -> void:
	streams["coin"] = _gen_coin()
	streams["shot"] = _gen_shot()
	streams["step"] = _gen_step()
	streams["click"] = _gen_click()
	streams["reload"] = _gen_reload()
	streams["hurt"] = _gen_hurt()
	streams["heartbeat"] = _gen_heartbeat()
	streams["groan"] = _gen_groan()
	streams["door"] = _gen_door()
	streams["pickup"] = _gen_pickup()
	streams["ambient"] = _gen_ambient()

func _gen_coin() -> AudioStreamWAV:
	var a := _buf(0.6)
	for i in a.size():
		var t := float(i) / RATE
		a[i] = (sin(TAU * 1318.0 * t) + 0.5 * sin(TAU * 1976.0 * t) + 0.25 * sin(TAU * 2637.0 * t)) * exp(-5.0 * t) * 0.35
	return _make(a)

func _gen_pickup() -> AudioStreamWAV:
	var a := _buf(0.3)
	for i in a.size():
		var t := float(i) / RATE
		var f := 520.0 + 900.0 * t
		a[i] = sin(TAU * f * t) * exp(-8.0 * t) * 0.4
	return _make(a)

func _gen_shot() -> AudioStreamWAV:
	var a := _buf(0.4)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		lp = lp * 0.6 + (randf() * 2.0 - 1.0) * 0.4
		a[i] = lp * exp(-16.0 * t) * 0.9 + sin(TAU * 65.0 * t) * exp(-9.0 * t) * 0.7
	return _make(a)

func _gen_step() -> AudioStreamWAV:
	var a := _buf(0.14)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		lp = lp * 0.9 + (randf() * 2.0 - 1.0) * 0.1
		a[i] = lp * exp(-30.0 * t) * 1.6
	return _make(a)

func _gen_click() -> AudioStreamWAV:
	var a := _buf(0.06)
	for i in a.size():
		var t := float(i) / RATE
		a[i] = (randf() * 2.0 - 1.0) * exp(-70.0 * t) * 0.5
	return _make(a)

func _gen_reload() -> AudioStreamWAV:
	var a := _buf(0.5)
	for i in a.size():
		var t := float(i) / RATE
		var env := exp(-70.0 * t)
		if t >= 0.28:
			env += exp(-70.0 * (t - 0.28))
		a[i] = (randf() * 2.0 - 1.0) * env * 0.4
	return _make(a)

func _gen_hurt() -> AudioStreamWAV:
	var a := _buf(0.35)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		lp = lp * 0.8 + (randf() * 2.0 - 1.0) * 0.2
		a[i] = sin(TAU * 140.0 * t) * exp(-7.0 * t) * 0.7 + lp * exp(-18.0 * t) * 0.5
	return _make(a)

func _gen_heartbeat() -> AudioStreamWAV:
	var a := _buf(0.6)
	for i in a.size():
		var t := float(i) / RATE
		var v := sin(TAU * 52.0 * t) * exp(-22.0 * t)
		var t2 := t - 0.2
		if t2 > 0.0:
			v += 0.7 * sin(TAU * 48.0 * t2) * exp(-22.0 * t2)
		a[i] = v * 0.9
	return _make(a)

func _gen_groan() -> AudioStreamWAV:
	var dur := 1.4
	var a := _buf(dur)
	var ph := 0.0
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var f := 75.0 + 12.0 * sin(t * 5.0)
		ph += TAU * f / RATE
		lp = lp * 0.85 + (randf() * 2.0 - 1.0) * 0.15
		var v := sin(ph) + 0.6 * sin(2.0 * ph) + 0.35 * sin(3.0 * ph) + lp * 0.5
		var env := pow(sin(PI * t / dur), 1.5)
		a[i] = v * env * 0.3
	return _make(a)

func _gen_door() -> AudioStreamWAV:
	var dur := 2.0
	var a := _buf(dur)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		lp = lp * 0.97 + (randf() * 2.0 - 1.0) * 0.03
		var env := sin(PI * t / dur)
		a[i] = (lp * 1.6 + sin(TAU * 45.0 * t) * 0.4) * env * 0.7
	return _make(a)

func _gen_ambient() -> AudioStreamWAV:
	var dur := 6.0
	var a := _buf(dur)
	var lp := 0.0
	var drips := [1.3, 4.1]
	for i in a.size():
		var t := float(i) / RATE
		# zumbido grave (frecuencias multiplos de 1/6 Hz para que el loop sea continuo)
		var v := 0.22 * sin(TAU * 55.0 * t) + 0.14 * sin(TAU * 55.5 * t) + 0.07 * sin(TAU * 82.5 * t) + 0.04 * sin(TAU * 110.0 * t)
		# viento
		lp = lp * 0.96 + (randf() * 2.0 - 1.0) * 0.04
		v += lp * 1.2 * (0.5 - 0.5 * cos(TAU * t / dur))
		# goteo
		for td in drips:
			var d: float = t - td
			if d >= 0.0 and d < 0.4:
				v += sin(TAU * 2200.0 * d) * exp(-40.0 * d) * 0.12
			var d2: float = t - td - 0.16
			if d2 >= 0.0 and d2 < 0.4:
				v += sin(TAU * 2000.0 * d2) * exp(-45.0 * d2) * 0.05
		a[i] = v * 0.6
	return _make(a, true)

func play(sound: String, vol: float = 0.0, pitch: float = 1.0) -> void:
	if not streams.has(sound):
		return
	var p: AudioStreamPlayer = null
	for q in pool:
		if not q.playing:
			p = q
			break
	if p == null:
		p = pool[0]
	p.stream = streams[sound]
	p.volume_db = vol
	p.pitch_scale = pitch
	p.play()

func start_ambient(vol: float = -6.0) -> void:
	ambient.stream = streams["ambient"]
	ambient.volume_db = vol
	if not ambient.playing:
		ambient.play()

func stop_ambient() -> void:
	ambient.stop()
