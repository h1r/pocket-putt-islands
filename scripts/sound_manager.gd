class_name SoundManager
extends Node
## Lightweight multi-voice SFX manager using crisp synthesized toy WAVs.

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_idx: int = 0
var muted: bool = false


func _ready() -> void:
	var names := [
		"putt", "boing", "star", "pin_hit", "splash",
		"boost", "win_fanfare", "magic_rescue", "click"
	]
	for n in names:
		var path := "res://assets/audio/%s.wav" % n
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)


func play(sfx_name: String, volume_db: float = -3.0, pitch_jitter: float = 0.06) -> void:
	if muted or not _streams.has(sfx_name):
		return
	var p := _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	p.stream = _streams[sfx_name]
	p.volume_db = volume_db
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	p.play()
