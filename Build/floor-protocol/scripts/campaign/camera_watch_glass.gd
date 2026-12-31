extends Control
## Glass, not a second camera: use the same live SubViewportTexture at its
## native aspect ratio. Never draw a clue on an archive or on a lost signal.
const Ink=preload("res://scripts/registry_skin.gd")
const Shift=preload("res://scripts/campaign/camera_watch_shift.gd")
const Posts=preload("res://scripts/campaign/camera_watch_posts.gd")
const Relay=preload("res://scripts/campaign/camera_watch_relay.gd")
const Flow=preload("res://scripts/campaign/camera_watch_flow.gd")
const BRASS=Color("ffcf85")
const MINT=Color("a5f5d7")
const BONE=Color("ecf6ee")
const BLOOD=Color("ff8975")
const INK=Color(.018,.046,.055,.90)
var c
var glass: TextureRect
var keys=[]
var peer=""
var route=""
var stamp=-1
var echo=""
var previous=""
var last_posts={}
var sweep=[]
var celebrate=""
var until=0.
var caption=""
var title=""
var count=""
var hue=MINT
var ratio=0.
var dial=-2.
var actions=[]
var crew=[]
var hand=false

func install(chapter):
	c=chapter; name="WatchGlass"
	peer=str(c.game.multiplayer.get_unique_id())
	mouse_filter=MOUSE_FILTER_IGNORE
	clip_contents=true
	glass=TextureRect.new(); glass.name="LiveGlass"
	glass.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	glass.mouse_filter=MOUSE_FILTER_IGNORE
	glass.material=ShaderMaterial.new()
	glass.material.shader=preload("res://shaders/camera_watch_glass.gdshader")
	glass.material.set_shader_parameter("print_map",preload("res://assets/ui/registry/rain/palm.png"))
	glass.material.set_shader_parameter("raincoat",preload("res://assets/ui/registry/rain/visitor.png"))
	add_child(glass); glass.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	glass.show_behind_parent=true
	for i in 2:
		var key=Button.new(); key.name="WatchKey"+str(i)
		key.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		key.add_theme_font_override("font",Ink.BODY)
		key.add_theme_font_size_override("font_size",19)
		for state in ["normal","hover","pressed","focus","hover_pressed"]:
			var box=StyleBoxFlat.new()
			box.bg_color=INK if state=="normal" else Color("204443")
			box.border_color=Color("59847e") if state=="normal" else MINT
			box.set_border_width_all(1); box.set_corner_radius_all(4)
			key.add_theme_stylebox_override(state,box)
		key.pressed.connect(press.bind(i)); add_child(key); keys.append(key)
	hide()

func input(code: int,repeat: bool) -> bool:
	if not is_visible_in_tree() or actions.is_empty(): return false
	for i in actions.size():
		if code!=actions[i][0]: continue
		if not repeat: press(i)
		return true
	return false

func press(i: int):
	if c.paused or c.failure or not is_visible_in_tree() or i>=actions.size(): return
	if not route.is_empty():
		if route==c.channel and is_instance_valid(c.optical_archive) and c.optical_archive.selected>=0:
			c.optical_archive.selected=-1; c.optical_archive.refresh()
		else: c.switchboard.select(route)
		return
	var b=Shift.board(c.public)
	if b.is_empty() or b.nonce!=stamp or b.answers.has(peer): return
	var key=c.five_day.preparation.surveillance.live_channel(c)
	if key.is_empty() or key!=b.posts.get(peer,""): return
	c.request("five_view","signal:%d:%d"%[stamp,actions[i][1]],key)

func update(replay: bool,loss: String):
	var b=Shift.board(c.public)
	var now=float(c.public.total_time)
	var duty=b.get("posts",{}).get(peer,"")
	var prep=c.public.five_day.world.get("preparation",{})
	var screen=c.camera_feed.size
	size=Vector2(16.,9.)*minf(screen.x/16.,screen.y/9.)
	position=(screen-size)*.5
	actions=[]; crew=[]; route=""; glass.visible=false
	dial=-2.; ratio=0.; hue=MINT; title=""; count=""; caption=""
	# A larger crew can retake the day shift. Its old award stays in the
	# save, but it must not ring a victory chime on every new live frame.
	var event=b.get("event","")
	if not previous.is_empty() and previous!=event and int(prep.get("watch",{}).get(previous,0))>=last_posts.size():
		until=now+1.9; celebrate=Relay.REWARDS[previous]
		if last_posts.get(peer,"")==c.channel: sweep=Flow.sweep(c,previous,last_posts,peer)
		c.game.sound.effect("switch",-12.)
	previous=event; last_posts=b.get("posts",{})
	if not duty.is_empty() or replay or not loss.is_empty(): sweep=[]
	if duty.is_empty():
		echo=""
		var remaining=Shift.unchecked(c)
		# Move on only after the host confirms this lens. A manual switch
		# replaces this glass and cancels the rest of the sequence.
		while not sweep.is_empty() and sweep[0] not in remaining: sweep.pop_front()
		if now>=until and c.channel not in remaining and not sweep.is_empty():
			c.switchboard.follow(sweep.pop_front())
		if now<until:
			caption=celebrate
			if not sweep.is_empty(): caption+="　→　"+Posts.LABELS[sweep[0]]
		elif remaining.is_empty():
			hide(); return
		elif c.channel in remaining and not replay and loss.is_empty():
			caption="停留观察 · "+Posts.LABELS[c.channel]+"    /    剩 %d 路"%remaining.size()
			if c.public.five_day.event=="D4-02" and "garage" not in remaining: caption="车库看清了 · 可以收起手机"
			if c.public.five_day.event=="D4-03": caption="看门外的人影 · "+Posts.LABELS[c.channel]+"    /    剩 %d 路"%remaining.size()
			if c.public.five_day.event=="D4-04": caption="等门前空了再离开画面    /    剩 %d 路"%remaining.size()
		else:
			route=remaining[0]
			actions=[[KEY_R,0,"R    巡看 · "+Posts.LABELS[route]]]
	elif c.channel!=duty or replay or not loss.is_empty():
		if duty==c.channel and not replay:
			caption=Posts.LABELS[duty]+"失联 · 检查备用电源"; hue=BLOOD
		else:
			route=duty
			actions=[[KEY_R,0,"R    回到"+Posts.LABELS[duty]]]
			caption="请切回实时画面" if replay else "请切回分给你的摄像头"
	else:
		describe(b,duty,now)
	show()
	for i in 2:
		var key=keys[i]
		key.visible=i<actions.size()
		if not key.visible: continue
		var label=actions[i][2]
		if key.text!=label: key.text=label
		key.add_theme_color_override("font_color",hue)
		var span=minf(350. if actions.size()==1 else 184.,(size.x-42.)/actions.size())
		key.size=Vector2(span,42.)
		key.position=Vector2(roundf(size.x*.5+(i-(actions.size()-1)*.5)*(span+12.)-span*.5),size.y-53.)
	queue_redraw()

func describe(b: Dictionary,duty: String,now: float):
	stamp=b.nonce
	title=Posts.LABELS[duty]+"    /    "+("备用供电" if b.event=="D4-02" else "车库入侵" if b.event=="D4-03" else "楼下警报")
	var total=b.posts.size()
	var answered=b.answers.has(peer)
	var phase=b.phase
	var sound_key="%d:%s:%s"%[stamp,phase,answered]
	if sound_key!=echo:
		echo=sound_key
		if phase=="fault": c.game.sound.effect("attack_breath",-10.,.78)
		elif phase=="shut" and not answered: c.game.sound.effect("step_scrape",-14.,.78)
		elif phase=="read" and not answered: c.game.sound.effect("recorder_arm",-13.,.82)
		elif answered: c.game.sound.effect("switch",-13.)
	if phase=="waiting":
		var missing=[]
		for seat in b.posts:
			var online=seat in b.live
			var post=Posts.NAMES[b.posts[seat]]
			var resident=str(c.game.roster.get(int(seat),{}).get("name","同伴"))
			crew.append([post,"你" if seat==peer else resident.left(4),online])
			if not online: missing.append(post)
		count="在岗   %d / %d"%[b.live.size(),total]
		if peer not in b.live: caption="接入中 · 保持实时画面"
		elif not missing.is_empty():
			caption="等"+"、".join(missing.slice(0,3))+("等机位接入" if missing.size()>3 else "接入")
		elif b.get("approaching",false): caption="听，脚步声越来越近了。别开门。"
		else: caption="全员已打开监控"
		return
	var elapsed=maxf(0.,now-b.start)
	var fraction=clampf(elapsed/maxf(.01,b.end-b.start),0.,1.)
	var timing=b.event=="D4-04"
	var clue=b.clues.get(peer,0)
	var passing=phase=="shut"
	var failed=phase=="fault"
	glass.texture=c.camera_feed.texture; glass.show()
	var mat=glass.material
	var world=c.public.five_day.world
	mat.set_shader_parameter("uphill",duty in world.preparation.get("uphill",[]))
	mat.set_shader_parameter("approach_side",int(world.get("intrusion",{}).get("prints",{}).get(duty,-1)))
	mat.set_shader_parameter("act",int(b.event.right(1))-1)
	mat.set_shader_parameter("elapsed",elapsed)
	mat.set_shader_parameter("progress",fraction)
	mat.set_shader_parameter("street",duty in Posts.STREET or duty=="yard")
	mat.set_shader_parameter("reverse",clue==1)
	mat.set_shader_parameter("shock",failed)
	mat.set_shader_parameter("shutter",passing)
	mat.set_shader_parameter("mirrored",passing and peer in b.mirror)
	mat.set_shader_parameter("held",answered)
	ratio=1.-fraction
	if failed:
		hue=BLOOD; count="重新连接"; caption=b.reason; return
	count="确认  %d / %d      %04.1f s"%[b.answers.size(),total,maxf(0.,b.end-now)]
	if answered:
		caption="已确认 · 别切换画面，等同伴确认"
		return
	hue=BRASS
	if timing:
		dial=clampf((now-clue)/b.width,-1.5,1.5)
		var hit=dial>=0. and dial<=1.
		if hit and not hand: c.game.sound.effect("skill_check_warning",-15.,.95)
		hand=hit
		if hit: hue=MINT
		caption="现在！" if hit else "等白环缩进金圈" if dial<0 else "按晚了"
		actions=[[KEY_E,1,"E    接通"]]
	elif passing:
		var report=b.incoming[peer]
		caption=Posts.NAMES[report.from]+(" 报左" if report.side==0 else " 报右")+("    /    左右颠倒，选反方向" if peer in b.mirror else "    /    画面正常，选同方向")
		actions=[[KEY_Q,0,"Q    封住左边"],[KEY_E,1,"E    封住右边"]]
	elif b.event=="D4-03":
		caption="红伞从哪边来？报给同伴" if duty in Posts.STREET or duty=="yard" else "手印在哪边？报给同伴"
		actions=[[KEY_Q,0,"Q    报左"],[KEY_E,1,"E    报右"]]
	else:
		caption="玻璃上的水往哪儿流？"
		actions=[[KEY_Q,0,"Q    往下"],[KEY_E,1,"E    往上"]]

func _draw():
	if not title.is_empty():
		draw_rect(Rect2(0,0,size.x,43),INK)
		draw_circle(Vector2(19,21),4.,hue,true,-1.,true)
		draw_string(Ink.BODY,Vector2(34,28),title,HORIZONTAL_ALIGNMENT_LEFT,size.x*.53,19,BONE)
		draw_string(Ink.BODY,Vector2(size.x*.54,28),count,HORIZONTAL_ALIGNMENT_RIGHT,size.x*.46-17.,18,hue)
		if ratio>0.: draw_rect(Rect2(0,42,size.x*ratio,3),hue)
	if dial>=-1.5:
		var center=Vector2(size.x*.5,size.y*.46)
		var radius=size.y*.166
		draw_arc(center,radius,0.,TAU,96,Color(BRASS,.46),radius*.52,true)
		for r in [.74,1.26]: draw_arc(center,radius*r,0.,TAU,96,BRASS,1.5,true)
		var ring=radius*(1.26-.52*dial)
		draw_arc(center,ring,0.,TAU,96,Color("102323"),6.,true)
		draw_arc(center,ring,0.,TAU,96,BONE,3.,true)
	var bar=53. if actions.is_empty() else 96. if not caption.is_empty() else 65.
	if not crew.is_empty():
		var slot=size.x/crew.size()
		draw_rect(Rect2(0,size.y-bar-60.,size.x,60.),INK)
		for i in crew.size():
			var row=crew[i]
			var x=i*slot
			var tint=MINT if row[2] else BRASS
			var label=row[1] if slot>78 else str(row[1]).left(3)
			draw_string(Ink.BODY,Vector2(x,size.y-bar-35.),label,HORIZONTAL_ALIGNMENT_CENTER,slot,16,BONE)
			draw_string(Ink.BODY,Vector2(x,size.y-bar-11.),row[0],HORIZONTAL_ALIGNMENT_CENTER,slot,17,tint)
			draw_rect(Rect2(x+4.,size.y-bar-3.,slot-8.,2.),tint)
	draw_rect(Rect2(0,size.y-bar,size.x,bar),INK)
	if not caption.is_empty():
		draw_string(Ink.BODY,Vector2(8.,size.y-bar+(.5*bar+7. if actions.is_empty() else 30.)),caption,HORIZONTAL_ALIGNMENT_CENTER,size.x-16.,20,hue)
