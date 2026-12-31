extends "res://scripts/campaign/last_negative.gd"
## A local, disposable projection. No RPC, lookup of a live passenger, timer,
## save mutation or change of phase. A caller may discard its entire parent.
const PLATES={
	"early":["platform","register","impact"], "companion":["pulse","double"],
	"south":["exit","register"], "erased":["erased"], "standin":["home"],
	"off_duty":["dawn","office","lit","unlit","door"]
}
const TITLES=preload("res://scripts/campaign/facility_closeout.gd").TITLES
signal cut_bed
# Time on the negative stops on each of these frames. Ambient light, rain,
# pulse of the phone and the physical skip control keep running on wall time.
const STOPS={
	"south":[[5.9,"翻回昨天",Vector2(1193,690)]],
	"erased":[[5.15,"拨给周师傅",Vector2(1136,626)]],
	"standin":[[3.7,"摸摸它",Vector2(911,458)]],
	"off_duty":[[6.6,"写下「离岗」",Vector2(576,487)],[10.1,"关灯",Vector2(1198,343)],[11.2,"关门",Vector2(676,482)]]
}
const LENGTH={"early":11.6,"companion":11.4,"south":12.2,"erased":13.8,"standin":13.6,"off_duty":19.3}
const KNOCKS=[13.18,13.78,14.38]
const HERE=[.36,1.18,2.,2.36,3.18,4.,4.36]
const THERE=[.57,1.35,2.09,2.42,3.18,4.,4.36]
const HOLD=.7
const CUES={
	"early":[[.07,"radio",-16],[3.43,"step_heavy",-9,.75],[4.41,"desk_paper",-17],[7.17,"foil_press",-7,.73],[7.19,"door_knock",-16,.74]],
	"companion":[[4.88,"metro_depart",-17],[6.81,"rain_tap",-16]],
	"south":[[.22,"step",-16],[.86,"step",-16,.95],[1.43,"step",-17],[2.03,"step",-18,.94],[3.56,"desk_paper",-14]],
	"erased":[[.18,"desk_paper",-17],[1.33,"scanner",-19,.81],[5.23,"handset",-19]],
	"standin":[[.12,"drawer_catch",-14,.8],[1.51,"battery_insert",-20],[4.44,"step",-15,.79],[5.42,"step",-15,.74]],
	"off_duty":[[.08,"metro_depart",-21],[4.25,"desk_mug",-17],[7.21,"desk_pen",-17,.78],[8.47,"desk_chair",-19],[12.07,"drawer_catch",-14,.87]]
}

var hud
var finale=""
var title=""
var subject=""
var band=""
var handover=""
var lead=0.
var finish: Callable
var t=0.
var ambience=0.
var waiting=false
var action=0
var knocks=0
var holding=false
var skipped=0.
var pad=false
var twin="double"

func install(h,parent: Control,page: Dictionary,done: Callable):
	hud=h; finish=done
	finale=page.finale
	title=page.get("finale_title",TITLES[finale])
	subject=str(page.get("subject","")).strip_edges()
	band=str(page.get("serial","腕带"))
	if subject.is_empty(): subject="值班员"
	if finale=="companion" and str(page.get("appearance","")).to_lower().contains("female"):
		twin="double_bob"
		negatives(["pulse",twin])
	elif finale=="off_duty" and page.get("keepsake") in ["seam","window"]:
		handover="stitches" if page.keepsake=="seam" else "signature"
		negatives(PLATES[finale]+[handover])
		# A private shot from the staff carriage precedes the full train reel.
		lead=3.85
		t=-lead
	else: negatives(PLATES[finale])
	name="LastShiftFilm"
	accessibility_name=title+"。长按 Esc 跳过。"
	size=Frame.REFERENCE
	focus_mode=FOCUS_ALL
	process_mode=PROCESS_MODE_ALWAYS
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_to_group("last_shift_film")
	parent.add_child(self)
	if finale=="early":
		tree_exiting.connect(func(): cut_bed.emit(),CONNECT_ONE_SHOT)
	pad=Pad.active
	grab_focus()

func playing() -> bool:
	return not is_queued_for_deletion() and is_visible_in_tree() and not get_parent().is_queued_for_deletion()

func close():
	if not playing(): return
	set_process_input(false)
	hide()
	queue_free()
	if finish.is_valid(): finish.call()

func _input(event: InputEvent):
	if not playing() or not hud.game.pointer.owns_focus(): return
	var skip=false
	var use=false
	if event is InputEventKey:
		if event.is_action("fullscreen") or event.alt_pressed or event.is_command_or_control_pressed(): return
		skip=event.is_action("pause") or event.keycode==KEY_ESCAPE
		use=event.is_action("ui_accept")
		if not event.has_meta(&"field_pad"): pad=false
	elif event is InputEventMouseButton:
		skip=event.button_index==MOUSE_BUTTON_RIGHT
		use=event.button_index==MOUSE_BUTTON_LEFT
		pad=Pad.active
	elif event is InputEventJoypadButton:
		# Let already bound releases drain through FieldPad.
		if not event.pressed and not holding: return
		skip=event.button_index in [JOY_BUTTON_B,JOY_BUTTON_START]
		use=event.button_index==JOY_BUTTON_A
		pad=true
	elif event is InputEventScreenTouch:
		use=true
	else: return
	get_viewport().set_input_as_handled()
	if event.is_echo(): return
	if skip:
		holding=event.is_pressed()
		if not holding: skipped=0.
	elif use and event.is_pressed() and waiting and not holding:
		perform()

func perform():
	var sounds={"south":"desk_paper","erased":"click","standin":"cloth"}
	var key=["desk_pen","switch","door"][action] if finale=="off_duty" else sounds[finale]
	hud.game.sound.effect(key,-14,.88,tree_exiting)
	action+=1
	waiting=false
	accessibility_name=title
	mouse_default_cursor_shape=CURSOR_ARROW

func _process(delta: float):
	if not playing(): return
	if not hud.game.pointer.owns_focus():
		holding=false; skipped=0.
		return
	var step=minf(.1,delta)
	ambience+=step
	if holding:
		skipped+=step
		if skipped>=HOLD:
			close()
			return
	if not waiting:
		var before=t
		t+=step
		var stops=STOPS.get(finale,[])
		if action<stops.size() and t>=stops[action][0]:
			t=stops[action][0]
			waiting=true
			mouse_default_cursor_shape=CURSOR_POINTING_HAND
			accessibility_name=stops[action][1]+"。点击或按回车。"
		if t>=LENGTH[finale]:
			close()
			return
		soundtrack(before)
	queue_redraw()

func soundtrack(before: float):
	for cue in CUES[finale]:
		if before<cue[0] and t>=cue[0]:
			hud.game.sound.effect(cue[1],cue[2],cue[3] if cue.size()==4 else 1.,tree_exiting)
	if finale=="early":
		if before<.22 and t>=.22: hud.game.sound.effect("metro_arrival",-19,1.25,cut_bed)
		if before<3.43 and t>=3.43: cut_bed.emit()
	elif finale=="companion":
		for beat in HERE:
			if before<beat and t>=beat: hud.game.sound.effect("heart",-13,.91,tree_exiting)
		for beat in THERE:
			if before<beat and t>=beat: hud.game.sound.effect("locker_tap",-19,1.06,tree_exiting)
	elif finale=="off_duty":
		if before< -2.74 and t>=-2.74:
			hud.game.sound.effect("cloth" if handover=="stitches" else "rain_tap",-15,.87,tree_exiting)
		# A single hit per sample. The desk_knock sample itself has two hits.
		for beat in KNOCKS:
			if before<beat and t>=beat:
				knocks+=1
				hud.game.sound.effect("door_knock",-12,1.-knocks*.045,tree_exiting)

func _draw():
	if art.is_empty(): return
	expose()
	match finale:
		"early": empty_stop()
		"companion": other_side()
		"south": yesterday()
		"erased": no_name()
		"standin": double_shift()
		"off_duty": close_office()
	frame()
	if waiting:
		var stop=STOPS[finale][action]
		invite(stop[1],stop[2])
	veil(1.-smoothstep(.0,.54,t+lead))
	var left=LENGTH[finale]-t
	veil(1.-smoothstep(1.92,2.85,left))
	if left<2.12:
		var ink=smoothstep(0.,.48,left)*(1.-smoothstep(1.44,2.12,left))
		letter(Vector2(836,487),title,78,Color(MILK,ink),PEN,true)
		draw_line(Vector2(817,552),Vector2(855,552),Color("d74c32",ink),4.)
	if skipped>0. or (t+lead>.56 and t+lead<3. and not waiting) or waiting:
		var hint="长按 B 跳过" if pad else "长按 Esc 跳过"
		var at=Vector2(1531,884)
		halo(at,Vector2(211,88),Color(DARK,.82))
		letter(at+Vector2(0,8),hint,21,Color(MILK,.85),TYPE,true)
		if holding:
			draw_line(at+Vector2(-68,23),at+Vector2(-68+136.*skipped/HOLD,23),HONEY,3.)
	matte()

func invite(words: String,at: Vector2):
	var pulse=fposmod(ambience*.64,1.)
	draw_arc(at,33.+pulse*22.,0.,TAU,64,Color(HONEY,(1.-pulse)*.83),2.8,true)
	draw_circle(at,9.,Color(DARK,.69),true,-1.,true)
	draw_circle(at,5.,MILK,true,-1.,true)
	draw_texture_rect(shade,Rect2(0,666,1672,275),false,Color(1.,1.,1.,.86))
	var width=TYPE.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,30).x
	var center=Vector2(805-width*.5,842)
	draw_arc(center,24.,0.,TAU,61,HONEY,2.,true)
	if pad: letter(center+Vector2(0,9),"A",25,HONEY,TYPE,true)
	else: draw_texture_rect(preload("res://scripts/action_ui.gd").glyph(&"mouse_left"),Rect2(center-Vector2(16,16),Vector2(32,32)),false,HONEY)
	letter(center+Vector2(46,11),words,30,MILK)

func hold_line(words: String,start: float,end: float,who=""):
	voice(words,smoothstep(start,start+.25,t)*(1.-smoothstep(end-.32,end,t)),who)

func page_head(header: String):
	letter(Vector2(340,294),header,49,INK,PEN)
	draw_line(Vector2(341,315),Vector2(896,315),Color(INK,.54),2.3)

func empty_stop():
	if t<4.3:
		var u=smoothstep(.0,3.56,t)
		frame(1.16-.13*u,Vector2(1278,201),Vector2(0,7.*sin(2.*t)))
		shot("platform")
		for i in 3:
			var a=fposmod((t+i*.59)*.67,1.)
			place(Vector2(605+i*61,692+i*22),0.,Vector2(1.,.18))
			draw_arc(Vector2.ZERO,72.*a,0.,TAU,55,Color(BLUE,.72*(1.-a)),2.4,true)
		frame()
		hold_line("请前往二号站台。",.48,3.03,"站内广播")
		# At floor level the PA cuts to two blades of light, then nothing.
		var height=472.*smoothstep(3.1,3.77,t)
		draw_rect(Rect2(0,0,1672,height),DARK)
		draw_rect(Rect2(0,941-height,1672,height),DARK)
		return
	var impact=t-7.17
	var shake=9.*exp(-absf(impact)*16.)
	frame(1.03+.12*smoothstep(4.3,8.8,t),Vector2(891,469),Vector2(0,shake))
	shot("impact" if impact>=-.046 and impact<.41 else "register")
	page_head("入 住 登 记")
	letter(Vector2(344,439),"姓名",34,INK)
	name_on_paper(Vector2(504,440),subject,386.)
	letter(Vector2(344,577),"本人到场，核验无误。",35,INK,PEN)
	impression(Vector2(1024,536),"入住",impact-.41)
	frame()
	veil(1.-smoothstep(4.3,4.75,t))
	hold_line("本次乘客已全部到站。",7.68,9.99,"站内广播")

func rhythm(track: Array,base: float,color: Color):
	var points=PackedVector2Array()
	for i in 201:
		var h=0.
		var age=t-2.12+i*.0106
		for beat in track:
			var x=age-beat
			h+=-54.*exp(-absf(x)*52.)+21.*exp(-absf(x-.04)*59.)-9.*exp(-absf(x-.14)*42.)
		points.append(Vector2(537+i*3.,base+h))
	draw_polyline(points,color,2.6,true)
	draw_circle(points[-1],4.,color,true,-1.,true)

func other_side():
	if t<4.86:
		var sync=smoothstep(1.6,4.43,t)
		frame(1.07+.18*sync,Vector2(899,475))
		shot("pulse")
		frame()
		draw_texture_rect(shade,Rect2(0,480,1672,461),false)
		rhythm(THERE,716.+44.*sync,HONEY)
		rhythm(HERE,804.-44.*sync,Color(BLUE,.89))
		letter(Vector2(447,724),"她",28,Color(HONEY,1.-sync),PEN)
		letter(Vector2(435,813),band,27,Color(BLUE,1.-sync),TYPE,true)
		veil(smoothstep(4.46,4.86,t))
		hold_line("别紧张。我跟着你。",2.44,4.61)
	else:
		var reveal=smoothstep(4.95,7.86,t)
		frame(lerpf(1.87,1.,reveal),Vector2(91,412))
		shot(twin)
		rain(t,Rect2(584,49,1018,667))
		frame()
		veil(1.-smoothstep(4.86,5.31,t))
		hold_line("林护士还在站台上。",5.32,7.73)

func yesterday():
	if t<3.55:
		frame(1.+.091*smoothstep(0.,3.55,t),Vector2(1208,188))
		shot("exit")
		rain(t,Rect2(648,233,434,450))
		frame()
		veil(smoothstep(3.,3.55,t),MILK)
		return
	frame(1.035)
	shot("register")
	page_head("南出口     /     到站登记")
	var past=smoothstep(5.9,6.63,t)
	letter(Vector2(343,485),"昨日" if past>.46 else "今日",35,INK)
	if past>.46:
		name_on_paper(Vector2(518,483),subject,386.)
		impression(Vector2(1072,472),"已到",t-6.19)
	if past>0. and past<1.:
		var y=lerpf(868.,124.,past)
		draw_texture_rect(shade,Rect2(172,y-105,1256,105),false,Color(1.,1.,1.,.4))
		draw_line(Vector2(172,y),Vector2(1428,y),MILK,13.,true)
	frame()
	veil(1.-smoothstep(3.55,4.,t),MILK)
	hold_line("你怎么又回来了？",6.92,9.7,"登记处")

func no_name():
	var pull=smoothstep(0.,2.35,t)
	frame(1.74-.74*pull,Vector2(274,534))
	shot("erased")
	name_on_paper(Vector2(205,773),subject,242.,1.-smoothstep(.54,1.34,t),-.23)
	place(Vector2(553,378),-.21)
	letter(Vector2.ZERO,"B4   /   底联",34,INK,PEN)
	letter(Vector2(0,72),"已抽回",40,INK,PEN)
	place()
	impression(Vector2(315,636),"失效",t-1.32)
	if t>1.75: handset("周师傅",t-5.15 if action>0 else -1.,ambience,t)
	frame()
	hold_line("老周，是我。",5.88,7.75)
	hold_line("……您哪位？",8.45,11.1,"周师傅")

func double_shift():
	var u=smoothstep(3.81,7.06,t)
	frame(1.71-.68*u,Vector2(1498-1450.*u,648.-594.*u))
	shot("home")
	var lit=.44+.34*sin(ambience*3.6)
	halo(Vector2(1132,783),Vector2(91,58),Color("ffab40",lit))
	if t>3.73:
		var eye=Vector2(1152,531)
		halo(eye,Vector2(38,38),Color("fa8741",.29+.17*sin(t*5.)))
		draw_circle(eye,4.3,HONEY,true,-1.,true)
	frame()
	hold_line("三天后，家里的灯还亮着。",.41,3.49)
	hold_line("回来了？",5.05,7.21,"楼上，是我的声音。")
	hold_line("我还以为今天又得替你值班。",7.38,10.99)

func close_office():
	if t<0.:
		var tilt=smoothstep(-lead,-.28,t)
		var focus=Vector2(711,724) if handover=="stitches" else Vector2(440,492)
		frame(1.08+.09*tilt,Vector2(1192,236).lerp(focus,tilt),Vector2(0,sin(t*4.)*1.7))
		shot(handover)
		rain(t+lead,Rect2(168,50,528,326))
		frame()
		veil(smoothstep(-.41,0.,t))
	elif t<4.:
		frame(1.08-.06*smoothstep(.0,4.,t),Vector2(1412,321),Vector2(0,sin(t*4.)*2.))
		shot("dawn")
		rain(t,Rect2(412,56,1153,617))
		halo(Vector2(1081,317),Vector2(430,289),Color(HONEY,.22+.075*sin(t*1.8)))
		frame()
		if lead>0.: veil(1.-smoothstep(0.,.37,t))
		veil(smoothstep(3.35,4.,t),MILK)
	elif t<8.56:
		frame(1.48-.48*smoothstep(4.,6.6,t),Vector2(1496,469))
		shot("office")
		letter(Vector2(235,334),"七 楼 值 班 室",51,INK,PEN)
		name_on_paper(Vector2(235,440),subject,539.)
		if action>0: sign_out(Vector2(495,460),(t-6.6)/1.33)
		motes(ambience,Rect2(154,78,776,594))
		frame()
		veil(1.-smoothstep(4.,4.43,t),MILK)
		hold_line("茶凉了。",4.47,6.29)
		veil(smoothstep(8.2,8.56,t))
	else:
		var dark=smoothstep(10.1,10.31,t)
		shot("unlit")
		if dark<1.:
			shot("lit",Color(1.,1.,1.,1.-dark))
			motes(ambience,Rect2(692,225,322,379))
		var shut=smoothstep(11.2,12.07,t)
		var jolt=0.
		for k in KNOCKS:
			if t>=k:
				jolt-=3.8*exp(-16.*(t-k))
				# Dust falls from the jamb once per audible knock. An ending
				# at zero SFX volume should keep the same final pause.
				for i in 10:
					var age=t-k-.019*i
					if age<0. or age>1.08: continue
					var grain=Vector2(1096.+32.*sin(i+k)+age*24.,140.+i*12.+231.*age*age)
					draw_circle(grain,1.56,Color(MILK,.73*(1.-age/1.08)),true,-1.,true)
		door(1.38*(1.-shut),jolt)
		veil(1.-smoothstep(8.56,9.1,t))
