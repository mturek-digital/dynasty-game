extends Node
## Proste dźwięki generowane w kodzie (bez plików): dzwonek gońca, fanfara awansu, bęben wojny, stuk budowy.

var players: Array = []
var streams := {}
var enabled := true


func _ready() -> void:
	streams["bell"] = _tones([[880.0, 0.0, 0.9], [1320.0, 0.0, 0.6]], 1.2, 3.5)
	streams["fanfare"] = _tones([[523.0, 0.0, 0.25], [659.0, 0.22, 0.25], [784.0, 0.44, 0.25], [1046.0, 0.66, 0.7]], 1.5, 2.0)
	streams["drum"] = _noise_hits([0.0, 0.35, 0.7, 0.85], 1.2)
	streams["click"] = _tones([[660.0, 0.0, 0.06]], 0.1, 30.0)
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		players.append(p)


## Fale sinus z wygasaniem: [częstotliwość, start, długość].
func _tones(notes: Array, total: float, decay: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(total * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var v := 0.0
		for nt in notes:
			var st: float = nt[1]
			var ln: float = nt[2]
			if t >= st and t < st + ln + 0.4:
				var lt := t - st
				v += sin(TAU * nt[0] * lt) * exp(-lt * decay) * 0.35
				v += sin(TAU * nt[0] * 2.0 * lt) * exp(-lt * decay * 1.5) * 0.1
		var s := clampi(int(v * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, s)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w


func _noise_hits(times: Array, total: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(total * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for i in n:
		var t := float(i) / rate
		var v := 0.0
		for st in times:
			var lt: float = t - st
			if lt >= 0.0 and lt < 0.3:
				v += (sin(TAU * 70.0 * lt) * 0.6 + r.randf_range(-0.3, 0.3)) * exp(-lt * 14.0)
		data.encode_s16(i * 2, clampi(int(v * 26000.0), -32768, 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w


func play(name: String) -> void:
	if not enabled or not streams.has(name):
		return
	for p in players:
		if not p.playing:
			p.stream = streams[name]
			p.play()
			return
