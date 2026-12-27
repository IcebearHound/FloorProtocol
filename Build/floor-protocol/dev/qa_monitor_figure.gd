extends SceneTree
## --script res://dev/qa_monitor_figure.gd
## Headless: inspect the real raster of every pose, then exercise the draw API.
## Graphics + FLOOR_PROTOCOL_QA_DIR: also save the contact sheet (no game state).
const Figure := preload("res://scripts/monitor_figure.gd")
const SIZE := Vector2i(1360, 840)
var errors := 0
var draws := 0
var cold_us := 0
var warm_us := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, note: String) -> void:
	if not ok:
		errors += 1
		push_error(note)

# Probe the actual submitted vertices, UVs and layer order on CPU, including
# mirrored limbs. The fixture needs no display server or game scene.
func _project(mesh: ArrayMesh, sheet: Image) -> Image:
	var out := Image.create(176, 280, false, Image.FORMAT_RGBA8)
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector2Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var scale := Vector2(sheet.get_size())
	for i in range(0, points.size(), 4):
		var origin := points[i] * 2 + Vector2(72, 252)
		var basis := Transform2D((points[i+1] - points[i]) * 2, (points[i+3] - points[i]) * 2, origin)
		var local := basis.affine_inverse()
		var span := (uv[i+2] - uv[i]) * scale
		var box := (basis * Rect2(0, 0, 1, 1)).intersection(Rect2(0, 0, 176, 280))
		for y in range(floori(box.position.y), ceili(box.end.y)):
			for x in range(floori(box.position.x), ceili(box.end.x)):
				var unit := local * Vector2(x + .5, y + .5)
				if not Rect2(0, 0, 1, 1).has_point(unit): continue
				var src := Vector2i(uv[i] * scale + unit * span)
				var tint := sheet.get_pixelv(src) * colors[i]
				out.set_pixel(x, y, out.get_pixel(x, y).blend(tint))
	return out

func _inspect(mode: int, phase: int, im: Image) -> void:
	var id := "pose %d:%d " % [mode, phase]
	var foot := Vector2i(72, 252)
	_check(not im.is_empty(), id + "empty pose")
	if im.is_empty(): return
	var used := im.get_used_rect()
	var height := (foot.y - used.position.y) * .5
	var expected := 122 if mode == Figure.ODD else (54 if mode & Figure.CROUCH else 90)
	_check(absf(height - expected) <= 1.5, id + "head height %.1f" % height)
	_check(used.position.x > 0 and used.position.y > 0 and used.end.x < im.get_width(), id + "clipped outline")
	var stencil := BitMap.new()
	stencil.create_from_image_alpha(im, .79)
	var joined := 0
	for contour in stencil.opaque_to_polygons(Rect2i(0, 0, im.get_width(), foot.y - 3)):
		if contour.size() < 3: continue
		var box := Rect2(contour[0], Vector2.ZERO)
		for pt in contour: box = box.expand(pt)
		if box.get_area() > 24.0: joined += 1
	_check(joined == 1, id + "disconnected card, neck or limb")
	var sole := 0
	for x in range(-44, 44):
		var color := im.get_pixel(foot.x + x, foot.y - 2)
		if color.a >= .97 and color.r < .15: sole += 1
	_check(sole >= 8, id + "floating boot")
	var contact := im.get_pixel(foot.x + 4, foot.y + 1)
	var cast := im.get_pixel(foot.x + 42, foot.y + 10)
	_check(contact.a > cast.a and contact.r < .08 and cast.a > .2, id + "footing and falloff")
	var paper := 0
	for y in range(0, foot.y):
		for x in range(foot.x + 40, foot.x + 70):
			var pixel := im.get_pixel(x, y)
			if pixel.r > .835 and pixel.a >= .97: paper += 1
	_check(paper >= 395 if mode & Figure.BADGE else paper == 0, id + "badge area %d" % paper)

func _paint(c: Control) -> void:
	draws += 1
	c.draw_rect(Rect2(Vector2.ZERO, SIZE), Color("2f3d39"))
	c.draw_rect(Rect2(0, 371, SIZE.x, 469), Color("60625a"))
	# Near, at the original console projection, and at the back of the hall.
	for row in 3:
		var zoom: float = [2.25, 1.0, .48][row]
		var ground: float = [315.0, 547.0, 700.0][row]
		var t := Time.get_ticks_usec()
		for idx in 8:
			var foot := Vector2(83.0 + idx * 167.0, ground)
			Figure.draw(c, foot, zoom, idx >= 6, idx >= 3 and idx <= 5, idx == 2 or idx == 4 or idx == 7, idx == 1 or idx == 5 or idx == 7, idx, .125)
		if row == 0 and draws == 1: cold_us = Time.get_ticks_usec() - t
		if row == 1 and draws == 1: warm_us = Time.get_ticks_usec() - t
	# At the smallest projection, include all eight phases of the raised ID.
	c.draw_set_transform(Vector2(0, 790), 0, Vector2(.79, .83))
	for i in 8:
		Figure.draw(c, Vector2(105 + 211 * i, 0), .48, false, false, true, true, 0, i / 8.0)
	c.draw_set_transform(Vector2.ZERO)
	for y in range(0, SIZE.y, 4):
		c.draw_rect(Rect2(0, y, SIZE.x, 1), Color(0, 0, 0, .14))

func _rendered(shot: Image) -> void:
	# Real renderer: validate projected card, transformed compact monitor and
	# the absence of any ID on the abnormal pose even if flags overlap.
	for i in 8:
		var x := roundi((105 + 211 * i) * .79)
		var light := 0
		for dx in range(7, 14):
			for y in range(760, 771):
				if shot.get_pixel(x + dx, y).r > .73: light += 1
		_check(light >= 7, "missing compact badge phase %d" % i)
	for i in [0, 2, 7]:
		var light := 0
		for x in range(83 + 167 * i + 45, 83 + 167 * i + 78):
			for y in range(155, 195):
				if shot.get_pixel(x, y).r > .77: light += 1
		_check(light > 300 if i == 2 else light == 0, "unexpected near badge %d" % i)
	_check(shot.get_pixel(68, 312).g < .16, "missing grounded boot")

func _run() -> void:
	var count := 0
	var start := Time.get_ticks_usec()
	var sheet := Figure._plate()
	var sheet_us := Time.get_ticks_usec() - start
	_check(sheet.get_size() == Vector2i(Figure.SIZE * 2), "plate dimensions")
	if sheet.is_empty():
		quit(1)
		return
	var total := 0
	var worst := 0
	for mode in 5:
		for phase in range(1 if mode == Figure.ODD else 0, 14 if mode == Figure.ODD else 9):
			var t := Time.get_ticks_usec()
			var pose := Figure._pose(mode, phase)
			var dt := Time.get_ticks_usec() - t
			total += dt
			worst = maxi(worst, dt)
			count += 1
			_inspect(mode, phase, _project(pose, sheet))
	var monitor := SubViewport.new()
	monitor.size = SIZE
	monitor.disable_3d = true
	monitor.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(monitor)
	var canvas := Control.new()
	canvas.size = SIZE
	canvas.draw.connect(_paint.bind(canvas))
	monitor.add_child(canvas)
	await process_frame
	await process_frame
	_check(draws > 0, "no CanvasItem draw")
	_check(Figure._frames.size() == 16, "scale regenerated plates or gait keys aliased: %d" % Figure._frames.size())
	if DisplayServer.get_name() != "headless":
		var shot := monitor.get_texture().get_image()
		_check(not shot.is_empty(), "empty monitor")
		if not shot.is_empty(): _rendered(shot)
		var folder := OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
		if not shot.is_empty() and not folder.is_empty():
			_check(shot.save_webp(folder.path_join("monitor-figure.webp"), false, .98) == OK, "save monitor-figure")
	monitor.free()
	print("MONITOR_FIGURE poses=%d sheet_bytes=%d sheet_us=%d mesh_avg_us=%.1f mesh_worst_us=%d draw_8_cold_us=%d draw_8_warm_us=%d errors=%d" % [count, sheet.get_data_size(), sheet_us, float(total) / count, worst, cold_us, warm_us, errors])
	quit(1 if errors else 0)
