extends Control
## A lens on the real set. Selection is a ray on the angled dial, not a
## second set of flat number buttons approximating the camera projection.
const Desk=preload("res://scripts/campaign/desk_exchange.gd")
const Cast=Desk.Cast
const Ink=preload("res://scripts/registry_skin.gd")
const Key=preload("res://scripts/field_key.gd")
const Shade=preload("res://scripts/campaign/field_ink.gd")
const PAWL=preload("res://assets/switchboard/pawl.wav")
const DETENT=preload("res://assets/switchboard/detent.wav")
const WIND=preload("res://assets/switchboard/wind.wav")
const CREAM=Color("f1dfbe")
const LIT=Color("ffc080")
const SIGNAL=Color("9cdeca")
const RED=Color("ed865f")
var line
var session=0
var station=""
var c
var body: MeshInstance3D
var camera: Camera3D
var hand=preload("res://scripts/campaign/switch_hand.gd").new()
var ui_layer: CanvasLayer
var rim: OmniLight3D
var hang=Key.new()
var hook=Key.new()
var visible_before=false
var now={}
var selected=-1
var finger=-1
var drag_start=Vector2.ZERO
var bearing=0.
var drag_angle=0.
var wound=false
var drag_step=-1
var keys=[]
var waiting=-1
var pulse=0.
var replied=""
var age=0.
var phase=""
var pawls=0
var voice=AudioStreamPlayer.new()
var drive=AudioStreamPlayer.new()
var ratchet=AudioStreamPlayer.new()
var pilot=AudioStreamPlayer.new()
var wave=PackedFloat32Array()
var caption=""
var cue_points=[]
var receipt=""
var cursor=0.
var lean_start=Transform3D.IDENTITY
var fixed=false
var dial_frame=Transform3D.IDENTITY
var plane=Plane(Vector3.UP,.005)
var mark=StyleBoxFlat.new()
static var carrier: AudioStreamWAV

static func tone() -> AudioStreamWAV:
	if not carrier:
		var data=PackedByteArray()
		data.resize(32000)
		for i in 16000:
			var t=i/16000.
			var sample=sin(t*TAU*425.)+.041*sin(t*TAU*850.)+.09*sin(t*TAU*100.)
			data.encode_s16(i*2,roundi(sample*8600.))
		carrier=AudioStreamWAV.new()
		carrier.format=AudioStreamWAV.FORMAT_16_BITS
		carrier.mix_rate=16000; carrier.data=data
		carrier.loop_mode=AudioStreamWAV.LOOP_FORWARD; carrier.loop_end=16000
	return carrier

func open(owner_line,s: Dictionary,n: MeshInstance3D):
	line=owner_line; c=line.c; body=n
	session=s.serial; station=s.station; now=s
	if s.repair:
		receipt=preload("res://scripts/campaign/repair_ticket.gd").retained(c.public.five_day)
	visible_before=c.ui.visible
	c.services.notifications.clear_toast()
	c.ui.hide()
	c.game.ui_block=true
	c.game.pointer.suspend()
	camera=Camera3D.new()
	camera.name="AtTheReceiver"
	camera.cull_mask=1048571
	camera.environment=c.environment
	camera.near=.009; camera.far=96.
	line.w.root.add_child(camera)
	fixed=line.w.tv.cinema.reduced
	lean_start=c.game.local_player.camera.global_transform
	dial_frame=body.global_transform*Cast.DIAL
	# Local specular return of the instrument's reading light. It never
	# lights neighbouring rooms or introduces a permanent shadow caster.
	rim=OmniLight3D.new(); rim.name="CardReflection"
	rim.light_color=Color("ffe1b1"); rim.light_cull_mask=body.layers
	rim.omni_range=.52*body.scale.x; rim.light_energy=.057
	camera.add_child(rim)
	rim.position=Vector3(-.185,.105,-.185)*body.scale.x
	compose()
	if not fixed: hand.fit(body,c.game.local_player.equipment)
	camera.current=true
	ui_layer=CanvasLayer.new(); ui_layer.layer=121; ui_layer.name="ExtensionLens"
	line.w.root.add_child(ui_layer)
	name="Switchhook"
	ui_layer.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	theme=c.game.hud.theme
	accessibility_name="电话拨盘。点号孔、按数字键，或用左右键选择，回车拨号。"
	hang.configure("Esc","挂断",line.close,RED)
	hook.configure("F","清号",reset_dial)
	for key in [hang,hook]:
		add_child(key)
		key.focus_mode=Control.FOCUS_NONE
		key.size=key.custom_minimum_size
	position_keys()
	resized.connect(position_keys)
	for player in [voice,drive,ratchet,pilot]:
		add_child(player)
		player.bus="SFX"
	voice.bus="Voice"; voice.volume_db=-3.
	ratchet.max_polyphony=4; ratchet.volume_db=-14.
	drive.stream=WIND; drive.volume_db=-17.
	pilot.stream=tone(); pilot.volume_db=-22.
	mark.bg_color=Color("0d1112db")
	mark.set_corner_radius_all(6)

func position_keys():
	hang.position=Vector2(size.x-hang.size.x-36.,size.y-hang.size.y-32.)
	hook.position=hang.position-Vector2(hook.size.x+10.,0.)

func compose():
	var at=dial_frame*Vector3(.003,.409,.081)
	var target=dial_frame*Vector3(.002,0.,.003)
	var up=-dial_frame.basis.z.normalized()
	var approach=1. if fixed else smoothstep(0.,.39,age)
	# Move the last few centimetres only, never fly through a wall or
	# through the player when leaning in from the opposite side.
	var direction=(lean_start.origin-at).limit_length(.074)
	var eye=at+direction*(1.-approach)
	camera.global_transform=Transform3D(Basis.looking_at((target-eye).normalized(),up),eye)
	camera.fov=lerpf(50.,37.,approach)

func leave():
	hand.remove()
	for player in [voice,drive,ratchet,pilot]: player.stop()
	if is_instance_valid(camera):
		rim.visible=false
		camera.queue_free()
	if is_instance_valid(c.game.local_player) and c.game.local_player.camera.is_inside_tree() and c.get_viewport().get_camera_3d()==camera:
		c.game.local_player.camera.current=true
	if is_instance_valid(c.ui): c.ui.visible=visible_before
	c.game.ui_block=c.paused or c.failure or c.panel.visible or c.life_view.sleeping or not c.actions.talking.is_empty()
	if not c.game.ui_block: c.game.pointer.resume_from_ui()
	ui_layer.hide()
	ui_layer.queue_free()
	line=null

func point(at: Vector2) -> Vector3:
	var inverse=dial_frame.affine_inverse()
	var hit=plane.intersects_ray(inverse*camera.project_ray_origin(at),inverse.basis*camera.project_ray_normal(at))
	return hit if hit!=null else Vector3.INF

func hit_test(at: Vector2) -> int:
	var where=point(at)
	if not where.is_finite() or where.length()<.037 or where.length()>.092: return -1
	var i=posmod(roundi((atan2(-where.z,where.x)-Cast.FIRST)/Cast.STEP),12)
	return i if i<10 else -1

func screen(p: Vector3) -> Vector2:
	return camera.unproject_position(dial_frame*p)

func dragging() -> bool: return finger>=0

func dial_ready() -> bool:
	return now.phase=="ready" and waiting!=now.step

func dial_angle(s: Dictionary) -> float:
	if drag_step==s.step:
		var start=Desk.wind_time(s.index)
		return Desk.wheel_angle(s.index,maxf(s.age,start))
	return Desk.wheel_angle(s.index,s.age)

func choose(index: int,turned=false):
	if now.phase not in ["ready","wheel","lift"] or keys.size()>=3: return
	if index<0 or index>=10: return
	selected=-1
	keys.append(index)
	if turned: drag_step=now.step+1
	send_next()

func send_next():
	if not dial_ready() or keys.is_empty(): return
	var i=keys.pop_front()
	waiting=now.step
	c.request(line.ACTION,"%d:%d:%d"%[session,waiting,(i+1)%10],station)

func reset_dial():
	if waiting==now.step or now.phase in ["wheel","lift","verified"]: return
	finger=-1; drag_angle=0.; keys.clear()
	waiting=now.step
	c.request(line.ACTION,"%d:%d:!"%[session,waiting],station)

func key_input(event: InputEvent) -> bool:
	if event is InputEventMouse or event.is_action_pressed("fullscreen"): return false
	if not event is InputEventKey or not event.pressed or event.echo: return true
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code==KEY_ESCAPE: line.close(); return true
	if code in [KEY_F,KEY_BACKSPACE]: reset_dial(); return true
	if dragging(): return true
	if code>=KEY_0 and code<=KEY_9: choose((code-KEY_0+9)%10)
	elif code>=KEY_KP_0 and code<=KEY_KP_9: choose((code-KEY_KP_0+9)%10)
	elif code in [KEY_LEFT,KEY_A,KEY_UP,KEY_W]:
		selected=(selected+1)%10
	elif code in [KEY_RIGHT,KEY_D,KEY_DOWN,KEY_S]:
		selected=posmod(selected-1,10) if selected>=0 else 9
	elif code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_E] and selected>=0: choose(selected)
	return true

func _gui_input(event):
	if not is_instance_valid(camera) or line==null: return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
			accept_event(); line.close(); return
		if event.button_index!=MOUSE_BUTTON_LEFT: return
		if event.pressed:
			if now.phase not in ["ready","lift","wheel"]: return
			var index=hit_test(event.position)
			if index<0: return
			finger=index; drag_start=event.position; drag_angle=0.; wound=false
			var p=point(drag_start)
			bearing=atan2(-p.z,p.x)
		elif dragging():
			var digit=finger
			finger=-1
			if not wound or drag_angle>=Cast.travel(digit)-.12:
				choose(digit,wound)
			else: tap(DETENT)
			drag_angle=0.; selected=hit_test(event.position)
		accept_event()
	elif event is InputEventMouseMotion:
		if dragging() and dial_ready():
			var p=point(event.position)
			if not p.is_finite() or p.length()<.02: return
			var angle=atan2(-p.z,p.x)
			if wound or drag_start.distance_to(event.position)>10.:
				if not wound: drive.play()
				wound=true
				drag_angle=clampf(drag_angle+wrapf(bearing-angle,-PI,PI),0.,Cast.travel(finger))
				bearing=angle
		else: selected=hit_test(event.position)
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if selected>=0 or dragging() else Control.CURSOR_ARROW

func tap(sound,pitch=1.):
	ratchet.stream=sound; ratchet.pitch_scale=pitch; ratchet.play()

func enter_state(s: Dictionary):
	var last=phase
	phase=s.phase
	if phase!="play": voice.stop(); caption=""
	if phase!="wheel": drive.stop()
	pilot.stop()
	match phase:
		"lift":
			receipt=preload("res://scripts/campaign/repair_ticket.gd").retained(c.public.five_day) if s.repair else ""
			if not last.is_empty(): tap(DETENT,.84)
		"ready":
			if s.prefix.is_empty(): pilot.play()
		"wheel":
			pawls=-1
			if drag_step!=s.step:
				drive.pitch_scale=1.45; drive.play(.13)
		"connect": tap(DETENT,.92)
		"busy": tap(DETENT,.72)
		"play":
			voice.stream=line.Sound.replay(c.public.five_day,s.route)
			wave=line.Sound.envelope(voice.stream,58)
			cue_points=line.Sound.extension_cues(c.public.five_day,s.route)
			voice.play(minf(s.age,voice.stream.get_length()))
		"verified":
			caption=line.Voice.Sequences.sentence("repair_callback",str(c.public.five_day.codes.repair))
		"end": tap(DETENT,.75)
	if not phase in ["lift","wheel","ready"]: keys.clear()

func advance(s: Dictionary,delta: float):
	var p=c.game.local_player
	if not is_instance_valid(body) or not is_instance_valid(p) or c.panel.visible or not c.actions.talking.is_empty() or not c.game.pointer.focused or p.hidden or p.downed or p.traversing or p.captured or p.monitor or not c.game.ui_block:
		line.close()
		return
	now=s
	pulse-=delta
	var confirm=str(s.get("receipt_key",""))
	if pulse<=0. or (not confirm.is_empty() and confirm!=replied):
		replied=confirm
		c.request(line.ACTION,"pulse:"+str(session) if confirm.is_empty() else confirm,station)
		pulse=.72
	age+=delta
	if age<.45: compose()
	if phase!=s.phase: enter_state(s)
	if not fixed:
		if s.phase=="wheel" and drag_step!=s.step and s.age<Desk.wind_time(s.index)+.017:
			hand.follow(s.index,dial_angle(s),delta)
		elif dragging() and dial_ready(): hand.follow(finger,drag_angle,delta)
		else: hand.follow(-1,0.,delta)
	if phase=="ready":
		if not dragging(): send_next()
	elif phase=="wheel":
		var release=Desk.wind_time(s.index)
		if s.age>=release:
			drive.stop()
			var t=clampf((s.age-release)/Desk.return_time(s.index),0.,1.)
			var count=floori(t*(s.index+1))
			if count>pawls:
				if pawls<0: tap(DETENT)
				else: tap(PAWL,.98+.06*(count%2))
				pawls=count
	elif phase=="play":
		var hear=voice.get_playback_position() if voice.playing else s.age
		while not cue_points.is_empty() and hear>=cue_points[0][0]:
			caption=cue_points.pop_front()[1]
	elif phase=="verified":
		var channel=c.dialogue_audio
		var agent=channel.current_voice
		if is_instance_valid(agent) and agent.active and agent.player.playing and agent.player.stream and channel.current.get("speaker","")=="物业值班员 · 原号码":
			var tail=agent.player.stream.get_length()
			if tail>0.: cursor=clampf(agent.player.get_playback_position()/tail,0.,1.)
	elif phase=="busy" and s.age<1.72:
		var buzz=fmod(s.age,.58)<.29
		if buzz!=pilot.playing: pilot.playing=buzz
	elif phase=="busy": pilot.stop()
	hook.visible=s.phase in ["end","play","connect","busy"] or s.phase=="ready" and s.prefix!=""
	queue_redraw()

func word(font: Font,at: Vector2,text: String,px: int,col: Color,width=-1.,align=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(font,at,text,align,width,px,col)

func highlight(i: int,angle: float,solid: bool):
	var local=Cast.direction(i).rotated(Vector3.UP,-angle)*Cast.RING+Vector3.UP*.006
	var center=screen(local)
	var r=center.distance_to(screen(local+Vector3.RIGHT*.0115))
	var color=SIGNAL if solid else LIT
	if solid and not fixed:
		# The hand itself is the cursor. Trace only a slim reflection
		# along the inside lip, never a painted mark across the nail.
		var across=screen(Vector3.ZERO)-center
		var bearing=across.angle()
		draw_arc(center,r*1.045,bearing-.96,bearing+.96,22,Color(SIGNAL,.84),2.,true)
		return
	draw_circle(center,r,Color(color,.42 if solid else .22))
	draw_arc(center,r,0,TAU,56,Color("130e08"),4.5,true)
	draw_arc(center,r,0,TAU,56,color,2.3,true)
	if not solid:
		word(Ink.INDEX,center+Vector2(-r,9),str((i+1)%10),24,CREAM,2*r,HORIZONTAL_ALIGNMENT_CENTER)
		var a=Cast.FIRST+i*Cast.STEP-angle
		for index in 3:
			var v=Vector3(cos(a-.21-index*.067),0,-sin(a-.21-index*.067))
			draw_circle(screen(v*Cast.RING),2.6,Color(color,.9-index*.21))

func display():
	var content=""
	for d in now.prefix: content+=d+" "
	if phase=="wheel": content+=str((now.index+1)%10)
	if content.is_empty(): content="—"
	var tint=SIGNAL if phase in ["verified","play"] else RED if phase=="busy" else LIT
	var status={"lift":"摘机","ready":"拨号","wheel":"回盘","connect":"转接","busy":"忙音","end":"断线","verified":"物业值班室","play":"总机" if now.get("route","")==line.FUTURE else "一〇一"}[phase]
	var width=minf(204.,size.x*.19)
	var at=Vector2(55.,size.y*.5-28)
	Shade.shade(self,Rect2(at-Vector2(9,32),Vector2(width,125)))
	draw_circle(at+Vector2(6,-7),5.,tint)
	word(Ink.BODY,at+Vector2(23,0),status,19,CREAM)
	word(Ink.INDEX,at+Vector2(0,59),content,48,tint,width)
	var length=width-16.
	for i in 30:
		var h=1.4 if i%5!=0 else 4.
		if phase=="play" and voice.playing and not wave.is_empty():
			var at_clip=voice.get_playback_position()/voice.stream.get_length()
			var b=roundi(at_clip*(wave.size()-1))+i-23
			if b>=0 and b<wave.size(): h+=wave[b]*10.
		elif phase=="wheel":
			var t=dial_angle(now)/Cast.travel(now.index)
			if float(i)/30.<t: h=6.
		elif phase=="verified" and i<cursor*30.: h=5.
		elif phase=="busy" and pilot.playing: h=7.
		var x=at.x+i*length/30.
		draw_line(Vector2(x,at.y+83-h),Vector2(x,at.y+83+h),Color(tint,.81),2.,true)

func _draw():
	if phase=="" or line==null: return
	if dragging(): highlight(finger,drag_angle,true)
	elif phase=="wheel": highlight(now.index,dial_angle(now),true)
	elif dial_ready() and selected>=0: highlight(selected,0.,false)
	display()
	if receipt!="" and size.x>=1070.:
		preload("res://scripts/campaign/repair_ticket.gd").remembered(self,receipt,Vector2(size.x-249.,size.y*.5-83.))
	var keys_at=hook.position if hook.visible else hang.position
	draw_style_box(mark,Rect2(keys_at-Vector2(4,0),hang.position+hang.size-keys_at+Vector2(8,0)))
	var left=Vector2(53,size.y-60.)
	if not caption.is_empty():
		var width=minf(size.x-70.,ceilf(Ink.BODY.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x)+52.)
		var strip=Rect2((size.x-width)*.5,size.y-173.,width,54.)
		draw_style_box(mark,strip)
		draw_line(strip.position+Vector2(1,4),strip.position+Vector2(1,50),SIGNAL,3.,true)
		word(Ink.BODY,strip.position+Vector2(12,34),caption,22,Ink.INK,width-24,HORIZONTAL_ALIGNMENT_CENTER)
	elif phase in ["ready","lift"] and now.prefix.is_empty():
		draw_style_box(mark,Rect2(left-Vector2(16,27),Vector2(307,54)))
		draw_arc(left+Vector2(13,0),12.,-.9*PI,.45*PI,29,LIT,2.4,true)
		draw_circle(left+Vector2(13,0),4.3,LIT)
		word(Ink.BODY,left+Vector2(39,6),"点按或拖动",19,CREAM)
		word(Ink.INDEX,left+Vector2(146,6),"0 – 9",20,LIT)
		word(Ink.BODY,left+Vector2(205,6),"数字键",18,CREAM)
