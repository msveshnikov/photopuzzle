class_name Photos
extends RefCounted
## The picture catalogue (albums, captions EN / RU) and loading. The jpgs are exported as is
## (tools/make_photos.py writes "keep" import files) and decoded on demand, with a small cache.

const ALBUMS := ["nature", "travel", "animals", "bloom"]

## key, album, English caption, Russian caption
const LIST := [
	["forest", "nature", "Forest Path", "Лесная тропа"],
	["clouds", "nature", "Sea of Clouds", "Море облаков"],
	["milkyway", "nature", "Milky Way", "Млечный Путь"],
	["aurora", "nature", "Northern Lights", "Северное сияние"],
	["lake", "nature", "Misty Lake", "Туманное озеро"],
	["pines", "nature", "Pine Valley", "Сосновая долина"],
	["ridge", "nature", "Mountain Ridge", "Горный хребет"],
	["fjord", "nature", "Fjord at Sunset", "Фьорд на закате"],
	["river", "nature", "Winding River", "Извилистая река"],
	["autumn", "nature", "Autumn Leaves", "Осенние листья"],
	["spruce", "nature", "Spruce Cones", "Еловые шишки"],
	["dunes", "nature", "Sunset Waves", "Закатные волны"],
	["paris", "travel", "Eiffel Tower", "Эйфелева башня"],
	["goldengate", "travel", "Golden Gate", "Золотые Ворота"],
	["lagoon", "travel", "Turquoise Lagoon", "Бирюзовая лагуна"],
	["cinque", "travel", "Cinque Terre", "Чинкве-Терре"],
	["nyc", "travel", "New York", "Нью-Йорк"],
	["beach", "travel", "Sunny Beach", "Солнечный пляж"],
	["mumbai", "travel", "Gateway of India", "Ворота Индии"],
	["milan", "travel", "Galleria, Milan", "Галерея, Милан"],
	["palms", "travel", "Tropical Palms", "Тропические пальмы"],
	["tubingen", "travel", "Riverside Town", "Городок у реки"],
	["timber", "travel", "Timber Houses", "Фахверковые дома"],
	["villas", "travel", "Old Villas", "Старые виллы"],
	["belltower", "travel", "Bell Tower", "Колокольня"],
	["skyline", "travel", "City Heights", "Город с высоты"],
	["london", "travel", "London Evening", "Вечерний Лондон"],
	["dogs", "animals", "Best Friends", "Лучшие друзья"],
	["lorikeet", "animals", "Rainbow Lorikeet", "Радужный лорикет"],
	["impala", "animals", "Impalas", "Импалы"],
	["bee", "animals", "Bee & Sunflower", "Пчела и подсолнух"],
	["butterfly", "animals", "Little Butterfly", "Бабочка"],
	["jellyfish", "animals", "Jellyfish", "Медузы"],
	["lizard", "animals", "Green Lizard", "Зелёная ящерица"],
	["parrot", "animals", "King Parrot", "Королевский попугай"],
	["walrus", "animals", "Walruses", "Моржи"],
	["beefly", "animals", "Bee Fly", "Муха-жужжало"],
	["beetle", "animals", "Shiny Beetle", "Блестящий жук"],
	["rose", "bloom", "Pink Rose", "Розовая роза"],
	["lotus", "bloom", "Water Lily", "Кувшинка"],
	["coffee", "bloom", "Coffee Time", "Время кофе"],
	["asters", "bloom", "Alpine Asters", "Альпийские астры"],
	["orchid", "bloom", "Orchid", "Орхидея"],
	["candle", "bloom", "Candle & Book", "Свеча и книга"],
	["orchids", "bloom", "Wild Orchids", "Дикие орхидеи"],
	["colors", "bloom", "Liquid Colours", "Жидкие краски"],
]

static var _index := {}
static var _full := {}
static var _full_order: Array = []
static var _thumbs := {}
static var _blur := {}
static var _avg := {}


static func _ensure_index() -> void:
	if not _index.is_empty():
		return
	for i in LIST.size():
		_index[LIST[i][0]] = i


static func all() -> Array:
	var out := []
	for e in LIST:
		out.append(e[0])
	return out


static func in_album(album: String) -> Array:
	var out := []
	for e in LIST:
		if e[1] == album:
			out.append(e[0])
	return out


static func has(key: String) -> bool:
	_ensure_index()
	return _index.has(key)


static func album_of(key: String) -> String:
	_ensure_index()
	return LIST[_index.get(key, 0)][1]


static func title(key: String) -> String:
	_ensure_index()
	var e: Array = LIST[_index.get(key, 0)]
	return e[3] if Game.lang == "ru" else e[2]


static func _load_image(path: String) -> Image:
	var bytes := FileAccess.get_file_as_bytes(path)
	var img := Image.new()
	if bytes.is_empty() or img.load_jpg_from_buffer(bytes) != OK:
		img = Image.create(8, 8, false, Image.FORMAT_RGB8)
		img.fill(Color(0.3, 0.3, 0.35))
	return img


## The full 1024 px picture with mipmaps (kept for the last few pictures).
static func texture(key: String) -> Texture2D:
	if _full.has(key):
		_full_order.erase(key)
		_full_order.append(key)
		return _full[key]
	var img := _load_image("res://assets/photos/%s.jpg" % key)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_full[key] = tex
	_full_order.append(key)
	while _full_order.size() > 4:
		_full.erase(_full_order.pop_front())
	return tex


static func thumb_image(key: String) -> Image:
	return _load_image("res://assets/photos/thumbs/%s.jpg" % key)


static func thumb(key: String) -> Texture2D:
	if _thumbs.has(key):
		return _thumbs[key]
	var img := thumb_image(key)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_thumbs[key] = tex
	return tex


## A very soft, blurred version for the background.
static func blurred(key: String) -> Texture2D:
	if _blur.has(key):
		return _blur[key]
	var img := thumb_image(key)
	img.resize(12, 12, Image.INTERPOLATE_BILINEAR)
	img.resize(96, 96, Image.INTERPOLATE_CUBIC)
	var tex := ImageTexture.create_from_image(img)
	_blur[key] = tex
	return tex


## Average colour, brightened, used to tint the UI and the board for each picture.
static func accent(key: String) -> Color:
	if _avg.has(key):
		return _avg[key]
	var img := thumb_image(key)
	img.resize(4, 4, Image.INTERPOLATE_BILINEAR)
	var best := Color(0.5, 0.5, 0.5)
	var best_s := -1.0
	for y in 4:
		for x in 4:
			var c := img.get_pixel(x, y)
			var s := c.s * (0.4 + c.v)
			if s > best_s:
				best_s = s
				best = c
	var out := Color.from_hsv(best.h, clampf(best.s * 1.1, 0.25, 0.75), clampf(best.v * 1.3, 0.75, 1.0))
	_avg[key] = out
	return out
