extends Node3D
## Game flow: the menu with a self-playing demo board, starting / resuming a picture (intro, look, shuffle),
## input (tap a tile or a whole row, swipe, arrows, gamepad), the solve celebration, saving and statistics.

enum State { MENU, INTRO, PLAYING, SOLVED }

var world: World
var board: BoardView
var fx: Fx
var hud: Hud

var state := State.MENU
var puzzle: Puzzle
var key := ""
var n := 4
var daily := false
var elapsed := 0.0
var start_dist := 0
var _gen := 0                 # bumps on every new game / menu, so stale timers do nothing
var _press := false
var _press_pos := Vector2.ZERO
var _press_cell := -1
var _slide_i := 0
var _milestone := {}

# menu demo
var _demo_path: Array = []
var _demo_phase := ""
var _demo_t := 0.0


func _ready() -> void:
	world = World.new()
	add_child(world)
	fx = Fx.new()
	add_child(fx)
	board = BoardView.new()
	add_child(board)
	board.fx = fx
	hud = Hud.new()
	add_child(hud)
	hud.play.connect(func(k: String, size: int, d: bool): start_game(k, size, d))
	hud.resume_saved.connect(resume_saved)
	hud.to_menu.connect(go_menu)
	hud.reshuffle.connect(func(): start_game(key, n, daily, true))
	hud.again.connect(func(): start_game(key, n, daily, true))
	hud.next_picture.connect(func(): start_game(Game.next_key(key, n), n, false, true))
	hud.peek.connect(_on_peek)
	hud.numbers_changed.connect(func(): board.set_numbers(Game.numbers))
	hud.ghost_changed.connect(func(): board.set_ghost(0.13 if Game.ghost else 0.0))
	hud.layout_changed.connect(_frame)
	hud.relocalized = func():
		if state != State.MENU:
			hud.show_game(key, n, daily)
			_update_hud()
	board.ghost = 0.13 if Game.ghost else 0.0
	board.numbers = Game.numbers
	if Game.testing():
		var at: Node = load("res://scripts/autotest.gd").new()
		at.main = self
		add_child(at)
		return
	go_menu()


func _frame() -> void:
	world.frame(board.half_extent(), hud.free_rect)


func _later(sec: float, cb: Callable) -> void:
	var g := _gen
	get_tree().create_timer(sec).timeout.connect(func():
		if g == _gen:
			cb.call())


# ------------------------------------------------------------------ menu + demo

func go_menu() -> void:
	_save_current()
	_gen += 1
	state = State.MENU
	hud.close_modal()
	world.menu_mode = true
	board.idle_bob = true
	hud.show_menu()
	_demo_new_picture(true)
	Sfx.music("menu")


func _demo_new_picture(first := false) -> void:
	var all := Photos.all()
	var k: String = all[randi() % all.size()]
	if not first and k == board.key:
		k = all[(all.find(k) + 1) % all.size()]
	puzzle = Puzzle.new(3)
	board.setup(3, k)
	world.set_picture(k, 0.0 if first else 1.4)
	world.frame(board.half_extent(), hud.free_rect, first)
	board.intro(null, 0.1)
	_demo_path.clear()
	_demo_phase = "look"
	_demo_t = -1.6


func _demo_step(delta: float) -> void:
	_demo_t += delta
	match _demo_phase:
		"look":
			if _demo_t > 0.0:
				# scramble with a random walk, shown as one scatter
				var prev := -1
				for i in 16:
					var h := puzzle.hole()
					var opts := []
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var c: Vector2i = puzzle.cell(h) + d
						if c.x >= 0 and c.y >= 0 and c.x < 3 and c.y < 3 and puzzle.index(c) != prev:
							opts.append(puzzle.index(c))
					var pick: int = opts[randi() % opts.size()]
					prev = h
					puzzle.slide(pick)
					_demo_path.append(h)
				if puzzle.is_solved():
					_demo_t = -0.5
					return
				Sfx.play("lift", 0.25)
				_later(0.45, func(): Sfx.play("shuffle", 0.3))
				_demo_t = -board.scatter(puzzle) - 0.6
				_demo_phase = "solve"
		"solve":
			if _demo_t > 0.0:
				_demo_t = -0.5
				if _demo_path.is_empty() or puzzle.is_solved():
					_demo_phase = "done"
					_demo_t = -board.solve_anim() - 2.6
					_later(0.9, func(): Sfx.play("solve", 0.35))
					return
				var target: int = _demo_path.pop_back()
				var mv := puzzle.slide(target)
				board.slide(mv, true)
				Sfx.play("slide", 0.2, 1.0, 0.08)
		"done":
			if _demo_t > 0.0:
				_demo_new_picture()


# ------------------------------------------------------------------ game

func start_game(k: String, size: int, is_daily: bool, fresh := false, snapshot := {}) -> void:
	_save_current()
	_gen += 1
	key = k
	n = size
	daily = is_daily
	Game.last_size = size if not is_daily else Game.last_size
	state = State.INTRO
	hud.close_modal()
	world.menu_mode = false
	board.idle_bob = false
	board.lean(Vector2.ZERO)
	_milestone.clear()
	_slide_i = 0
	board.setup(n, key)
	board.set_numbers(Game.numbers)
	world.set_picture(key)
	hud.show_game(key, n, daily)
	world.frame(board.half_extent(), hud.free_rect)
	Sfx.music("game")
	var saved: Dictionary = snapshot
	if saved.is_empty() and not fresh and not Game.current.is_empty() and str(Game.current.get("key", "")) == key \
			and int(Game.current.get("n", 0)) == n and bool(Game.current.get("daily", false)) == daily:
		saved = Game.current
	if daily and not saved.is_empty() and str(saved.get("date", "")) != Game.today():
		saved = {}
	if not saved.is_empty():
		puzzle = Puzzle.from_snapshot(saved["puzzle"])
		elapsed = float(saved.get("time", 0.0))
		start_dist = int(saved.get("dist", puzzle.manhattan()))
		if puzzle.n == n and not puzzle.is_solved():
			var d := board.intro(puzzle, 0.05)
			Sfx.play("whoosh", 0.4)
			_update_hud()
			_later(d * 0.7, func(): state = State.PLAYING)
			return
	# new game: show the whole picture, then shuffle
	puzzle = Puzzle.new(n, Game.daily_seed() if daily else -1)
	elapsed = 0.0
	Game.stats["started"] = int(Game.stats.get("started", 0)) + 1
	var d2 := board.intro(null, 0.05)
	Sfx.play("whoosh", 0.4)
	_update_hud()
	hud.set_place(n * n - 1, n * n - 1)
	_later(d2 + 0.9, func():
		puzzle.shuffle()
		start_dist = puzzle.manhattan()
		Sfx.play("lift", 0.6)
		_later(0.45, func(): Sfx.play("shuffle", 0.55))
		var d3 := board.scatter(puzzle)
		_update_hud()
		_later(d3, func():
			state = State.PLAYING
			_save_current()))


func resume_saved() -> void:
	var c := Game.current
	if c.is_empty() or not Photos.has(str(c.get("key", ""))):
		start_game(Game.next_key("", Game.last_size), Game.last_size, false)
		return
	start_game(str(c["key"]), int(c.get("n", 4)), bool(c.get("daily", false)), false, c)


func _update_hud() -> void:
	hud.set_moves(puzzle.moves)
	hud.set_time(elapsed)
	hud.set_place(puzzle.in_place(), n * n - 1)


func tap(cell: int) -> void:
	if state != State.PLAYING or hud.modal_open() or hud.sheet_open():
		return
	if cell < 0:
		return
	if not puzzle.can_slide(cell):
		var id := puzzle.cells[cell]
		if id != puzzle.hole_id():
			board.wobble(id)
			Sfx.play("bump", 0.35)
		return
	var before := puzzle.in_place()
	var moves := puzzle.slide(cell)
	var dur := board.slide(moves)
	_slide_i = (_slide_i + 1) % 3
	Sfx.play(["slide", "slide2", "slide3"][_slide_i], 0.5 + 0.1 * minf(moves.size(), 3), 1.0, 0.06)
	Game.vibrate(8)
	Game.stats["moves"] = int(Game.stats.get("moves", 0)) + moves.size()
	if not Game.seen_tutorial and puzzle.moves >= 6:
		Game.seen_tutorial = true
		hud.hide_tutorial()
	var homed := []
	for mv in moves:
		if mv["to"] == mv["tile"]:
			homed.append(mv["tile"])
	var after := puzzle.in_place()
	if not homed.is_empty():
		_later(dur * 0.8, func():
			for id in homed:
				board.glow_home(id)
			Sfx.home(clampi(after * 12 / (n * n - 1), 0, 11)))
	_update_hud()
	var total := n * n - 1
	if after > before:
		if after >= total / 2 and not _milestone.has("half") and total >= 8:
			_milestone["half"] = true
			hud.toast(Game.t("half"), Ui.GOLD, 40, 0.0, 1.0)
	if puzzle.is_solved():
		_on_solved(dur)
		return
	_save_current()


func _on_solved(after: float) -> void:
	state = State.SOLVED
	board.set_peek(false)
	var st := Puzzle.stars_for(n, start_dist, puzzle.moves)
	var res := Game.book_solve(key, n, puzzle.moves, elapsed, st, daily)
	Game.stats["time"] = float(Game.stats.get("time", 0.0)) + elapsed
	Game.current = {}
	Game.save()
	var par3 := Puzzle.par_for(n, start_dist).x
	_later(after + 0.15, func():
		var d := board.solve_anim()
		_later(0.6, func():
			Sfx.play("solve", 0.8)
			world.pulse(1.0)
			world.shake(0.5))
		_later(d, func():
			var a := Photos.accent(key)
			fx.fireworks(Vector3(0, 0, 0), board.half_extent() * 0.8, 8, 0.2, [a, a.lightened(0.4), Color(1, 0.85, 0.5), Color.WHITE])
			hud.confetti([a, Color(1, 0.85, 0.45), Color(1, 1, 1), a.lightened(0.35)])
			Game.vibrate(60))
		_later(d + 0.5, func():
			hud.show_solved(key, n, puzzle.moves, elapsed, st, par3, bool(res["new_best"]), daily)))


func _on_peek(on: bool) -> void:
	if state == State.PLAYING or not on:
		board.set_peek(on)


func _save_current() -> void:
	if puzzle == null or state != State.PLAYING or puzzle.is_solved():
		return
	Game.current = {"key": key, "n": n, "puzzle": puzzle.snapshot(), "time": elapsed, "dist": start_dist,
		"daily": daily, "date": Game.today()}
	Game.save()


func _process(delta: float) -> void:
	if state == State.MENU:
		if not hud.modal_open():
			_demo_step(delta)
		return
	if state == State.PLAYING and not hud.modal_open():
		elapsed += delta
		hud.set_time(elapsed)


# ------------------------------------------------------------------ input

func _cell_at(screen: Vector2) -> int:
	var p = world.pick(screen, BoardView.H)
	if p == null:
		return -1
	return board.cell_at(p)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode
		if k == KEY_ESCAPE or k == KEY_BACKSPACE:
			_back()
			return
		if hud.modal_open():
			return
		var dir := Vector2i.ZERO
		match k:
			KEY_LEFT, KEY_A:
				dir = Vector2i(-1, 0)
			KEY_RIGHT, KEY_D:
				dir = Vector2i(1, 0)
			KEY_UP, KEY_W:
				dir = Vector2i(0, -1)
			KEY_DOWN, KEY_S:
				dir = Vector2i(0, 1)
			KEY_SPACE:
				if state == State.PLAYING:
					board.set_peek(true)
			KEY_N:
				if state == State.PLAYING:
					Game.numbers = not Game.numbers
					board.set_numbers(Game.numbers)
			KEY_ENTER:
				if state == State.MENU:
					resume_saved()
		if dir != Vector2i.ZERO and state == State.PLAYING:
			tap(puzzle.cell_for_dir(dir))
		return
	if event is InputEventKey and not event.pressed and event.keycode == KEY_SPACE:
		board.set_peek(false)
		return
	if event is InputEventJoypadButton and event.pressed and state == State.PLAYING:
		var dirs := {JOY_BUTTON_DPAD_LEFT: Vector2i(-1, 0), JOY_BUTTON_DPAD_RIGHT: Vector2i(1, 0),
			JOY_BUTTON_DPAD_UP: Vector2i(0, -1), JOY_BUTTON_DPAD_DOWN: Vector2i(0, 1)}
		if dirs.has(event.button_index):
			tap(puzzle.cell_for_dir(dirs[event.button_index]))
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press = true
			_press_pos = event.position
			_press_cell = _cell_at(event.position) if state == State.PLAYING else -1
		elif _press:
			_press = false
			var d: Vector2 = event.position - _press_pos
			if d.length() < 28.0:
				if state == State.PLAYING:
					tap(_press_cell if _press_cell >= 0 else _cell_at(event.position))
			else:
				_swipe(d)
		return
	if event is InputEventMouseMotion:
		var vs := get_viewport().get_visible_rect().size
		var fr := hud.free_rect
		var c := Vector2((fr.position.x + fr.size.x * 0.5) * vs.x, (fr.position.y + fr.size.y * 0.5) * vs.y)
		if state == State.PLAYING and not DisplayServer.is_touchscreen_available():
			board.lean((event.position - c) / (vs * 0.5))


func _swipe(d: Vector2) -> void:
	if state != State.PLAYING:
		return
	var dir := Vector2i(signi(int(d.x)), 0) if absf(d.x) > absf(d.y) else Vector2i(0, signi(int(d.y)))
	# a swipe that starts on a tile in line with the hole, towards it, moves the whole line
	if _press_cell >= 0 and puzzle.can_slide(_press_cell):
		var to_hole := puzzle.cell(puzzle.hole()) - puzzle.cell(_press_cell)
		if Vector2i(signi(to_hole.x), signi(to_hole.y)) == dir:
			tap(_press_cell)
			return
	tap(puzzle.cell_for_dir(dir))


func _back() -> void:
	if hud.modal_open():
		Sfx.play("back", 0.5)
		hud.close_modal()
		return
	if state == State.PLAYING or state == State.INTRO:
		hud.show_pause()
	elif state == State.SOLVED:
		go_menu()
	elif state == State.MENU and OS.get_name() == "Android":
		get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_current()
