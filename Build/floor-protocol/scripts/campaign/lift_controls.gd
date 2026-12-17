extends VBoxContainer
## Only the host can light a requested stop or pick up the intercom.
const Ink=preload("res://scripts/registry_skin.gd")
const Face=preload("res://scripts/campaign/lift_face.gd")
var lift
var keys={}
var stops=[]
var face
var bell: Button
var requested=-1
var hover=-1
var focus=-1

class Cap extends Button:
	func _has_point(point: Vector2) -> bool:
		return point.distance_squared_to(size*.5)<size.x*size.x*.25

func build(elevator):
	lift=elevator
	var c=lift.c
	var extent=c.panel.get_parent().size
	var width=floorf(minf(496.,(extent.y-154.)/1.5))
	var plate_size=Vector2(width,width*1.5)
	c.panel.theme=Ink.THEME
	c.panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	c.panel.size=plate_size+Vector2(52,106)
	c.panel.position=Vector2(extent.x-c.panel.size.x-54,maxf(16.,(extent.y-c.panel.size.y)*.5))
	c.panel_body.add_child(self)
	focus_plate(c,extent)
	add_theme_constant_override("separation",8)
	face=Face.new()
	face.configure(lift.labels())
	face.custom_minimum_size=plate_size
	add_child(face)
	for i in face.names.size():
		var cap=button(i,str(face.digits[i])+"F  "+face.legend(i),plate_size)
		var number=str(face.digits[i])
		if number.is_valid_int() and int(number) in range(1,10):
			keys[KEY_1+int(number)-1]=cap
			keys[KEY_KP_1+int(number)-1]=cap
		stops.append(cap)
	if face.local_names:
		bell=button(7,"值班对讲",plate_size)
	var back=preload("res://scripts/field_key.gd").new()
	back.configure("Esc","收起",c.close_panel); add_child(back)
	back.size_flags_horizontal=Control.SIZE_SHRINK_END
	refresh()

func focus_plate(c,extent: Vector2):
	# Enlarge the physical panel in place rather than leaving a second,
	# full-bright duplicate of it behind the point of interaction.
	var x=extent.x*.5
	var p=c.game.local_player
	var target=c.targets.get("lift_control")
	if is_instance_valid(target) and is_instance_valid(p) and not p.camera.is_position_behind(target.global_position):
		var at=p.camera.unproject_position(target.global_position)
		x=(c.panel.get_parent().get_global_transform_with_canvas().affine_inverse()*at).x
	c.panel.position.x=clampf(x-c.panel.size.x*.5,35.,extent.x-c.panel.size.x-35.)
	var back=Node2D.new()
	back.name="RackFocus"
	c.panel.add_child(back)
	c.panel.move_child(back,0)
	var haze=ColorRect.new()
	haze.size=extent
	haze.position=-c.panel.position
	haze.mouse_filter=Control.MOUSE_FILTER_IGNORE
	haze.material=ShaderMaterial.new()
	haze.material.shader=preload("res://shaders/panel_focus.gdshader")
	back.add_child(haze)
	tree_exiting.connect(back.queue_free)

func button(i: int,title: String,plate_size: Vector2) -> Button:
	var b=Cap.new()
	b.name="Stop"+str(i)
	b.accessibility_name=title
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.flat=true
	for mode in ["normal","pressed","focus","hover","disabled","hover_pressed"]:
		b.add_theme_stylebox_override(mode,StyleBoxEmpty.new())
	face.add_child(b)
	b.size=Vector2.ONE*224.*plate_size.x/1024.
	b.position=Face.position_of(i)*plate_size.x/1024.-b.size*.5
	b.mouse_entered.connect(highlight.bind(i,true))
	b.mouse_exited.connect(highlight.bind(-1,true))
	b.focus_entered.connect(highlight.bind(i,false))
	b.focus_exited.connect(highlight.bind(-1,false))
	b.button_down.connect(depress.bind(i))
	b.button_up.connect(depress.bind(-1))
	b.pressed.connect(choose.bind(i))
	return b

func depress(i: int):
	face.down=i
	face.queue_redraw()

func highlight(i: int,mouse: bool):
	if mouse: hover=i
	else: focus=i
	face.hot=i if i>=0 else maxi(focus,hover)
	face.queue_redraw()

func _process(_delta):
	if is_visible_in_tree(): refresh()

func choose(stop: int):
	var call=face.local_names and stop==7
	if call and face.busy: return
	requested=stop
	lift.c.game.sound.ui("confirm")
	lift.c.request("lift","bell" if call else str(stop),"lift_control")
	if is_visible_in_tree(): refresh()

func refresh():
	var s=lift.c.public.elevator
	var busy=s.has("intercom")
	var lit=Face.lights(s)
	var current=int(s.floor)
	if requested>=0:
		var call=requested==7 and face.local_names
		if (call and busy) or (not call and (lit&(1<<requested))!=0):
			requested=-1
			lift.c.close_panel()
			return
	var motion=signi(int(s.target)-current)
	if motion!=0: current=Face.nearest(lift.heights(),s.y)
	face.indicate(current,s.target,motion,s.phase,lit,busy)

func key_input(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.alt_pressed or event.is_command_or_control_pressed(): return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT] and not get_viewport().gui_get_focus_owner():
		stops[lift.c.public.elevator.floor].grab_focus()
		return true
	if not keys.has(code): return false
	if not event.echo:
		keys[code].grab_focus()
		keys[code].pressed.emit()
	return true
