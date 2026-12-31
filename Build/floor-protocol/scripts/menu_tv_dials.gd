extends RefCounted
## One pair of fitted shafts and one source of playback state (MenuCGPanel).
## The channel preview latches only on release. Dragging across five stops
## should not open five decoders. The jog wheel borrows the slider's preview.
const Frame=preload("res://scripts/menu_receiver.gd")
const NONE=-1
const CHANNEL=0
const JOG=1
var receiver
var hand=NONE
var hover=NONE
var preview=-1
var reading=Vector2.ZERO
var grip=Vector2.ZERO

func point(start: Vector3,ray: Vector3,depth: float) -> Vector2:
	var p=start+ray*((depth-start.z)/ray.z)
	return Vector2(p.x,p.y)

func highlight(which: int):
	if which==hover: return
	hover=which
	var hot=Vector2.RIGHT if which==CHANNEL else Vector2.DOWN if which==JOG else Vector2.ZERO
	receiver.material.set_shader_parameter(&"hover",hot)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW if which==NONE else Input.CURSOR_POINTING_HAND)

func release():
	hand=NONE; preview=-1; highlight(NONE)

func follow(panel,delta: float):
	var slot=preview if hand==CHANNEL else panel.current
	var position=panel.progress.value if panel.scrubbing else panel.clock
	var meters=Vector2(float(slot)/(panel.rows.size()-1),position/maxf(.01,panel.duration))
	if reading!=meters:
		reading=meters
		receiver.material.set_shader_parameter(&"selected",reading)
		receiver.rotors[JOG].rotation.z=lerpf(Frame.ARC,-Frame.ARC,reading.y)
	var azimuth=lerpf(Frame.ARC,-Frame.ARC,reading.x)
	var dial=receiver.rotors[CHANNEL]
	if not is_equal_approx(dial.rotation.z,azimuth):
		dial.rotation.z=move_toward(dial.rotation.z,azimuth,delta*26.)

func select(panel,channel: int):
	var slot=posmod(channel,panel.rows.size())
	if slot==panel.current: return
	panel.rows[slot].grab_focus()
	panel.play_clip(slot)
	panel.hud.game.sound.effect("switch",-23.,1.14)

func read_arc(panel,offset: Vector2,first: bool):
	if offset.length()<11.:
		if first: panel.progress.value=panel.clock+(-1. if offset.x<-.5 else 1.)
		return
	var angle=atan2(offset.x,offset.y)
	# Don't wrap an overshoot through the dead sector at six o'clock.
	if not first and absf(angle)>Frame.ARC:
		var left=preview*2<panel.rows.size()-1 if hand==CHANNEL else panel.progress.value<panel.duration*.5
		angle=-Frame.ARC if left else Frame.ARC
	var to=clampf(.5+.5*angle/Frame.ARC,0.,1.)
	if hand==CHANNEL: preview=roundi(to*(panel.rows.size()-1))
	else: panel.progress.value=to*panel.duration

func input(tv,event: InputEventMouse) -> bool:
	var panel=tv.panel
	if panel.scrubbing and hand!=JOG: return false
	var inverse=tv.television.global_transform.affine_inverse()
	var origin=(inverse*tv.stage.camera.project_ray_origin(event.position))*1000.
	var ray=inverse.basis*tv.stage.camera.project_ray_normal(event.position)
	# The raised knob and the fixed scale are at different depths. Use
	# separate intersections so the rightmost detents still match the print.
	var scale=point(origin,ray,Frame.SCALE_Z)
	var cap=point(origin,ray,Frame.CAP_Z)
	var under=NONE
	for i in Frame.AXES.size():
		var p=scale-Frame.AXES[i]
		if p.length()<=53. and (p.y> -30. or absf(p.x)>24.):
			if i==CHANNEL or (not panel.waiting and not panel.error): under=i
			break
	highlight(hand if hand!=NONE else under)
	if event is InputEventMouseMotion:
		if hand==NONE: return false
		if grip.distance_to(scale)>1.6:
			var face=cap-Frame.AXES[hand]
			read_arc(panel,face if face.length()<30. else scale-Frame.AXES[hand],false)
		return true
	if event is not InputEventMouseButton: return false
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if hand!=NONE: return true
		if under==NONE: return false
		if event.pressed:
			var step=1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1
			if under==CHANNEL: select(panel,panel.current+step)
			else: panel.seek_to(panel.clock+step,panel.paused)
		return true
	if event.button_index!=MOUSE_BUTTON_LEFT: return false
	if event.pressed:
		if under==NONE: return false
		panel.skip_hold.reset()
		hand=under
		grip=scale
		var center=cap-Frame.AXES[hand]
		if hand==CHANNEL: preview=(panel.current+1)%panel.rows.size()
		else: panel.begin_scrub()
		if center.length()>=30.: read_arc(panel,scale-Frame.AXES[hand],true)
		elif hand==JOG: read_arc(panel,center,true)
	elif hand!=NONE:
		if hand==CHANNEL: select(panel,preview)
		else: panel.end_scrub(true)
		hand=NONE; preview=-1; highlight(under)
	else: return false
	return true
