extends Control
## Keep the target small: it should give a depth cue, not identify enemies.
var world
var path={}
var next=0.
var warning=""
var until=0
const FACE=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")

const EDGE=Color(.07,.045,.014,.74)
const BONE=Color("ffe2ae")

func blocked(reason: String):
	warning=reason
	until=Time.get_ticks_msec()+1400
	next=0.

func mount(w):
	name="BottleLanding"
	mouse_filter=MOUSE_FILTER_IGNORE
	w.c.ui.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	world=w
	hide()

func _process(_delta: float):
	if world.c.paused or world.c.failure or world.c.game.ui_block or not world.c.active: hide()

func aim(p,delta: float):
	var c=world.c
	if not c.active or not is_instance_valid(p) or p.inventory.equipped!=world.clinks.Bottle.NAME:
		queue_free(); return
	var show_mark=c.game.pointer.gameplay() and not c.game.ui_block and not c.failure and not c.paused and p.camera.current and c.actions.talking.is_empty() and not c.game.speech.is_open() and world.clinks.Ration.free_hands(c,p,c.public)
	if not show_mark: hide(); return
	next-=delta
	if not visible or next<=0:
		path=world.clinks.trajectory(p)
		if not path.is_empty() or Time.get_ticks_msec()>until: warning=""
		next=.042
		show()
		queue_redraw()

# A high lob can fall back past the eye plane while the start of the
# flight is still in view. Project each point independently; never mirror
# the landing onto the screen or discard the visible part of the arc.
static func project(cam: Camera3D,at: Vector3) -> Vector2:
	if not at.is_finite() or cam.is_position_behind(at): return Vector2.INF
	var pixel=cam.unproject_position(at)
	return pixel if pixel.is_finite() and cam.get_viewport().get_visible_rect().has_point(pixel) else Vector2.INF

func _draw():
	if not is_instance_valid(world.c.game.local_player): return
	var cam=world.c.game.local_player.camera
	if not is_instance_valid(cam) or not cam.current or not get_viewport_rect().has_area(): return
	if path.is_empty():
		var center=size*.5+Vector2.DOWN*26.
		for slope in [1,-1]:
			var stroke=Vector2(4.,4.*slope)
			draw_line(center-stroke,center+stroke,EDGE,4.,true)
			draw_line(center-stroke,center+stroke,Color("ff955c"),2.,true)
		if not warning.is_empty():
			var paint=center+Vector2(-76.,24.)
			draw_string_outline(FACE,paint,warning,HORIZONTAL_ALIGNMENT_CENTER,152,16,4,EDGE)
			draw_string(FACE,paint,warning,HORIZONTAL_ALIGNMENT_CENTER,152,16,Color("ffcf9a"))
		return
	var dest=project(cam,path.end)
	for i in range(2,10):
		var at=world.clinks.point(path.at,path.speed,path.time*i*.095)
		var pixel=project(cam,at)
		if not pixel.is_finite() or pixel.distance_to(size*.5)<14.: continue
		if dest.is_finite() and pixel.distance_to(dest)<15.: continue
		draw_circle(pixel,2.6,EDGE,true,-1,true)
		draw_circle(pixel,1.45,BONE,true,-1,true)
	if not dest.is_finite(): return
	for phase in [0.,PI]:
		draw_arc(dest,8.,phase+.32,phase+PI-.32,14,EDGE,4.5,true)
		draw_arc(dest,8.,phase+.32,phase+PI-.32,14,BONE,1.8,true)
	draw_circle(dest,1.6,BONE,true,-1,true)
