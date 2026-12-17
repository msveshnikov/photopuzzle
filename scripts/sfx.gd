extends Node
## Autoload "Sfx": one-shot sounds and music. Tile clacks, chimes and jingles are synthesized by
## tools/make_audio.py; the UI clicks are Kenney CC0 (assets/CREDITS.md).
## Music: assets/music/menu_*.ogg|mp3 and game_*.ogg|mp3, discovered at start-up, crossfaded.

const ONE_SHOTS := ["click", "hover", "back", "toggle", "error", "confirm", "undo", "unlock", "tick",
	"slide", "slide2", "slide3", "bump", "lift", "drop", "shuffle", "solve", "star", "record", "whoosh", "peek",
	"sparkle"]

var _streams := {}
var _merge: Array[AudioStream] = []
var _pool: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _kind := "menu"
var _tracks := {"menu": [], "game": []}
var _order: Array = []
var _fade: Tween
var _unlocked := false
var _last_play := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in ONE_SHOTS:
		var s: AudioStream = load("res://assets/audio/%s.ogg" % n)
		if s:
			_streams[n] = s
	for i in range(1, 13):
		_merge.append(load("res://assets/audio/home_%02d.ogg" % i))
	for i in 16:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	add_child(_music)
	add_child(_music_b)
	for p in [_music, _music_b]:
		p.finished.connect(_on_music_finished.bind(p))
	_scan_music()
	apply_volume()
	if not OS.has_feature("web"):
		start_music()


func _scan_music() -> void:
	var d := DirAccess.open("res://assets/music")
	if d == null:
		return
	for f in d.get_files():
		var name := f.trim_suffix(".import").trim_suffix(".remap")
		if not (name.ends_with(".ogg") or name.ends_with(".mp3")):
			continue
		var path := "res://assets/music/" + name
		if name.begins_with("menu") and not _tracks["menu"].has(path):
			_tracks["menu"].append(path)
		elif name.begins_with("game") and not _tracks["game"].has(path):
			_tracks["game"].append(path)
	if _tracks["menu"].is_empty():
		_tracks["menu"] = _tracks["game"].duplicate()
	if _tracks["game"].is_empty():
		_tracks["game"] = _tracks["menu"].duplicate()


## Web browsers only allow audio after the first user gesture.
func _input(event: InputEvent) -> void:
	if not _unlocked and (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey):
		_unlocked = true
		start_music()


func start_music() -> void:
	if (Game.testing() and not Game.flag("trailer")) or Game.flag("mute"):
		return
	if not _music.playing and not _music_b.playing:
		_start_track(_music, _next_track(), 0.0)


func apply_volume() -> void:
	if _fade == null or not _fade.is_running():
		for p in [_music, _music_b]:
			if p.playing:
				p.volume_db = _music_db()
	_music.stream_paused = Game.music_volume <= 0.01
	_music_b.stream_paused = Game.music_volume <= 0.01


func _music_db() -> float:
	return linear_to_db(maxf(Game.music_volume, 0.0001) * 0.7)


func _next_track() -> String:
	var list: Array = _tracks[_kind]
	if list.is_empty():
		return ""
	if _order.is_empty():
		_order = list.duplicate()
		_order.shuffle()
	return _order.pop_back()


## "menu" or "game": crossfade to that kind of music.
func music(kind: String) -> void:
	if kind == _kind and (_music.playing or _music_b.playing):
		return
	_kind = kind
	_order.clear()
	if (Game.testing() and not Game.flag("trailer")) or Game.flag("mute") or (OS.has_feature("web") and not _unlocked):
		return
	var old := _music if _music.playing else _music_b
	var new := _music_b if old == _music else _music
	_start_track(new, _next_track(), 1.8, old)


func _start_track(p: AudioStreamPlayer, path: String, fade: float, old: AudioStreamPlayer = null) -> void:
	if path == "":
		return
	var st: AudioStream = load(path)
	if st == null:
		return
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = false
	elif st is AudioStreamMP3:
		(st as AudioStreamMP3).loop = false
	p.stream = st
	p.volume_db = -40.0 if fade > 0.0 else _music_db()
	p.play()
	if fade > 0.0:
		if _fade:
			_fade.kill()
		_fade = create_tween().set_parallel(true)
		_fade.tween_property(p, "volume_db", _music_db(), fade)
		if old and old.playing:
			_fade.tween_property(old, "volume_db", -40.0, fade)
			_fade.chain().tween_callback(old.stop)


func _on_music_finished(p: AudioStreamPlayer) -> void:
	_start_track(p, _next_track(), 0.0)


func _player() -> AudioStreamPlayer:
	for p in _pool:
		if not p.playing:
			return p
	return null


func play(name: String, volume := 1.0, pitch := 1.0, jitter := 0.04) -> void:
	var s: AudioStream = _streams.get(name)
	if s == null or Game.sfx_volume <= 0.01:
		return
	# the same sound twice in one frame would only be louder
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(name, -100)) < 30:
		return
	_last_play[name] = now
	var p := _player()
	if p == null:
		return
	p.stream = s
	p.volume_db = linear_to_db(volume * Game.sfx_volume)
	p.pitch_scale = pitch * randf_range(1.0 - jitter, 1.0 + jitter)
	p.play()


## Chime of a tile arriving at its home cell; `step` climbs the scale as more tiles are in place.
func home(step: int, volume := 0.55) -> void:
	if Game.sfx_volume <= 0.01 or _merge.is_empty():
		return
	var i := clampi(step, 0, _merge.size() - 1)
	var key := "m%d" % i
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(key, -100)) < 30:
		return
	_last_play[key] = now
	var p := _player()
	if p == null:
		return
	p.stream = _merge[i]
	p.volume_db = linear_to_db(volume * Game.sfx_volume)
	p.pitch_scale = 1.0
	p.play()
