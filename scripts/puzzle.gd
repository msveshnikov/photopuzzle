class_name Puzzle
extends RefCounted
## The rules of the sliding puzzle (pure, unit-tested by --autotest).
## cells[i] = home index of the tile now at cell i. The hole is the tile whose home is the last cell (n*n - 1),
## so the puzzle is solved when cells[i] == i everywhere.

var n := 4
var cells := PackedInt32Array()
var moves := 0
var rng := RandomNumberGenerator.new()


func _init(size := 4, seed := -1) -> void:
	n = size
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()
	cells.resize(n * n)
	for i in n * n:
		cells[i] = i


func hole_id() -> int:
	return n * n - 1


func hole() -> int:
	return cells.find(hole_id())


func cell(i: int) -> Vector2i:
	return Vector2i(i % n, i / n)


func index(c: Vector2i) -> int:
	return c.y * n + c.x


func is_solved() -> bool:
	for i in n * n:
		if cells[i] != i:
			return false
	return true


func in_place() -> int:
	var k := 0
	for i in n * n:
		if cells[i] == i and cells[i] != hole_id():
			k += 1
	return k


func manhattan() -> int:
	var d := 0
	for i in n * n:
		var t := cells[i]
		if t == hole_id():
			continue
		var a := cell(i)
		var b := cell(t)
		d += absi(a.x - b.x) + absi(a.y - b.y)
	return d


func inversions() -> int:
	var inv := 0
	var arr := []
	for v in cells:
		if v != hole_id():
			arr.append(v)
	for i in arr.size():
		for j in range(i + 1, arr.size()):
			if arr[i] > arr[j]:
				inv += 1
	return inv


## Solvable from the solved state (hole bottom right) by sliding.
func is_solvable() -> bool:
	var inv := inversions()
	if n % 2 == 1:
		return inv % 2 == 0
	var row := cell(hole()).y
	return (inv + row) % 2 == (n - 1) % 2


## A random solvable position that is properly mixed (no tile left in place for small boards is not required,
## but the total distance must be large enough).
func shuffle() -> void:
	var count := n * n
	var want := int(count * (1.2 if n <= 3 else 1.5))
	for _attempt in 200:
		var arr := []
		for i in count:
			arr.append(i)
		for i in range(count - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = arr[i]
			arr[i] = arr[j]
			arr[j] = tmp
		for i in count:
			cells[i] = arr[i]
		if not is_solvable():
			# swapping two tiles (not the hole) flips the parity
			var a := -1
			var b := -1
			for i in count:
				if cells[i] == hole_id():
					continue
				if a < 0:
					a = i
				elif b < 0:
					b = i
					break
			var t := cells[a]
			cells[a] = cells[b]
			cells[b] = t
		if not is_solved() and manhattan() >= want and in_place() <= maxi(1, n - 2):
			break
	moves = 0


## True if the tile at cell i can slide (it shares a row or column with the hole).
func can_slide(i: int) -> bool:
	var h := hole()
	if i == h or i < 0 or i >= n * n:
		return false
	var a := cell(i)
	var b := cell(h)
	return a.x == b.x or a.y == b.y


## Slides the tile at cell i (and every tile between it and the hole) one step towards the hole.
## Returns [{"tile": home id, "from": cell index, "to": cell index}], nearest to the hole first.
func slide(i: int) -> Array:
	if not can_slide(i):
		return []
	var h := hole()
	var a := cell(i)
	var b := cell(h)
	var step := Vector2i(signi(a.x - b.x), signi(a.y - b.y))
	var out := []
	var cur := b
	while cur != a:
		var nxt := cur + step
		var from := index(nxt)
		var to := index(cur)
		out.append({"tile": cells[from], "from": from, "to": to})
		cells[to] = cells[from]
		cur = nxt
	cells[i] = hole_id()
	moves += out.size()
	return out


## Keyboard / swipe: the tile next to the hole on the side opposite to `dir` moves in direction `dir`.
func cell_for_dir(dir: Vector2i) -> int:
	var c := cell(hole()) - dir
	if c.x < 0 or c.y < 0 or c.x >= n or c.y >= n:
		return -1
	return index(c)


func snapshot() -> Dictionary:
	return {"n": n, "cells": Array(cells), "moves": moves}


static func from_snapshot(d: Dictionary) -> Puzzle:
	var p := Puzzle.new(int(d.get("n", 4)))
	var arr: Array = d.get("cells", [])
	if arr.size() == p.n * p.n:
		for i in arr.size():
			p.cells[i] = int(arr[i])
	p.moves = int(d.get("moves", 0))
	return p


## Target move counts for stars: 3 stars at or under par[0], 2 stars at or under par[1].
## `start_distance` = manhattan() of the shuffled position.
static func par_for(size: int, start_distance: int) -> Vector2i:
	var k := 1.5 + 0.5 * size
	var m := maxi(start_distance, size * size)
	return Vector2i(int(m * k), int(m * k * 2.0))


static func stars_for(size: int, start_distance: int, used: int) -> int:
	var p := par_for(size, start_distance)
	return 3 if used <= p.x else (2 if used <= p.y else 1)
