extends Control
## The handset stays on its hook. This is an intercom; the four spring
## contacts are in the room, and the desk itself is the hit surface.
const Voice=preload("res://scripts/dialogue/qwen_voice.gd")
const Words=preload("res://scripts/campaign/five_day_story_feedback.gd")
const Copper=preload("res://scripts/campaign/exchange_view.gd")
const FieldKey=preload("res://scripts/field_key.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Shade=preload("res://scripts/campaign/field_ink.gd")
const ECHO=Words.SPOKEN["D3-02/wheelchair"][1]
const MAKE=preload("res://assets/switchboard/detent.wav")
const BREAK=preload("res://assets/switchboard/pawl.wav")
const MINT=Color("91decc")
const HONEY=Color("ffbe77")
const THROW=.243
var ward
var c
var phone
var camera: Camera3D
var layer: CanvasLayer
var previous=true
var leave=FieldKey.new()
var head=FieldKey.new()
var raised=false
var hand=preload("res://scripts/campaign/switch_hand.gd").new()
var voice=Voice.new()
var snap=AudioStreamPlayer.new()
var tone=AudioStreamPlayer.new()
var selection=0
var number=0
var elapsed=0.
var age=0.
var status="calling"
var caption=""
var mark=StyleBoxFlat.new()

func open(owner_ward):
	ward=owner_ward; c=ward.c; phone=ward.phone
	name="WardExtension"
	previous=c.ui.visible
	c.services.notifications.clear_toast()
	c.game.ui_block=true
	c.game.pointer.suspend()
	c.ui.hide()
	camera=Camera3D.new(); camera.name="NurseStationCloseup"
	camera.cull_mask=1048571; camera.near=.012; camera.far=48.
	camera.environment=c.environment
	ward.props.add_child(camera)
	camera.global_transform=phone.view_pose(); camera.fov=phone.view_fov()
	camera.current=true
	layer=CanvasLayer.new(); layer.layer=121
	ward.props.add_child(layer)
	layer.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	theme=c.game.hud.theme
	accessibility_name="护士站内线。按四至七选线，或用方向键选择，回车呼叫。F 抬头或低头。"
	hand.fit(phone.get_node("IvoryExchange"),c.game.local_player.equipment)
	add_child(head)
	head.configure("F","抬头",glance)
	head.focus_mode=Control.FOCUS_NONE
	head.size=head.custom_minimum_size
	add_child(leave)
	leave.configure("Esc","离开",close)
	leave.focus_mode=Control.FOCUS_NONE
	leave.size=leave.custom_minimum_size
	resized.connect(place_exit)
	place_exit()
	add_child(voice)
	add_child(snap); snap.bus="SFX"; snap.volume_db=-13.
	add_child(tone); tone.stream=Copper.tone(); tone.bus="SFX"; tone.volume_db=-22.
	mark.bg_color=Color("101515ea")
	phone.set_state("calling",0,0)
	compose()

func place_exit():
	leave.position=size-leave.size-Vector2(34,29)
	head.position=leave.position-Vector2(head.size.x+10.,0.)

func glance():
	if ward==null or status=="down": return
	raised=not raised
	head.rename_verb("低头" if raised else "抬头")
	mouse_default_cursor_shape=CURSOR_ARROW
	if raised:
		var wall=ward.printed
		var center=wall.to_global(Vector3(0,.018,.026))
		# Look from the eye on the same side of the desk. No teleport
		# through a character, and no second picture on a HUD texture.
		var eye=c.game.local_player.camera.global_position
		camera.look_at_from_position(eye,center)
		camera.fov=clampf(rad_to_deg(2.*atan(.765/maxf(.1,eye.distance_to(center)))),18.,56.)
		hand.model.hide()
	else:
		camera.global_transform=phone.view_pose()
		camera.fov=phone.view_fov()
	queue_redraw()

func follow_key():
	if number==0 or raised: return
	var down=status=="down"
	var strength=clampf(elapsed/.091,0.,1.) if down else 1.-clampf(elapsed/.165,0.,1.)
	if strength<=0. and not hand.model.visible: return
	var cap=phone.keys[number]
	var touch=cap.position+Vector3(0,phone.Mold.CAP.y*.5-.0003,.003)
	hand.place(touch,strength,phone.Mold.BED)
	if down and strength>=.96 and phone.state!="down":
		phone.set_state("down",number,number)
		snap.stream=MAKE; snap.play()


func compose():
	if not raised and not c.five_day.tv.cinema.reduced:
		camera.fov=phone.view_fov()+5.4*(1.-smoothstep(0.,.242,age))

func close():
	if ward==null: return
	set_process(false); voice.stop(); tone.stop(); snap.stop()
	hand.remove()
	ward.extension_view=null
	if is_instance_valid(phone):
		phone.set_state("calling" if ward.line_live() else "done",0,0)
	if is_instance_valid(camera):
		if c.get_viewport().get_camera_3d()==camera and is_instance_valid(c.game.local_player):
			var eye=c.game.local_player.camera
			if is_instance_valid(eye) and eye.is_inside_tree(): eye.current=true
		camera.queue_free()
	if is_instance_valid(c.ui): c.ui.visible=previous
	c.game.ui_block=c.paused or c.failure or c.panel.visible or c.life_view.sleeping or not c.actions.talking.is_empty()
	if not c.game.ui_block: c.game.pointer.resume_from_ui()
	ward=null
	layer.hide(); layer.queue_free()

func key_input(event: InputEvent) -> bool:
	if event is InputEventMouse or event.is_action_pressed("fullscreen"): return false
	if not event is InputEventKey or not event.pressed or event.echo: return true
	var k=event.physical_keycode if event.physical_keycode else event.keycode
	if k in [KEY_ESCAPE,KEY_Q]:
		close()
	elif k==KEY_F: glance()
	elif raised: return true
	elif k in [KEY_LEFT,KEY_UP,KEY_A,KEY_W]:
		point(7 if selection<=4 else selection-1)
	elif k in [KEY_RIGHT,KEY_DOWN,KEY_D,KEY_S]:
		point(4 if selection<4 or selection>=7 else selection+1)
	elif k>=KEY_4 and k<=KEY_7: press(k-KEY_0)
	elif k>=KEY_KP_4 and k<=KEY_KP_7: press(k-KEY_KP_0)
	elif k in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE]: press(selection)
	return true

func _gui_input(event):
	if ward==null: return
	if event is InputEventMouseMotion:
		if raised: return
		point(phone.pick(camera,event.position))
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			accept_event()
			if raised: glance()
			else: close()
		elif event.button_index==MOUSE_BUTTON_LEFT and not raised:
			accept_event(); press(phone.pick(camera,event.position))

func point(n: int):
	if selection==n or status=="down": return
	selection=n
	mouse_default_cursor_shape=CURSOR_POINTING_HAND if n else CURSOR_ARROW
	phone.set_state(status,number,selection)
	queue_redraw()

func press(n: int):
	if n<4 or n>7 or status=="down" or ward==null or raised: return
	voice.stop(); tone.stop()
	number=n; selection=n; status="down"; elapsed=0.; caption=""
	phone.set_state("reaching",n,n); queue_redraw()

func connected():
	if number==6:
		# Only the marked ward can reach the ordinary station transaction.
		# The reply, its speaker, and the team's receipt come from the host.
		var chapter=c
		ward.printed.reveal()
		close()
		# The physical line stops ringing at contact. The host still owns
		# the answer; a rejected call rings again on the next snapshot.
		phone.set_state("done",0,0)
		chapter.request("five_act","D3-02/extension/06","hospital_phone")
		return
	status="answer"; elapsed=0.
	phone.set_state(status,number,selection)
	if number==7:
		# The cut-off circuit plays the OUTSIDE take verbatim. It is not the
		# patient, and hearing it is not a valid check of his wife's ward.
		voice.play_line(ECHO[0],ECHO[1]); caption=ECHO[1]
		ward.printed.reveal()
	else:
		tone.play()
	queue_redraw()

func _process(delta: float):
	if ward==null: return
	var pawn=c.game.local_player
	if not is_instance_valid(pawn) or c.failure or c.paused or c.panel.visible or not ward.line_live() or pawn.downed or pawn.captured or not c.Reach.accessible(pawn,c.targets.five_medical_phone):
		close(); return
	if age<.26:
		age+=delta; compose()
	elapsed+=delta
	follow_key()
	if status=="down" and elapsed>=THROW:
		connected(); return
	if status!="answer": return
	if number==7:
		if voice.active or elapsed<2.85: return
	else:
		var buzz=fmod(elapsed,.436)<.218
		if tone.playing!=buzz: tone.playing=buzz
		if elapsed<.875: return
	tone.stop()
	snap.stream=BREAK; snap.play()
	hand.model.hide()
	status="calling"; number=0; caption=""
	phone.set_state(status,number,selection)
	queue_redraw()

func _draw():
	if ward==null: return
	draw_style_box(mark,Rect2(leave.position,leave.size))
	draw_style_box(mark,Rect2(head.position,head.size))
	var tone_color=HONEY if number!=6 else MINT
	var base=Vector2(43,size.y-56)
	var line="护士站" if raised else "按门牌选线"
	if number: line="正在接通" if status=="down" else "通话中" if number==7 else "占线"
	Shade.shade(self,Rect2(base-Vector2(10,25),Vector2(237,50)))
	var key="04 – 07" if not number else "0%d"%number
	draw_string(Ink.INDEX,base+Vector2(0,10),key,HORIZONTAL_ALIGNMENT_LEFT,93,27,tone_color)
	draw_string(Ink.BODY,base+Vector2(91,8),line,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Ink.INK)
	if not caption.is_empty():
		var width=ceilf(Ink.BODY.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x)+40.
		var strip=Rect2((size.x-width)*.5,size.y-156.,width,56.)
		draw_style_box(mark,strip)
		draw_line(strip.position+Vector2(1,4),strip.position+Vector2(1,52),tone_color,3.,true)
		draw_string(Ink.BODY,strip.position+Vector2(0,36),caption,HORIZONTAL_ALIGNMENT_CENTER,width,23,Ink.INK)
