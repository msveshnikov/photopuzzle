extends Node
## Scripted runs that drive the real game and save screenshots (renders/game/*.png, log in renders/autotest.log).
##   godot --path . -- --autotest              unit tests, then menu, a game, peek, solve, gallery, panels
##   godot --path . -- --store --lang=en|ru    store screenshots (renders/store/<lang>_*.png)
##   godot --path . -- --card --w=1650 --h=929 portal card / feature picture (renders/card_WxH.png)
##   godot --path . --resolution 1024x1024 -- --icon     app icon render (renders/icon_raw.png)
##   godot --path . --fixed-fps 30 --write-movie renders/trailer/raw.avi -- --trailer   trailer, quits itself

var main: Node
var _log: Array[String] = []
var _dir := "res://renders/game/"
var _errors := 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://renders/game"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://renders/store"))
	_run.call_deferred()


func _run() -> void:
	if Game.flag("icon"):
		await _icon()
	elif Game.flag("card"):
		await _card()
	elif Game.flag("store"):
		await _store()
	elif Game.flag("trailer"):
		await _trailer()
	elif Game.flag("menushot"):
		main.go_menu()
		await wait(3.0)
		await shot("menu_%dx%d" % [get_window().size.x, get_window().size.y])
	else:
		await _autotest()
	var f := FileAccess.open("res://renders/autotest.log", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(_log) + "\n")
	print("\n".join(_log))
	get_tree().quit(1 if _errors > 0 else 0)


func log_line(s: String) -> void:
	_log.append(s)


func check(ok: bool, what: String) -> void:
	log_line(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_errors += 1


func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func shot(name: String, dir := "") -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := (dir if dir != "" else _dir) + name + ".png"
	img.save_png(ProjectSettings.globalize_path(path))
	log_line("shot " + path)


## Sets a position: `cells` row-major home ids (hole = n*n-1) and redraws the board.
func set_cells(cells: Array) -> void:
	var p: Puzzle = main.puzzle
	for i in cells.size():
		p.cells[i] = cells[i]
	main.board.place_all(p)
	main._update_hud()


## Solves the current puzzle from a position near the end: puts it one move from solved.
func near_solved(extra := 1) -> void:
	var p: Puzzle = main.puzzle
	for i in p.n * p.n:
		p.cells[i] = i
	var path := []
	var prev := -1
	for k in extra:
		var h := p.hole()
		var opts := []
		for d in [Vector2i(-1, 0), Vector2i(0, -1)]:
			var c: Vector2i = p.cell(h) + d
			if c.x >= 0 and c.y >= 0 and p.index(c) != prev:
				opts.append(p.index(c))
		var pick: int = opts[k % opts.size()]
		prev = h
		p.slide(pick)
		path.append(h)
	p.moves = 37
	main.board.place_all(p)
	main._update_hud()


## Plays the remaining slides of a near_solved() position.
func finish_solve() -> void:
	var p: Puzzle = main.puzzle
	# greedy: slide the tile whose home is the hole's cell, step by step, works for near_solved(1..2)
	for _i in 6:
		if p.is_solved():
			return
		var h := p.hole()
		var best := -1
		for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
			var c: Vector2i = p.cell(h) + d
			if c.x < 0 or c.y < 0 or c.x >= p.n or c.y >= p.n:
				continue
			var i := p.index(c)
			if p.cells[i] == h:
				best = i
		if best < 0:
			return
		main.tap(best)
		await wait(0.35)


func _unit_tests() -> void:
	var p := Puzzle.new(4, 7)
	check(p.is_solved() and p.is_solvable(), "fresh 4x4 is solved and solvable")
	for size in [3, 4, 5, 6]:
		var ok := true
		for s in 20:
			var q := Puzzle.new(size, 100 + s)
			q.shuffle()
			if not q.is_solvable() or q.is_solved():
				ok = false
		check(ok, "shuffle %dx%d gives solvable unsolved positions" % [size, size])
	# a known unsolvable 15 (14 and 15 swapped)
	p = Puzzle.new(4)
	p.cells[13] = 14
	p.cells[14] = 13
	check(not p.is_solvable(), "14-15 swap is unsolvable")
	# slide a whole row: hole at the end of the last row, tap the first cell of that row
	p = Puzzle.new(4)
	var mv := p.slide(12)
	check(mv.size() == 3 and p.hole() == 12 and p.cells[15] == 14 and p.cells[13] == 12, "row slide moves 3 tiles")
	check(p.moves == 3, "row slide counts 3 moves")
	check(not p.can_slide(1) and not p.can_slide(5) and p.can_slide(0), "only tiles in line with the hole slide")
	p.slide(15)
	check(p.is_solved(), "sliding back solves")
	# keyboard direction: Left moves the tile right of the hole
	p = Puzzle.new(3)
	p.slide(6)  # hole to 6
	var c := p.cell_for_dir(Vector2i(-1, 0))
	check(c == 7, "arrow left picks the tile right of the hole")
	var snap := Puzzle.from_snapshot(JSON.parse_string(JSON.stringify(p.snapshot())))
	check(snap.cells == p.cells and snap.moves == p.moves, "snapshot round trip")
	check(Puzzle.stars_for(4, 40, 10) == 3 and Puzzle.stars_for(4, 40, 100000) == 1, "stars")
	check(Photos.all().size() >= 40, "%d pictures" % Photos.all().size())
	var tex := Photos.texture(Photos.all()[0])
	check(tex != null and tex.get_width() == 1024, "photo loads at 1024")


func _autotest() -> void:
	_unit_tests()
	main.go_menu()
	await wait(3.2)
	await shot("01_menu")
	await wait(3.0)
	await shot("02_menu_demo")
	main.start_game("lorikeet", 4, false, true)
	await wait(0.5)
	await shot("03_intro")
	await wait(3.0)
	await shot("04_shuffled")
	check(main.state == main.State.PLAYING, "playing after shuffle")
	# tap a few legal tiles
	for i in 8:
		var h: int = main.puzzle.hole()
		var c: Vector2i = main.puzzle.cell(h)
		var t: int = main.puzzle.index(Vector2i((c.x + 1) % 4 if c.x < 3 else c.x - 1, c.y))
		main.tap(t)
		await wait(0.12 if i < 7 else 0.07)
	await shot("05_sliding")
	check(main.puzzle.moves >= 8, "moves counted (%d)" % main.puzzle.moves)
	# tap by screen position on the board centre
	await wait(0.4)
	Game.numbers = true
	main.board.set_numbers(true)
	await wait(0.3)
	await shot("06_numbers")
	main.board.set_peek(true)
	await wait(0.4)
	await shot("07_peek")
	main.board.set_peek(false)
	Game.numbers = false
	main.board.set_numbers(false)
	# solve
	near_solved(2)
	await wait(0.3)
	await finish_solve()
	await wait(0.9)
	await shot("08_solving")
	await wait(2.6)
	await shot("09_solved")
	check(main.state == main.State.SOLVED and main.hud.sheet_open(), "solved sheet shown")
	check(Game.stars("lorikeet", 4) > 0, "progress booked")
	main.hud.show_gallery("animals")
	await wait(0.8)
	await shot("10_gallery")
	main.hud.close_modal()
	main.start_game("cinque", 6, false, true)
	await wait(4.0)
	await shot("11_6x6")
	main.hud.show_pause()
	await wait(0.4)
	await shot("12_pause")
	main.hud.show_settings()
	await wait(0.4)
	await shot("13_settings")
	main.hud.show_stats()
	await wait(0.4)
	await shot("14_stats")
	main.hud.close_modal()
	main.start_game(Game.daily_key(), 4, true, true)
	await wait(3.5)
	await shot("15_daily")
	main.start_game("goldengate", 3, false, true)
	await wait(3.2)
	await shot("16_3x3")
	get_window().size = Vector2i(1280, 720)
	await wait(1.0)
	await shot("17_landscape_game")
	near_solved(1)
	await wait(0.2)
	await finish_solve()
	await wait(4.0)
	await shot("18_landscape_solved")
	main.go_menu()
	await wait(2.5)
	await shot("19_landscape_menu")


func _store() -> void:
	var want := Vector2i(int(Game.arg("w", "1080")), int(Game.arg("h", "1920")))
	get_window().position = Vector2i(0, 0)
	get_window().size = want
	await wait(0.5)
	Game.seen_tutorial = true
	Game.progress = {"forest": {"4": {"stars": 3, "moves": 120, "time": 140.0}}, "clouds": {"4": {"stars": 2, "moves": 300, "time": 400.0}},
		"lorikeet": {"4": {"stars": 3, "moves": 150, "time": 200.0}}, "dogs": {"4": {"stars": 1, "moves": 700, "time": 900.0}},
		"impala": {"4": {"stars": 3, "moves": 90, "time": 120.0}}}
	var d := "res://renders/store/%s_" % Game.lang
	main.go_menu()
	await wait(4.0)
	await shot("1_menu", d)
	main.start_game("cinque", 4, false, true)
	await wait(3.6)
	for i in 3:
		var h: int = main.puzzle.hole()
		var c: Vector2i = main.puzzle.cell(h)
		main.tap(main.puzzle.index(Vector2i(c.x, (c.y + 1) % 4 if c.y < 3 else c.y - 1)))
		await wait(0.3)
	await wait(0.5)
	await shot("2_play", d)
	main.hud.show_gallery("animals")
	await wait(1.0)
	await shot("3_gallery", d)
	main.hud.close_modal()
	main.start_game("lorikeet", 4, false, true)
	await wait(3.6)
	near_solved(2)
	await wait(0.3)
	await finish_solve()
	await wait(4.2)
	await shot("4_solved", d)
	main.start_game("aurora", 5, false, true)
	await wait(4.0)
	Game.numbers = true
	main.board.set_numbers(true)
	await wait(0.4)
	await shot("5_numbers", d)
	Game.numbers = false
	main.start_game("paris", 3, false, true)
	await wait(3.6)
	main.board.set_peek(true)
	await wait(0.4)
	await shot("6_peek", d)


func _card() -> void:
	var want := Vector2i(int(Game.arg("w", "1650")), int(Game.arg("h", "929")))
	get_window().position = Vector2i(0, 0)
	get_window().size = want
	await wait(0.5)
	main.start_game(Game.arg("pic", "lorikeet"), 4, false, true)
	main.hud.root.visible = false
	await wait(4.0)
	near_solved(int(Game.arg("left", "4")))
	# the HUD is hidden: frame the board in the middle (or the part given by --fx/--fw)
	main.hud.free_rect = Rect2(float(Game.arg("fx", "0.1")), 0.07, float(Game.arg("fw", "0.8")), 0.86)
	main.world.frame(main.board.half_extent(), main.hud.free_rect, true)
	await wait(1.2)
	await shot("card_%dx%d" % [want.x, want.y], "res://renders/")


func _icon() -> void:
	main.start_game("lorikeet", 3, false, true)
	main.hud.root.visible = false
	await wait(4.0)
	set_cells([0, 1, 2, 3, 4, 5, 6, 8, 7])
	await wait(0.6)
	await shot("icon_raw", "res://renders/")


func _trailer() -> void:
	main.go_menu()
	await wait(9.0)
	main.start_game("cinque", 4, false, true)
	await wait(4.0)
	for i in 10:
		var h: int = main.puzzle.hole()
		var c: Vector2i = main.puzzle.cell(h)
		main.tap(main.puzzle.index(Vector2i((c.x + 1) % 4 if c.x < 3 else c.x - 1, c.y)) if i % 2 == 0 else main.puzzle.index(Vector2i(c.x, (c.y + 1) % 4 if c.y < 3 else c.y - 1)))
		await wait(0.4)
	main.board.set_peek(true)
	await wait(1.2)
	main.board.set_peek(false)
	near_solved(3)
	await wait(0.5)
	await finish_solve()
	await wait(6.0)
	main.hud.show_gallery("travel")
	await wait(3.0)
