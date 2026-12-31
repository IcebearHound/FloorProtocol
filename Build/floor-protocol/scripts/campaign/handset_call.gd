extends Control
## A single receiver on Home, in Records, and on the live call. No timer here
## writes story state. A real conversation or callback still owns every fact.
const Ink=preload("res://scripts/registry_skin.gd")
const Portrait=preload("res://scripts/campaign/person_portrait.gd")
const Speech=preload("res://scripts/dialogue/story_speech_sequence.gd")
const Call=preload("res://scripts/campaign/five_day_community_call.gd")
const MINT=Color("97ddc3")
const AMBER=Color("ffbc85")
const DIM=Color("b4baba")
const BLACK=Color("111b1b")
const CONTACTS={
	"D1-01/callback":["物业值班室","维修预约","物业值班员"],
	"D1-02/private_call":["张阿姨","私人号码 · 听筒","张阿姨"],
	"D1-04/incoming":["陌生来电","未存入通讯录",""],
	"D1-04/callback":["社区值守","通讯录 · 原号码","社区值守"],
	"D2-01/station":["槐荫快递站","配送单号","配送"],
	"D2-04/call":["周师傅","来电 · 103 室","周师傅"],
	"D2-04/onsite":["周师傅","后巷照明 · 103 室","周师傅"],
	"D3-01/hospital":["医院总机","转护士站","林护士"],
	"D4-01/callback":["社区值守","入户检查","社区值守"],
	"D4-02/route":["社区值守","巡查路线","社区值守"]
}
const RECEIVER="""<svg xmlns="http://www.w3.org/2000/svg" width="80" height="80" viewBox="0 0 40 40">
<path fill="#112623" d="M7.2 3.6c2.4-1.7 5-1 6.1 1.4l3 6.4c.6 1.4.4 2.7-.7 3.8l-2.7 2.7c2 4 5.3 7.4 9.4 9.4l2.7-2.7c1.1-1.1 2.4-1.4 3.8-.7l6.4 3c2.3 1 2.9 3.6 1.4 6.1l-1.9 2.6c-1.5 2-4.8 2.4-8.7 1.1C15.9 33.4 6.8 24.1 3.4 14 2.1 10.2 2.5 6.8 4.6 5.4Z"/></svg>"""
static var glyph: ImageTexture

static func receiver_mark() -> ImageTexture:
	if not glyph:
		var image=Image.new()
		if image.load_svg_from_string(RECEIVER)==OK: glyph=ImageTexture.create_from_image(image)
	return glyph

var phone
var key=""
var person: Array
var portrait: Control
var button: Button
var full=false
var ringing=false
var live=false
var waiting=false
var complete=false
var mine=false
var online=false
var incident=""
var verb=""
var signal_time=0.
var ticker=0.
var speaking=0
var digits=""
var lit=0

func setup(handset,entry: String,task: Dictionary,expanded: bool):
	phone=handset; key=entry; full=expanded
	var c=phone.c
	var call=c.public.five_day.world.get("community_call",{}) if key.begins_with("D1-04/") else {}
	var phase=call.get("phase","idle")
	live=phase in ["incoming","callback"]
	complete=phase=="complete"
	waiting=phase=="await_callback"
	ringing=not live and key in ["D1-04/incoming","D2-04/call"]
	person=CONTACTS[key]
	# The reference is heard at the end of the incoming call, not on answer.
	if waiting or phase=="callback" or complete: incident=call.get("incident","")
	name="HandsetCall"
	custom_minimum_size.y=505 if full else 98
	size_flags_horizontal=SIZE_EXPAND_FILL
	mouse_filter=MOUSE_FILTER_IGNORE
	if not person[2].is_empty():
		var side=132 if full else 62
		portrait=Control.new(); portrait.size=Vector2.ONE*side
		portrait.mouse_filter=MOUSE_FILTER_IGNORE; add_child(portrait)
		portrait.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
		portrait.draw.connect(mask_face)
		var photo=Portrait.add(portrait,Portrait.skin_for(person[2]),side)
		photo.size=portrait.size; photo.mouse_filter=MOUSE_FILTER_IGNORE
	receiver_mark()
	button=Button.new(); button.name="CallReceiver"; add_child(button)
	button.flat=true
	for state in ["normal","hover","focus","pressed","disabled"]:
		button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	button.pressed.connect(activate)
	button.mouse_entered.connect(queue_redraw); button.mouse_exited.connect(queue_redraw)
	button.focus_entered.connect(queue_redraw); button.focus_exited.connect(queue_redraw)
	button.button_down.connect(queue_redraw); button.button_up.connect(queue_redraw)
	sync_receiver()
	if not live: button.accessibility_name=task.get("title",verb)
	resized.connect(layout)
	layout()
	set_process(live or ringing)
	queue_redraw()

func caller_present(call: Dictionary) -> bool:
	# Match the host's handoff guard, using the published roster on a guest.
	var c=phone.c; var id=int(call.get("owner",0))
	var members=c.public.get("physical_items",{}).get("members",{})
	var token=str(c.member_tokens.get(id,"")) if c.game.authority else str(members.get(str(id),""))
	return token.length()==64 and token==call.get("token","") and c.five_day.community_call.connected(id)

func sync_receiver():
	# Battery, charging and airplane mode arrive independently of story revisions.
	var c=phone.c
	var call=c.public.get("five_day",{}).get("world",{}).get("community_call",{}) if live else {}
	var stale=live and call.get("phase","")!=key.get_slice("/",1)
	var linked=live and not stale and caller_present(call)
	mine=linked and int(call.owner)==c.game.multiplayer.get_unique_id()
	var busy=linked and not mine
	online=c.phone_power.voice_online()
	var action="接听" if ringing else "回拨" if waiting or key=="D2-04/onsite" else "拨打"
	if live: action="返回通话" if mine else "通话中" if busy else "接续"
	if complete: action="去商店"
	elif not online: action="无信号"
	var disabled=stale or busy or (not online and not complete)
	var show_action=not stale and not (full and linked)
	if action==verb and disabled==button.disabled and show_action==button.visible: return
	verb=action
	button.accessibility_name=verb
	button.disabled=disabled
	button.mouse_default_cursor_shape=CURSOR_ARROW if disabled else CURSOR_POINTING_HAND
	button.visible=show_action

func mask_face():
	portrait.draw_circle(portrait.size*.5,portrait.size.x*.5,Color.WHITE,true,-1,true)

func center() -> Vector2:
	return Vector2(size.x*.5,126) if full else Vector2(53,size.y*.5)

func layout():
	if portrait: portrait.position=(center()-portrait.size*.5).round()
	button.size=Vector2(254,68) if full else size
	button.position=Vector2((size.x-button.size.x)*.5,402) if full else Vector2.ZERO
	queue_redraw()

func activate():
	if not is_visible_in_tree(): return
	if live: sync_receiver()
	if not button.visible or button.disabled: return
	var c=phone.c
	if c.paused or c.failure or c.modal_key!="handbook" or not c.game.pointer.focused: return
	if complete:
		phone.apps.store_section="商城"; phone.open("shop"); return
	if not c.phone_power.voice_online(): return
	if key.begins_with("D1-04/"):
		# Rejoining the view must not make another call or skip a line.
		if c.handbook.page!="call": phone.open("call",false)
		if mine: return
	else:
		# Hold it to the ear. The caller can still see the person outside.
		c.close_panel()
	c.request("five_phone",key,"phone")

func _process(delta: float):
	if not is_visible_in_tree(): return
	ticker+=delta
	if ticker<.05: return
	signal_time=Time.get_ticks_msec()*.001; ticker=0
	speaking=0; digits=""; lit=0
	if live: sync_receiver()
	if live and mine:
		var audio=phone.c.dialogue_audio
		var row=audio.current
		if Call.caption_allowed(phone.c,row):
			speaking=1 if row.get("voice_source","")=="phone" else -1
			if full and speaking>0:
				digits=Speech.incident_digits(row.speaker,row.text)
				if not digits.is_empty(): lit=read_head(audio.current_voice)
	queue_redraw()

# Follow the actual playlist, including repeated digits and asynchronous
# loads. A missing clip still leaves the whole reference readable.
func read_head(voice) -> int:
	if not is_instance_valid(voice) or not voice.active: return 4
	var player=voice.player
	if not player.playing or not player.stream is AudioStreamPlaylist: return 0
	var elapsed=player.get_playback_position()
	for i in 4:
		elapsed-=player.stream.get_list_stream(i).get_length()
		if elapsed<0: return i+1
	return 4

func readout():
	var left=size.x*.5-120.
	var comparison=not incident.is_empty()
	var tint=MINT if comparison else AMBER
	if not comparison: line(Vector2(0,345),"受理号     HY-D1",19,DIM,size.x)
	for i in 4:
		var slot=Rect2(left+i*62,370,54,66)
		var on=i<lit
		var cursor=i==lit-1
		capsule(slot,7,Color(tint,.17 if cursor else .06),Color(tint,.75 if cursor else .17))
		if on: line(slot.position+Vector2(0,46),digits[i],35,tint,slot.size.x)
		else: draw_line(slot.position+Vector2(20,34),slot.position+Vector2(34,34),Color(tint,.42),2)
		if comparison and on and incident.right(4)[i]==digits[i]:
			draw_line(slot.position+Vector2(9,64),slot.position+Vector2(45,64),MINT,3)
	line(Vector2(0,474),"原号码复述" if comparison else "来电报号",17,tint,size.x)

func line(at: Vector2,s: String,px: int,ink: Color,width: float,alignment=HORIZONTAL_ALIGNMENT_CENTER):
	draw_string(Ink.BODY,at,s,alignment,width,px,ink)

func capsule(rect: Rect2,radius: int,tint: Color,border: Color=Color.TRANSPARENT):
	var box=StyleBoxFlat.new()
	box.bg_color=tint; box.set_corner_radius_all(radius)
	if border.a>0: box.set_border_width_all(1); box.border_color=border
	draw_style_box(box,rect)

func waveform(at: Vector2):
	var color=MINT if speaking>0 else AMBER if speaking<0 else DIM
	for i in range(-15,16):
		var amplitude=(.5+.5*cos(i*.18))*absf(sin(i*2.43+signal_time*8))*absf(cos(i*.72+signal_time*3))
		var h=1.5+amplitude*19. if speaking else 1.5
		var x=at.x+i*8.
		draw_line(Vector2(x,at.y-h),Vector2(x,at.y+h),color,3,true)

func _draw():
	if not button: return
	var hot=button.visible and not button.disabled and (button.is_hovered() or button.has_focus())
	var tone=DIM if button.disabled else AMBER if ringing else MINT
	var at=center()
	if not full:
		capsule(Rect2(Vector2.ZERO,size),18,Color("223532") if hot else Color("1d2929"),tone if hot else Color(tone,.27))
	var radius=72. if full else 32.
	draw_circle(at,radius,Color("243233"),true,-1,true)
	if ringing and online:
		var wave=fmod(signal_time,1.6)/1.6
		draw_circle(at,radius+3+wave*13,Color(tone,(1.-wave)*.7),false,2,true)
	if not portrait:
		draw_circle(at,radius-3,Color("372e29"),true,-1,true)
		line(at+Vector2(-radius,radius*.39),"?",int(radius*1.13),AMBER,radius*2)
	draw_circle(at,radius+1,Color(tone,.55),false,1.5,true)
	if full:
		var status="通话结束" if complete else "正在通话" if live and mine else "同伴通话中" if live else "用已存号码回拨" if waiting else "来电"
		if live and button.visible: status="通话中断"
		if not live and not ringing and not waiting and not complete: status="通讯录"
		if not online and not complete: status="无信号"
		line(Vector2(0,27),status,18,tone,size.x)
		line(Vector2(0,246),person[0],32,Ink.INK,size.x)
		line(Vector2(0,280),person[1],18,DIM,size.x)
		if not incident.is_empty():
			var stamp="受理号    "+incident
			line(Vector2(0,345),stamp,21,AMBER,size.x)
		if not button.visible:
			if not digits.is_empty():
				readout(); return
			waveform(Vector2(at.x,400))
			if speaking: line(Vector2(0,465),"对方" if speaking>0 else "你",17,MINT if speaking>0 else AMBER,size.x)
			return
		var rect=Rect2(button.position,button.size)
		var fill=MINT if not button.disabled else DIM
		if hot: fill=fill.lightened(.2)
		capsule(rect,34,fill)
		if not complete:
			draw_texture_rect(glyph,Rect2(rect.position+Vector2(26,19),Vector2(30,30)),false)
		var action="挂断并回拨" if waiting and online else verb
		line(rect.position+Vector2(0,43),action,22,BLACK,rect.size.x)
		if not button.disabled:
			var cap=Rect2(rect.end-Vector2(48,48),Vector2(28,28))
			draw_rect(cap,Color(BLACK,.68),false,1.5)
			line(cap.position+Vector2(0,21),"E",17,BLACK,28)
		return
	var note=person[1]
	if live: note="通话中" if mine else "同伴正在接听" if button.disabled else "通话中断"
	if waiting: note="挂断后拨原号码"
	if not online: note="请检查飞行模式"
	var x=103.
	var reach=size.x-x-114
	line(Vector2(x,44),person[0],22,Ink.INK,reach,HORIZONTAL_ALIGNMENT_LEFT)
	line(Vector2(x,72),note,16,DIM,reach,HORIZONTAL_ALIGNMENT_LEFT)
	var pos=Vector2(size.x-56,49)
	var fill=MINT if not button.disabled else DIM
	draw_circle(pos-Vector2(0,11),23 if not hot else 25,fill,true,-1,true)
	draw_texture_rect(glyph,Rect2(pos-Vector2(12,23),Vector2(24,24)),false)
	line(pos+Vector2(-51,32),verb if button.disabled else "E  "+verb,15,fill,102)
