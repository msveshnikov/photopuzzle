extends Node
## Autoload "Game": settings, progress per picture and board size, the saved game, statistics and all UI strings.

const SAVE_PATH := "user://save.json"
const SIZES := [3, 4, 5, 6]

var lang := "en"
var sfx_volume := 0.9
var music_volume := 0.6
var vibration := true
var numbers := false        # small numbers on the tiles
var ghost := true           # faint picture on the empty tray

var last_size := 4
var last_album := "nature"
var progress := {}          # picture key -> {"3": {"stars", "moves", "time"}, ...}
var daily := {}             # "YYYYMMDD" -> {"stars", "moves", "time"}
var current := {}           # saved game: key, n, puzzle snapshot, time, dist, daily, date
var stats := {"started": 0, "solved": 0, "moves": 0, "time": 0.0}
var seen_tutorial := false

var _flags := {}
var _args := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			_flags[kv[0]] = true
			if kv.size() > 1:
				_args[kv[0]] = kv[1]
	var loc := OS.get_locale_language()
	lang = "ru" if loc in ["ru", "uk", "be", "kk"] else "en"
	if not flag("autotest") and not flag("store") and not flag("trailer") and not flag("card") and not flag("icon"):
		load_save()
	if _args.has("lang"):
		lang = _args["lang"]


func flag(name: String) -> bool:
	return _flags.has(name)


func arg(name: String, def := "") -> String:
	return _args.get(name, def)


func testing() -> bool:
	return flag("autotest") or flag("store") or flag("trailer") or flag("card") or flag("icon") or flag("menushot")


# ------------------------------------------------------------------ persistence

func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(d) != TYPE_DICTIONARY:
		return
	lang = d.get("lang", lang)
	sfx_volume = float(d.get("sfx", sfx_volume))
	music_volume = float(d.get("music", music_volume))
	vibration = bool(d.get("vibration", vibration))
	numbers = bool(d.get("numbers", numbers))
	ghost = bool(d.get("ghost", ghost))
	last_size = clampi(int(d.get("last_size", 4)), 3, 6)
	last_album = str(d.get("last_album", "nature"))
	if not last_album in Photos.ALBUMS:
		last_album = "nature"
	progress = d.get("progress", {})
	daily = d.get("daily", {})
	current = d.get("current", {})
	var s: Dictionary = d.get("stats", {})
	for k in s:
		stats[k] = s[k]
	seen_tutorial = bool(d.get("seen_tutorial", false))


func save() -> void:
	if testing():
		return
	var d := {"lang": lang, "sfx": sfx_volume, "music": music_volume, "vibration": vibration, "numbers": numbers,
		"ghost": ghost, "last_size": last_size, "last_album": last_album, "progress": progress, "daily": daily,
		"current": current, "stats": stats, "seen_tutorial": seen_tutorial}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))


func record(key: String, n: int) -> Dictionary:
	var p: Dictionary = progress.get(key, {})
	return p.get(str(n), {})


func stars(key: String, n: int) -> int:
	return int(record(key, n).get("stars", 0))


## Best stars of a picture over every size.
func best_stars(key: String) -> int:
	var p: Dictionary = progress.get(key, {})
	var b := 0
	for k in p:
		b = maxi(b, int(p[k].get("stars", 0)))
	return b


func solved_count(album := "") -> int:
	var k := 0
	for key in (Photos.in_album(album) if album != "" else Photos.all()):
		if progress.has(key):
			k += 1
	return k


func total_stars() -> int:
	var s := 0
	for key in progress:
		for n in progress[key]:
			s += int(progress[key][n].get("stars", 0))
	return s


## Books a solved picture. Returns {"new_best": bool, "first": bool}.
func book_solve(key: String, n: int, moves: int, time: float, st: int, is_daily: bool) -> Dictionary:
	var first := not progress.has(key)
	var p: Dictionary = progress.get(key, {})
	var old: Dictionary = p.get(str(n), {})
	var better := old.is_empty() or moves < int(old.get("moves", 1 << 30))
	var rec := {"stars": maxi(st, int(old.get("stars", 0))),
		"moves": mini(moves, int(old.get("moves", moves))),
		"time": minf(time, float(old.get("time", time)))}
	p[str(n)] = rec
	progress[key] = p
	if is_daily:
		var d: Dictionary = daily.get(today(), {})
		if d.is_empty() or moves < int(d.get("moves", 1 << 30)):
			daily[today()] = {"stars": st, "moves": moves, "time": time}
	stats["solved"] = int(stats.get("solved", 0)) + 1
	save()
	return {"new_best": better and not old.is_empty(), "first": first}


func today() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d%02d%02d" % [d.year, d.month, d.day]


func daily_key() -> String:
	var all := Photos.all()
	var h := int(today()) * 2654435761 % 1000003
	return all[h % all.size()]


func daily_seed() -> int:
	return int(today()) * 7919 + 15


func daily_done() -> bool:
	return daily.has(today())


## Next picture to suggest: the first one not solved at this size, else a random one.
func next_key(after := "", n := 4) -> String:
	var all := Photos.all()
	var start := all.find(after) + 1 if after != "" else 0
	for i in all.size():
		var k: String = all[(start + i) % all.size()]
		if stars(k, n) == 0 and k != after:
			return k
	var pick: String = all[randi() % all.size()]
	return pick if pick != after else all[(all.find(pick) + 1) % all.size()]


func vibrate(ms: int) -> void:
	if vibration and OS.get_name() == "Android":
		Input.vibrate_handheld(ms)


# ------------------------------------------------------------------ strings

const STR := {
	"title_a": ["PHOTO", "ФОТО"],
	"title_b": ["PUZZLE", "ПАЗЛ"],
	"play": ["Play", "Играть"],
	"continue": ["Continue", "Продолжить"],
	"gallery": ["Gallery", "Галерея"],
	"daily": ["Daily puzzle", "Пазл дня"],
	"daily_short": ["Daily", "Дня"],
	"daily_done": ["Solved today ✓", "Решён сегодня ✓"],
	"daily_desc": ["Same picture for everyone today", "Одна картинка для всех сегодня"],
	"moves": ["MOVES", "ХОДЫ"],
	"time": ["TIME", "ВРЕМЯ"],
	"in_place": ["%d / %d in place", "на месте %d из %d"],
	"size": ["Board size", "Размер поля"],
	"size_name_3": ["Easy", "Легко"],
	"size_name_4": ["Classic", "Классика"],
	"size_name_5": ["Hard", "Сложно"],
	"size_name_6": ["Expert", "Эксперт"],
	"album_nature": ["Nature", "Природа"],
	"album_travel": ["Travel", "Путешествия"],
	"album_animals": ["Animals", "Животные"],
	"album_bloom": ["Flowers & Cozy", "Цветы и уют"],
	"settings": ["Settings", "Настройки"],
	"stats": ["Statistics", "Статистика"],
	"sound": ["Sounds", "Звуки"],
	"music": ["Music", "Музыка"],
	"vibration": ["Vibration", "Вибрация"],
	"numbers": ["Numbers on tiles", "Номера на плитках"],
	"ghost": ["Picture hint on the board", "Подсказка-картинка на поле"],
	"language": ["Language", "Язык"],
	"on": ["On", "Вкл"],
	"off": ["Off", "Выкл"],
	"menu": ["Menu", "Меню"],
	"resume": ["Resume", "Продолжить"],
	"new_shuffle": ["Shuffle again", "Перемешать заново"],
	"restart_q": ["Shuffle the picture again?\nYour progress on it will be lost.", "Перемешать картинку заново?\nТекущий прогресс пропадёт."],
	"yes": ["Yes", "Да"],
	"no": ["No", "Нет"],
	"solved": ["Solved!", "Собрано!"],
	"perfect": ["Perfect!", "Идеально!"],
	"great": ["Great job!", "Отлично!"],
	"new_best": ["New best!", "Новый рекорд!"],
	"next": ["Next picture", "Следующая"],
	"again": ["Play again", "Ещё раз"],
	"to_gallery": ["Gallery", "Галерея"],
	"best_moves": ["Best: %d moves · %s", "Рекорд: %d ходов · %s"],
	"stars_par": ["★★★ in %d moves or fewer", "★★★ — не больше %d ходов"],
	"tap_tile": ["Tap a tile next to the gap — or any tile in its row or column", "Нажмите на плитку рядом с пустой клеткой — или любую в её ряду"],
	"tap_tile_pc": ["Click tiles or use the arrow keys · hold the eye to peek", "Нажимайте на плитки или стрелки · глаз — подсмотреть"],
	"peek": ["Peek", "Подсмотреть"],
	"started": ["Puzzles started", "Начато пазлов"],
	"solved_n": ["Puzzles solved", "Собрано пазлов"],
	"moves_total": ["Tiles moved", "Передвинуто плиток"],
	"playtime": ["Time played", "Время в игре"],
	"stars_total": ["Stars", "Звёзды"],
	"pictures": ["Pictures collected", "Собрано картинок"],
	"albums": ["Albums", "Альбомы"],
	"photos_credit": ["Photos: Unsplash", "Фото: Unsplash"],
	"credits": ["Made by MaxSoft · Godot Engine", "MaxSoft · Godot Engine"],
	"choose": ["Choose a picture", "Выберите картинку"],
	"shuffling": ["Shuffling…", "Перемешиваем…"],
	"last_tile": ["One more!", "Ещё чуть-чуть!"],
	"half": ["Halfway there!", "Половина пути!"],
}


func t(key: String) -> String:
	var v = STR.get(key)
	if v == null:
		return key
	return v[1] if lang == "ru" else v[0]


func size_label(n: int) -> String:
	return "%d×%d" % [n, n]


func format_time(sec: float) -> String:
	var s := int(sec)
	if s >= 3600:
		return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]
	return "%d:%02d" % [s / 60, s % 60]
