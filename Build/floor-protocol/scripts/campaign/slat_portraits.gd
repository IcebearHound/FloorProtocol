extends Control
## Move an eye around one fixed crack, not a free camera. One control
## shared by the live set and the separate physical north-window peek.
const Near=preload("res://scripts/campaign/near_callers.gd")
const Glance=preload("res://scripts/campaign/borrowed_look.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const WARM=Color("ffcf8b")
const COOL=Color("a7e2c6")
const PAPER=Color("fff3dc")
const SPAN=128.
const RIM=56.
const BAND=Vector2(3.*SPAN+2.*RIM,53.)
var tabs=[]
var eye: Camera3D
var ground=Transform3D.IDENTITY
var optical: CameraAttributesPractical
var who=""
var remaining=0.
var selection=-1
var takes=0.
var sent=false
var memory=0
var neighbours=0
var pose
var gap_key=""
var caption_floor=128.

func _init():
	name="FamiliarCallers"
	mouse_filter=MOUSE_FILTER_IGNORE
	hide()

func install(host: Control):
	host.add_child(self)
	set_anchors_preset(PRESET_CENTER_BOTTOM)
	size=BAND
	for i in 5:
		var b=Button.new()
		add_child(b)
		b.position=Vector2(0. if i==0 else RIM+(i-1)*SPAN,0.)
		b.size=Vector2(RIM if i in [0,4] else SPAN,BAND.y)
		b.focus_mode=FOCUS_NONE
		b.flat=true
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		for state in ["normal","hover","pressed","focus","disabled"]:
			b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		b.accessibility_name=["看左边","细看维修背心","细看白大褂","细看花开衫","看右边"][i]
		b.pressed.connect(shift.bind(-1 if i==0 else 1) if i==0 or i==4 else choose.bind(i-1))
		b.mouse_entered.connect(queue_redraw)
		b.mouse_exited.connect(queue_redraw)
		tabs.append(b)
	Pad.watch(queue_redraw)
	tree_exiting.connect(fold)

func fold():
	unlock()
	neighbours=0
	remaining=0.
	who=""
	eye=null
	hide()

func unlock():
	if is_instance_valid(pose): pose.release()
	pose=null
	if is_instance_valid(eye) and selection>=0:
		eye.global_transform=ground
		eye.fov=35
		if eye.attributes==optical: eye.attributes=null
	selection=-1
	if is_inside_tree(): get_parent().queue_redraw()
	gap_key=""
	takes=0.
	sent=false
	queue_redraw()

func choose(which: int):
	if not visible or (neighbours & (1<<which))==0: return
	var old=selection
	unlock()
	if which==old: return
	selection=which
	get_parent().queue_redraw()
	gap_key=Near.ACTORS[which]

func shift(direction: int):
	var start=1 if selection<0 else selection
	for i in range(1,4):
		var k=posmod(start+i*direction,3)
		if neighbours&(1<<k):
			if k!=selection: choose(k)
			return

func respond(event: InputEvent) -> bool:
	if not visible: return false
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			shift(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
			return true
	if event is InputEventKey and event.pressed and not event.echo and not event.is_command_or_control_pressed() and not event.alt_pressed:
		var code=event.physical_keycode if event.physical_keycode else event.keycode
		if code in [KEY_A,KEY_LEFT,KEY_D,KEY_RIGHT]:
			shift(-1 if code in [KEY_A,KEY_LEFT] else 1)
			return true
	return false

func study(gap,lens: Camera3D):
	var c=gap.c
	if lens!=eye:
		fold()
		eye=lens
		ground=gap.view_pose()
		who=Near.reader(c)
	var f=c.public.five_day
	var s=f.world.get("siege",{})
	if f.event!="D5-01" or not s.get("deployed",false) or float(s.observed.get(who,0.))<2.:
		if visible: fold()
		return
	var delta=clampf(c.get_process_delta_time(),0.,.07)
	var bits=Near.mark(s,who)
	if bits!=memory:
		memory=bits
		queue_redraw()
	# Group sight was already established at the fixed 35/58 degree
	# port. Sample the three possible close-ups at most four times/s.
	remaining-=delta
	if remaining<=0.:
		remaining=.25
		var valid=0
		for i in 3:
			var key=Near.ACTORS[i]
			var body=gap.w.actors.get(key)
			if Near.still(body,f.world.actors.get(key),i,gap.view_origin) and Near.open_ray(gap,body): valid|=1<<i
		if valid!=neighbours:
			neighbours=valid
			for i in 3: tabs[i+1].disabled=(neighbours & (1<<i))==0
			queue_redraw()
	if not neighbours:
		if visible:
			unlock()
			hide()
		return
	var host=get_parent()
	# Reserve two lines even in the pauses between sentences. Do not
	# pull a button out from under a finger on the next spoken word.
	if host.live: caption_floor=maxf(caption_floor,host.subtitle_backing.size.y+52.)
	var offset=caption_floor if host.live else 36.
	var at=Vector2(.5*(host.size.x-BAND.x),host.size.y-offset-BAND.y).round()
	if position!=at: position=at
	if not visible: show()
	if selection<0: return
	var caller=gap.w.actors.get(gap_key)
	if (neighbours & (1<<selection))==0 or not Near.still(caller,f.world.actors.get(gap_key),selection,gap.view_origin) or (takes==0. and not Near.open_ray(gap,caller)):
		unlock()
		return
	var aim=caller.global_position+Vector3.UP*Near.HEIGHT
	var range_m=aim.distance_to(ground.origin)
	eye.global_transform=ground.looking_at(aim)
	eye.fov=rad_to_deg(2.*atan(.559/range_m))
	if not optical:
		optical=CameraAttributesPractical.new()
		optical.exposure_multiplier=1.26
		if RenderingServer.get_current_rendering_method()=="forward_plus":
			optical.dof_blur_amount=.054
			optical.dof_blur_far_enabled=true
			optical.dof_blur_far_transition=3.1
	if eye.attributes!=optical:
		optical.dof_blur_far_distance=range_m+.51
		eye.attributes=optical
	if gap.last_time<3. or not is_finite(gap.last_time): return
	var old=takes
	takes=minf(takes+delta,2.3)
	if old==0.:
		pose=Glance.new()
		if not pose.follow(caller.avatar,ground.origin,selection):
			pose.free()
			pose=null
	if is_instance_valid(pose): pose.seconds=takes
	if old<Near.LOOK_TIME: queue_redraw()
	if takes>=Near.LOOK_TIME and not sent and (memory & (1<<selection))==0:
		sent=true
		if Near.open_ray(gap,caller): c.request("five_siege","portrait/"+Near.CODES[selection],"")

func _draw():
	draw_rect(Rect2(Vector2.ZERO,BAND),Color("0b1216ea"))
	for i in 5:
		var b=tabs[i]
		var k=i-1
		var box=Rect2(b.position,b.size)
		var side=i in [0,4]
		var hot=b.is_hovered() and not b.disabled
		var picked=not side and k==selection
		var studied=not side and (memory & (1<<k))!=0
		var color=WARM if hot or picked else COOL if studied else PAPER
		if b.disabled: color=Color("87827c")
		if hot or picked: draw_rect(box,Color(WARM,.16 if hot else .105))
		if side:
			var arrow="A" if i==0 else "D"
			if Pad.active: arrow="←" if i==0 else "→"
			var cap=Rect2(box.position+Vector2(11,11),Vector2(34,31))
			draw_rect(cap,Color(color,.72),false,1.)
			draw_string(Ink.BODY,cap.position+Vector2(0,23),arrow,HORIZONTAL_ALIGNMENT_CENTER,34,19,color)
			continue
		if k>0: draw_rect(Rect2(box.position.x,17,1,19),Color(PAPER,.3))
		draw_string(Ink.BODY,box.position+Vector2(0,34),Near.TITLES[k],HORIZONTAL_ALIGNMENT_CENTER,SPAN,19,color)
		if studied:
			var p=box.position+Vector2(SPAN-16,16)
			draw_polyline(PackedVector2Array([p+Vector2(-5,0),p+Vector2(-2,3),p+Vector2(4,-4)]),COOL,2.,true)
		if picked:
			draw_rect(Rect2(box.position.x+10,BAND.y-4,(SPAN-20)*minf(1.,takes/Near.LOOK_TIME),2),WARM)
	if selection>=0 and (memory & (1<<selection))!=0 and takes>=Near.LOOK_TIME:
		var text=Near.FINDINGS[selection]
		var width=ceilf(Ink.BODY.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x)+42.
		var p=Vector2((BAND.x-width)*.5,-45)
		draw_rect(Rect2(p,Vector2(width,41)),Color("091013dd"))
		draw_string(Ink.BODY,p+Vector2(0,28),text,HORIZONTAL_ALIGNMENT_CENTER,width,20,PAPER)
