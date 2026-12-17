class_name Meshes
extends RefCounted
## Procedural meshes: rounded boxes (tiles, board) and soft sprite textures, cached.

static var _cache := {}


## Box of `size` with all edges and corners rounded by `r`. `k` = segments per quarter rounding.
static func rounded_box(size: Vector3, r: float, k := 4) -> ArrayMesh:
	var key := "rb%s_%s_%d" % [size, r, k]
	if _cache.has(key):
		return _cache[key]
	var h := size * 0.5
	r = minf(r, minf(h.x, minf(h.y, h.z)) - 0.0001)
	var inner := h - Vector3(r, r, r)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# per face: normal axis, sign, tangent axes
	var faces := [[1, 1, 0, 2], [1, -1, 0, 2], [0, 1, 1, 2], [0, -1, 1, 2], [2, 1, 0, 1], [2, -1, 0, 1]]
	for f in faces:
		var ax: int = f[0]
		var sgn: float = f[1]
		var ua: int = f[2]
		var va: int = f[3]
		var us := _coords(h[ua], r, k)
		var vs := _coords(h[va], r, k)
		var grid := []
		for j in vs.size():
			var row := []
			for i in us.size():
				var p := Vector3.ZERO
				p[ax] = h[ax] * sgn
				p[ua] = us[i]
				p[va] = vs[j]
				var c := p.clamp(-inner, inner)
				var nrm := (p - c).normalized()
				row.append([c + nrm * r, nrm])
			grid.append(row)
		var want := Vector3.ZERO
		want[ax] = sgn
		# winding: Godot treats clockwise triangles (seen from the front) as front faces
		var a0: Vector3 = grid[0][0][0]
		var a1: Vector3 = grid[0][1][0]
		var a2: Vector3 = grid[1][0][0]
		var flip := (a1 - a0).cross(a2 - a0).dot(want) < 0.0
		for j in vs.size() - 1:
			for i in us.size() - 1:
				var q := [grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]]
				var tris := [[0, 1, 2], [0, 2, 3]]
				for tri in tris:
					var order: Array = tri if flip else [tri[0], tri[2], tri[1]]
					for o in order:
						var v: Array = q[o]
						st.set_normal(v[1])
						st.set_uv(Vector2(v[0].x / size.x + 0.5, v[0].z / size.z + 0.5))
						st.add_vertex(v[0])
	var m := st.commit()
	_cache[key] = m
	return m


static func _coords(h: float, r: float, k: int) -> Array:
	var out := []
	for j in range(k, -1, -1):
		out.append(-(h - r) - r * tan(j / float(k) * PI / 4.0))
	for j in range(0, k + 1):
		out.append((h - r) + r * tan(j / float(k) * PI / 4.0))
	return out


## Soft round sprite (white, alpha falls off), for particles and halos.
static func soft_dot(size := 64, hardness := 2.2) -> Texture2D:
	var key := "dot%d_%s" % [size, hardness]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := size * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - c, y + 0.5 - c).length() / c
			var a := pow(clampf(1.0 - d, 0.0, 1.0), hardness)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## Four-pointed sparkle star sprite.
static func sparkle(size := 64) -> Texture2D:
	if _cache.has("sparkle"):
		return _cache["sparkle"]
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := size * 0.5
	for y in size:
		for x in size:
			var p := Vector2(x + 0.5 - c, y + 0.5 - c) / c
			var a := maxf(pow(clampf(1.0 - absf(p.x) * 6.0, 0, 1), 2) * (1.0 - absf(p.y)),
				pow(clampf(1.0 - absf(p.y) * 6.0, 0, 1), 2) * (1.0 - absf(p.x)))
			a = maxf(a, pow(clampf(1.0 - p.length() * 2.2, 0, 1), 2))
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0, 1)))
	var tex := ImageTexture.create_from_image(img)
	_cache["sparkle"] = tex
	return tex
