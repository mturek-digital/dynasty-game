extends Node
## Dźwięk, muzyka i pogoda (rozbudowa 6.12).
## Wszystkie dźwięki i muzyka są generowane w kodzie (bez plików), muzyka liczy się w wątku przy starcie.
## Pogoda: pogodnie / deszcz / burza / mgła; o świcie często mgła. Deszcz: pola rosną szybciej, pożary gasną.

enum Weather { CLEAR, RAIN, STORM, FOG }
const WEATHER_NAMES := ["pogodnie", "deszcz", "burza", "mgła"]
const RATE := 22050

var main: Node
var rng := RandomNumberGenerator.new()
var sounds := {}                 # krótkie dźwięki: chop, saw, hit, bird, thunder, step
var loops := {}                  # pętle: wind, water, rain
var music := {}                  # day, night, battle
var music_players := {}
var loop_players := {}
var fx_players: Array = []
var music_task := -1
var _music_box: Array = []
var _music_result := {}
var music_ready := false
var music_on := true
var sound_on := true

var weather := Weather.CLEAR
var weather_t := 90.0            # do następnej zmiany pogody (s gry)
var fog_morning := true          # czy dzisiejszy świt jest mglisty
var last_day := -1
var flash_t := 0.0
var thunder_t := -1.0
var next_flash := 8.0
var bird_t := 3.0
var rain: CPUParticles3D
var battle := 0.0                # 0..1 – jak bardzo trwa walka (muzyka)


func setup(m: Node) -> void:
	main = m
	rng.seed = int(main.world_seed) + 909
	sounds["chop"] = _chop()
	sounds["saw"] = _saw()
	sounds["hit"] = _hit()
	sounds["bird"] = _bird()
	sounds["thunder"] = _thunder()
	sounds["step"] = _step()
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		fx_players.append(p)
	for k in ["wind", "water", "rain"]:
		var lp := AudioStreamPlayer.new()
		lp.volume_db = -80.0
		add_child(lp)
		loop_players[k] = lp
	for k in ["day", "night", "battle"]:
		var mp := AudioStreamPlayer.new()
		mp.volume_db = -80.0
		add_child(mp)
		music_players[k] = mp
	# pętle szumów i muzyka powstają w tle. Statyczna funkcja nie wchodzi w ten węzeł,
	# więc nie ściga się z frame_tick / sim_tick na wątku głównym.
	_music_box = []
	music_task = WorkerThreadPool.add_task(Callable(get_script(), "generate_into").bind(_music_box))
	_build_rain()


func _exit_tree() -> void:
	if music_task != -1:
		WorkerThreadPool.wait_for_task_completion(music_task)
		music_task = -1
	# grające strumienie zostają w AudioServer, jeśli węzeł zniknie w trakcie play()
	for k in music_players:
		music_players[k].stop()
		music_players[k].stream = null
	for k in loop_players:
		loop_players[k].stop()
		loop_players[k].stream = null
	for p in fx_players:
		p.stop()
		p.stream = null
	_music_box.clear()
	_music_result.clear()
	music.clear()
	loops.clear()
	sounds.clear()


static func generate_into(box: Array) -> void:
	box.append({
		"wind": _noise_loop(4.0, 0.985, 0.25, 0.6),
		"water": _noise_loop(3.0, 0.55, 0.35, 7.0),
		"rain": _noise_loop(3.0, 0.25, 0.45, 23.0),
		"day": _music_day(),
		"night": _music_night(),
		"battle": _music_battle(),
	})


func _poll_music() -> void:
	if music_ready or music_task == -1 or not WorkerThreadPool.is_task_completed(music_task):
		return
	_finish_music()


func _finish_music() -> void:
	WorkerThreadPool.wait_for_task_completion(music_task)
	music_task = -1
	var r: Dictionary = _music_box[0] if not _music_box.is_empty() else {}
	_music_box.clear()
	_music_result = {}
	for k in ["wind", "water", "rain"]:
		loops[k] = r[k]
	for k in ["day", "night", "battle"]:
		music[k] = r[k]
	music_ready = true
	# headless nie zwalnia AudioStreamPlayback po play() – w grze okna odtwarzamy normalnie
	if DisplayServer.get_name() == "headless":
		return
	for k in ["wind", "water", "rain"]:
		loop_players[k].stream = loops[k]
		loop_players[k].play()
	for k in ["day", "night", "battle"]:
		music_players[k].stream = music[k]
		music_players[k].play()


## Czeka na muzykę (testy i zrzuty).
func wait_ready() -> void:
	if music_task != -1 and not music_ready:
		_finish_music()


# ======================= ODTWARZANIE =======================

## Dźwięk w świecie: głośność zależy od odległości od środka kamery.
func play_at(name: String, pos: Vector3, base_db := -6.0) -> void:
	if not sound_on or not sounds.has(name) or main.rig == null:
		return
	var d: float = Vector2(pos.x, pos.z).distance_to(Vector2(main.rig.position.x, main.rig.position.z))
	var lim: float = maxf(18.0, main.rig.zoom * 1.6)
	if d > lim:
		return
	play(name, base_db - d / lim * 18.0, rng.randf_range(0.92, 1.08))


func play(name: String, db := -6.0, pitch := 1.0) -> void:
	if not sound_on or not sounds.has(name):
		return
	for p in fx_players:
		if not p.playing:
			p.stream = sounds[name]
			p.volume_db = db
			p.pitch_scale = pitch
			p.play()
			return


## Dźwięk pracy z ograniczeniem częstości (np. piła co 1,8 s).
func work_sound(node: Node3D, name: String, every: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(node.get_meta("snd_t", -99.0)) < every:
		return
	node.set_meta("snd_t", now)
	play_at(name, node.position, -9.0)


func raining() -> bool:
	return weather == Weather.RAIN or weather == Weather.STORM


func to_dict() -> Dictionary:
	return {"w": weather, "t": weather_t, "fog_m": fog_morning, "day": last_day, "flash": flash_t, "next_flash": next_flash}


## Przywraca pogodę bez powiadomienia (wczytywanie zapisu).
func from_dict(d: Dictionary) -> void:
	weather = int(d.get("w", Weather.CLEAR))
	weather_t = float(d.get("t", weather_t))
	fog_morning = bool(d.get("fog_m", fog_morning))
	last_day = int(d.get("day", last_day))
	flash_t = float(d.get("flash", 0.0))
	next_flash = float(d.get("next_flash", next_flash))
	if rain:
		rain.emitting = raining() and main.season() != 3


# ======================= POGODA =======================

func set_weather(w: int) -> void:
	weather = w
	if rain:
		rain.emitting = raining() and main.season() != 3
	var msg := {Weather.RAIN: "Zaczyna padać deszcz – pola rosną szybciej, pożary gasną.", Weather.STORM: "Nadciąga burza!", Weather.FOG: "Dolinę spowiła mgła.", Weather.CLEAR: "Rozpogodziło się."}
	main.notify(msg[w], Color(0.70, 0.85, 1.0))


func _pick_weather() -> void:
	var s: int = main.season()
	var roll := rng.randf()
	var w := Weather.CLEAR
	if s == 3:
		w = Weather.FOG if roll < 0.15 else Weather.CLEAR      # zimą pada śnieg (osobno)
	elif roll < 0.22:
		w = Weather.RAIN
	elif roll < 0.30:
		w = Weather.STORM
	elif roll < 0.38:
		w = Weather.FOG
	if w != weather:
		set_weather(w)
	weather_t = rng.randf_range(80.0, 200.0) if w == Weather.CLEAR else rng.randf_range(45.0, 110.0)


## Krok pogody (czas gry) – wołany z main.simulate.
func sim_tick(delta: float) -> void:
	if main.day != last_day:
		last_day = main.day
		fog_morning = rng.randf() < 0.55
	weather_t -= delta
	if weather_t <= 0.0:
		_pick_weather()
	if weather == Weather.STORM:
		next_flash -= delta
		if next_flash <= 0.0:
			next_flash = rng.randf_range(6.0, 16.0)
			flash_t = 0.18
			thunder_t = rng.randf_range(0.4, 1.8)
		if thunder_t > 0.0:
			thunder_t -= delta
			if thunder_t <= 0.0:
				play("thunder", -4.0, rng.randf_range(0.8, 1.1))


## Mgła 0..1: pogoda „mgła” albo mglisty świt.
func fog_amount() -> float:
	var t: float = main.day_time
	var dawn := 0.0
	if fog_morning:
		dawn = 1.0 - smoothstep(0.0, 0.08, absf(t - 0.26))
	return maxf(dawn, 1.0 if weather == Weather.FOG else (0.35 if raining() else 0.0))


## Wygląd i dźwięk co klatkę (po _apply_daylight).
func frame_tick(delta: float) -> void:
	_poll_music()
	if main.in_cave:
		main.env.fog_enabled = false
		_mix(delta, 0.0, 0.0, 0.0)
		return
	var dark := 0.0
	if raining():
		dark = 0.45 if weather == Weather.STORM else 0.3
	main.sun.light_energy *= 1.0 - dark
	main.env.ambient_light_energy *= 1.0 - dark * 0.4
	if flash_t > 0.0:
		flash_t -= delta
		main.env.ambient_light_energy += 2.5
		main.sun.light_energy += 1.5
	var f := fog_amount()
	main.env.fog_enabled = f > 0.02
	if main.env.fog_enabled:
		main.env.fog_light_color = Color(0.80, 0.83, 0.88)
		main.env.fog_density = 0.004 + 0.016 * f
	if rain and main.rig:
		rain.emitting = raining() and main.season() != 3
	# ptaki w dzień, wiosną i latem
	bird_t -= delta
	if bird_t <= 0.0:
		bird_t = rng.randf_range(3.0, 9.0)
		if main.season() < 2 and main.day_time > 0.25 and main.day_time < 0.75 and not raining():
			play("bird", -16.0, rng.randf_range(0.85, 1.25))
	# szum strumienia blisko kamery
	var water := 0.0
	if main.rig:
		var rp: Vector3 = main.rig.position
		if rp.z > 6.0 and rp.z < 70.0:
			var sx: float = main.WorldGen.stream_center(int(rp.z * 10.0)) / 10.0
			water = clampf(1.0 - absf(rp.x - sx) / 14.0, 0.0, 1.0)
	var wind := 0.35 + (0.4 if weather == Weather.STORM else 0.0) + (0.25 if main.season() == 3 else 0.0)
	_mix(delta, wind, water, (1.0 if weather == Weather.STORM else 0.7) if raining() else 0.0)


func _mix(delta: float, wind: float, water: float, rain_v: float) -> void:
	var k := minf(1.0, delta * 1.5)
	_fade(loop_players["wind"], -30.0 + wind * 12.0 if wind > 0.01 else -80.0, k)
	_fade(loop_players["water"], -24.0 + water * 12.0 if water > 0.01 else -80.0, k)
	_fade(loop_players["rain"], -20.0 + rain_v * 10.0 if rain_v > 0.01 else -80.0, k)
	# muzyka: walka, dzień albo noc
	var near: int = 0
	if main.hero and main.combat:
		for e in main.combat.enemies():
			if e.position.distance_to(main.hero.position) < 14.0:
				near += 1
	var fight: bool = near > 0 or main.combat.alarm
	battle = move_toward(battle, 1.0 if fight else 0.0, delta * 0.4)
	var dayness := clampf(sin(TAU * (main.day_time - 0.25)) * 3.0 + 0.5, 0.0, 1.0)
	var base := -18.0
	var on := 1.0 if music_on else 0.0
	_fade(music_players["battle"], _db(on * battle) + base, k)
	_fade(music_players["day"], _db(on * (1.0 - battle) * dayness) + base, k)
	_fade(music_players["night"], _db(on * (1.0 - battle) * (1.0 - dayness)) + base, k)


func _db(v: float) -> float:
	return linear_to_db(maxf(v, 0.0001))


func _fade(p: AudioStreamPlayer, target: float, k: float) -> void:
	p.volume_db = lerpf(p.volume_db, maxf(target, -80.0), k)


func _build_rain() -> void:
	rain = CPUParticles3D.new()
	rain.amount = 900
	rain.lifetime = 1.2
	rain.preprocess = 1.0
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(24, 0.5, 24)
	rain.position = Vector3(0, 10, 0)
	rain.direction = Vector3(0.15, -1, 0.05)
	rain.spread = 2.0
	rain.gravity = Vector3(0, -9.0, 0)
	rain.initial_velocity_min = 7.0
	rain.initial_velocity_max = 9.0
	var drop := BoxMesh.new()
	drop.size = Vector3(0.02, 0.35, 0.02)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.75, 0.82, 0.95, 0.55)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = dm
	rain.mesh = drop
	rain.emitting = false
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if main.rig:
		main.rig.add_child(rain)


# ======================= GENEROWANIE DŹWIĘKÓW =======================

static func _wav(buf: PackedFloat32Array, loop := false, gain := 1.0) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		data.encode_s16(i * 2, clampi(int(buf[i] * gain * 32767.0), -32768, 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = buf.size()
	return w


static func _buf(sec: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(sec * RATE))
	return b


## Nuta szarpana (lutnia) dodana do bufora; zawija się na początek przy pętli.
static func _pluck(b: PackedFloat32Array, start: float, freq: float, dur: float, amp: float, decay := 3.5) -> void:
	var n := b.size()
	var s0 := int(start * RATE)
	var len := int(dur * RATE)
	for i in len:
		var t := float(i) / RATE
		var env := exp(-t * decay) * minf(1.0, t * 400.0)
		var v := sin(TAU * freq * t) * 0.6 + sin(TAU * freq * 2.0 * t) * 0.25 * exp(-t * decay) + sin(TAU * freq * 3.0 * t) * 0.1 * exp(-t * decay * 2.0)
		var idx := (s0 + i) % n
		b[idx] += v * env * amp


## Długi, miękki dźwięk (flet / smyczki).
static func _pad(b: PackedFloat32Array, start: float, freq: float, dur: float, amp: float, vib := 0.0) -> void:
	var n := b.size()
	var s0 := int(start * RATE)
	var len := int(dur * RATE)
	var ph := 0.0
	for i in len:
		var t := float(i) / RATE
		var env := smoothstep(0.0, 0.25 * dur, t) * (1.0 - smoothstep(0.6 * dur, dur, t))
		ph += TAU * freq * (1.0 + sin(t * 30.0) * vib) / RATE
		var v := sin(ph) * 0.7 + sin(ph * 2.0) * 0.15 + sin(ph * 0.5) * 0.1
		var idx := (s0 + i) % n
		b[idx] += v * env * amp


static func _drum(b: PackedFloat32Array, start: float, freq: float, amp: float, noise := 0.3) -> void:
	var n := b.size()
	var s0 := int(start * RATE)
	var r := RandomNumberGenerator.new()
	r.seed = int(start * 1000.0)
	for i in int(0.35 * RATE):
		var t := float(i) / RATE
		var f := freq * (1.0 + exp(-t * 30.0))
		var v := sin(TAU * f * t) * (1.0 - noise) + r.randf_range(-1.0, 1.0) * noise
		b[(s0 + i) % n] += v * exp(-t * 11.0) * amp


static func _hz(semi: int) -> float:
	return 293.66 * pow(2.0, semi / 12.0)    # 0 = D4


static func _norm(b: PackedFloat32Array, peak := 0.8) -> void:
	var m := 0.0001
	for v in b:
		m = maxf(m, absf(v))
	for i in b.size():
		b[i] = b[i] / m * peak


static func _music_day() -> AudioStreamWAV:
	# lutnia + flet, D-dur, 100 BPM, 8 taktów
	var beat := 0.6
	var b := _buf(32 * beat)
	var chords := [[0, 4, 7], [5, 9, 12], [7, 11, 14], [0, 4, 7], [-3, 0, 4], [5, 9, 12], [7, 11, 14], [0, 4, 7]]
	var r := RandomNumberGenerator.new()
	r.seed = 17
	var scale := [0, 2, 4, 7, 9, 12, 14]
	for bar in 8:
		var ch: Array = chords[bar]
		_pluck(b, bar * 4 * beat, _hz(ch[0] - 12), 2.4, 0.5, 1.8)
		for e in 8:
			var note: int = ch[[0, 1, 2, 1, 0, 2, 1, 2][e]]
			_pluck(b, (bar * 4 + e * 0.5) * beat, _hz(note), 0.9, 0.28, 4.5)
		if bar % 2 == 0 or r.randf() < 0.5:
			for q in 4:
				if r.randf() < 0.65:
					var mn: int = scale[r.randi_range(0, scale.size() - 1)] + 12
					_pad(b, (bar * 4 + q) * beat, _hz(mn), beat * (1.8 if q % 2 == 0 else 0.9), 0.16, 0.004)
	_norm(b)
	return _wav(b, true)


static func _music_night() -> AudioStreamWAV:
	# miękkie akordy (h-moll / G / D / A), wolno
	var b := _buf(20.0)
	var chords := [[-3, 2, 5], [-7, -3, 2], [-12, -5, 0], [-5, -1, 2]]
	for c in 4:
		for nt in chords[c]:
			_pad(b, c * 5.0, _hz(nt), 6.0, 0.22, 0.002)
		_pluck(b, c * 5.0 + 2.5, _hz(chords[c][2] + 12), 3.0, 0.12, 1.2)
	_norm(b, 0.6)
	return _wav(b, true)


static func _music_battle() -> AudioStreamWAV:
	# bębny 120 BPM + niski bas d–a
	var beat := 0.5
	var b := _buf(16 * beat)
	for i in 16:
		_drum(b, i * beat, 70.0 if i % 2 == 0 else 110.0, 0.9 if i % 4 == 0 else 0.6, 0.15 if i % 2 == 0 else 0.5)
		if i % 4 == 3:
			_drum(b, (i + 0.5) * beat, 90.0, 0.4, 0.4)
	for bar in 4:
		_pad(b, bar * 4 * beat, _hz(-24 if bar % 2 == 0 else -17), 4 * beat, 0.35)
		_pad(b, bar * 4 * beat, _hz(-12 if bar % 2 == 0 else -5), 4 * beat, 0.18)
	_norm(b)
	return _wav(b, true)


## Szum filtrowany: smooth = wygładzenie (wiatr = mocne), mod = szybkość falowania głośności.
static func _noise_loop(sec: float, smooth: float, amp: float, mod: float) -> AudioStreamWAV:
	var b := _buf(sec)
	var r := RandomNumberGenerator.new()
	r.seed = int(mod * 100.0)
	var y := 0.0
	var n := b.size()
	for i in n:
		y = y * smooth + r.randf_range(-1.0, 1.0) * (1.0 - smooth)
		var t := float(i) / n
		var m := 0.7 + 0.3 * sin(TAU * t * maxf(1.0, round(mod * sec / 4.0)))
		b[i] = y * m
	# płynne złączenie końca z początkiem
	var fade := int(0.05 * RATE)
	for i in fade:
		var a := float(i) / fade
		b[i] = b[i] * a + b[n - fade + i] * (1.0 - a)
	_norm(b, amp)
	return _wav(b, true)


func _chop() -> AudioStreamWAV:
	var b := _buf(0.25)
	_drum(b, 0.0, 420.0, 0.8, 0.55)
	_drum(b, 0.0, 160.0, 0.5, 0.2)
	_norm(b, 0.8)
	return _wav(b)


func _saw() -> AudioStreamWAV:
	var b := _buf(1.2)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in b.size():
		var t := float(i) / RATE
		var stroke := absf(sin(t * PI * 2.5))
		b[i] = (r.randf_range(-1, 1) * 0.6 + sin(TAU * 900.0 * t) * 0.2) * stroke * (1.0 - t / 1.2)
	_norm(b, 0.5)
	return _wav(b)


func _hit() -> AudioStreamWAV:
	var b := _buf(0.3)
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in b.size():
		var t := float(i) / RATE
		b[i] = (sin(TAU * 1800.0 * t) * 0.4 + sin(TAU * 2650.0 * t) * 0.3 + r.randf_range(-1, 1) * 0.5 * exp(-t * 60.0)) * exp(-t * 14.0)
	_norm(b, 0.7)
	return _wav(b)


func _bird() -> AudioStreamWAV:
	var b := _buf(0.7)
	for c in 3:
		var s0 := int((c * 0.2) * RATE)
		for i in int(0.12 * RATE):
			var t := float(i) / RATE
			var f := 3200.0 + sin(t * 90.0) * 600.0 + t * 4000.0
			b[s0 + i] += sin(TAU * f * t) * sin(PI * t / 0.12) * 0.5
	_norm(b, 0.5)
	return _wav(b)


func _thunder() -> AudioStreamWAV:
	var b := _buf(3.0)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var y := 0.0
	for i in b.size():
		var t := float(i) / RATE
		y = y * 0.97 + r.randf_range(-1, 1) * 0.03
		b[i] = y * (exp(-t * 1.3) * (0.6 + 0.4 * sin(t * 13.0)))
	_norm(b, 0.9)
	return _wav(b)


func _step() -> AudioStreamWAV:
	var b := _buf(0.12)
	_drum(b, 0.0, 120.0, 0.5, 0.7)
	_norm(b, 0.35)
	return _wav(b)
