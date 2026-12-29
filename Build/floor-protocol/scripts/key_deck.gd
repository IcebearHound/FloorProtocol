extends Control
## Show the same field keys on desktop and on the handset.
## Light a key when pressed without swallowing or replaying its input.
const Ink=preload("res://scripts/registry_skin.gd")
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const AMBER=Color("ffc489")
const BLACK=Color("16191b")
const KEYS={"W":KEY_W,"A":KEY_A,"S":KEY_S,"D":KEY_D,"Shift":KEY_SHIFT,"Ctrl":KEY_CTRL,"Space":KEY_SPACE,"Alt":KEY_ALT,"C":KEY_C,"Tab":KEY_TAB,"Esc":KEY_ESCAPE,"E":KEY_E,"F":KEY_F,"B":KEY_B,"G":KEY_G,"F1":KEY_F1,"Q":KEY_Q,"Z":KEY_Z,"J":KEY_J}
const MOUSE={MOUSE_BUTTON_LEFT:"鼠标左键",MOUSE_BUTTON_MIDDLE:"鼠标中键",MOUSE_BUTTON_RIGHT:"鼠标右键",MOUSE_BUTTON_WHEEL_UP:"滚轮",MOUSE_BUTTON_WHEEL_DOWN:"滚轮"}
var game
var handset=false
var route=false
var entries=[]
var held={}
var stride=49.
var cap=StyleBoxFlat.new()
var down=StyleBoxFlat.new()
var bed=StyleBoxFlat.new()

func attach(parent: Control,g,small=false):
	game=g; handset=small
	name="KeyDeck"
	mouse_filter=MOUSE_FILTER_IGNORE
	route=is_instance_valid(g.campaign) and (g.campaign.active or g.phase=="menu")
	entries=[
		["WASD","移动"],["Shift","奔跑"],["Ctrl","蹲下"],
		["E","交互"],["Q","次操作" if route else "工作证"],["G","放下物品"],
		["F","手电"],["B","背包"],
		["Tab","手机" if route else "终端"],["Space","跳跃"],
		["Alt","回头看"] if route and (not g.campaign.active or g.campaign.public.stage=="home") else (["Esc","返回"] if route else ["C","转身"])
	]
	var story=route and (not g.campaign.active or g.campaign.five_day.enabled())
	var slap=story and g.campaign.slap.offered(g.campaign)
	if entries[-1][0]!="Esc":
		entries.append(["Z","扇巴掌"] if slap else ["Esc","收起" if handset else "返回"])
	elif slap: entries.append(["Z","扇巴掌"])
	# Mirror the physical buttons across one row. On the two-column
	# handset, keep the wheel press beside the scroll gesture instead.
	var middle=["鼠标中键","按住放大"]
	var right=["鼠标右键","使用物品"]
	entries.append(["鼠标左键","交互 / 攻击" if not route or g.phase=="menu" else "主交互"])
	entries.append_array([right,middle] if handset else [middle,right])
	entries.append(["滚轮","换手"])
	if story:
		entries.append(["J","值夜簿"])
		if not handset: entries.append(["F1","释放鼠标"])
	stride=45. if handset else 42.
	size_flags_horizontal=SIZE_EXPAND_FILL
	custom_minimum_size.y=ceilf(float(entries.size())/(2. if handset else 3.))*stride
	cap.bg_color=Color("34383d"); cap.border_color=Color("616366")
	cap.set_border_width_all(1); cap.border_width_bottom=3; cap.set_corner_radius_all(4)
	down.bg_color=Glass.BLUE if handset else AMBER; down.set_corner_radius_all(4)
	bed.bg_color=Color("ffffff09"); bed.set_corner_radius_all(5)
	parent.add_child(self)
	visibility_changed.connect(sync)
	sync()

func sync():
	held.clear()
	set_process_input(is_visible_in_tree())
	refresh()

func refresh():
	var words=PackedStringArray()
	for pair in entries:
		words.append(str(pair[0])+" "+verb(pair))
	accessibility_name="，".join(words)
	queue_redraw()

func verb(pair: Array) -> String:
	if pair[0]=="鼠标中键" and game.tap_to_study: return "点按放大"
	if pair[0]=="Z" and not game.team_slaps: return "互坑已关"
	if pair[0]=="鼠标左键" and held.has(KEY_ALT) and entries.has(["Alt","回头看"]): return "转向身后"
	if pair[0]=="Ctrl": return "点按蹲下" if game.tap_to_crouch else "按住蹲下"
	if pair[0]=="Shift": return "点按奔跑" if game.tap_to_run else "按住奔跑"
	return pair[1]

func _input(event):
	if event is InputEventMouseButton and MOUSE.has(event.button_index):
		var action=MOUSE[event.button_index]
		if action=="滚轮":
			if not event.pressed: return
			held[action]=Time.get_ticks_msec()+145
			set_process(true)
		elif event.pressed: held[action]=true
		else: held.erase(action)
		queue_redraw()
		return
	if not event is InputEventKey or event.echo: return
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if event.pressed: held[code]=true
	else: held.erase(code)
	if code==KEY_ALT: refresh()
	else: queue_redraw()

func _process(_dt):
	if Time.get_ticks_msec()<held.get("滚轮",0): return
	held.erase("滚轮")
	set_process(false)
	queue_redraw()

func _notification(what):
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		held.clear()
		refresh()

func key(at: Vector2,key_name: String,w: float,h: float):
	var active=held.has(KEYS[key_name])
	var rect=Rect2(at+Vector2(0,2 if active else 0),Vector2(w,h-(2 if active else 0)))
	draw_style_box(down if active else cap,rect)
	var px=(13 if h<24 else 16) if handset else (16 if h<24 else 20)
	draw_string(Ink.INDEX,rect.position+Vector2(0,h*.5+px*.33-1.),key_name,HORIZONTAL_ALIGNMENT_CENTER,w,px,BLACK if active else Ink.INK)

func mouse(mid: Vector2,part: String):
	var active=held.has(part)
	var p=mid+Vector2(0,2 if active else 0)
	var ink=Glass.BLUE if handset else AMBER
	draw_rect(Rect2(p-Vector2(10,4),Vector2(20,8)),cap.bg_color)
	for side in [-1,1]:
		draw_arc(p+Vector2(0,4*side),10.,0.,TAU*0.5*side,24,Ink.INK,1.4,true)
		draw_line(p+Vector2(10*side,-4),p+Vector2(10*side,4),Ink.INK,1.4,true)
	draw_line(p-Vector2(0,13),p,Ink.INK,1.2,true)
	draw_line(p-Vector2(10,0),p+Vector2(10,0),Ink.INK,1.2,true)
	var highlight=ink if active else Color(ink,.64)
	if part=="鼠标中键":
		draw_rect(Rect2(p-Vector2(3,11),Vector2(6,9)),highlight)
	elif part=="滚轮":
		draw_line(p-Vector2(0,9),p-Vector2(0,3),highlight,5.,true)
		for sign_y in [-1,1]:
			var tip=p+Vector2(17,sign_y*8)
			for arm in [-1,1]:
				draw_line(tip,tip+Vector2(arm*3.5,-4*sign_y),highlight,1.6,true)
	else:
		var side=-1 if part=="鼠标左键" else 1
		for i in 8:
			var h=4.+sqrt(81.-i*i)
			draw_line(p+Vector2((1+i)*side,-1),p+Vector2((1+i)*side,1.-h),highlight,1.1)
		draw_circle(p-Vector2(0,6),1.8,Ink.INK,true,-1,true)

func _draw():
	var cols=2 if handset else 3
	var w=floorf(size.x/cols)
	for i in entries.size():
		var pair=entries[i]
		var corner=Vector2((i%cols)*w,(i/cols)*stride)
		draw_style_box(bed,Rect2(corner+Vector2(3,1),Vector2(w-6,stride-3.)))
		var mid=corner+Vector2(37 if handset else 46,floorf(stride*.5))
		if pair[0] in MOUSE.values():
			mouse(mid,pair[0])
		elif pair[0]=="WASD":
			for n in 4:
				var place=mid+Vector2(0,-10) if n==0 else mid+Vector2((n-2)*20,10)
				key(place-Vector2(9,9),"WASD"[n],18,19)
		else:
			var width=60. if pair[0].length()>3 else 38. if pair[0].length()>1 else 30.
			key(mid-Vector2(width/2.,14.),pair[0],width,29.)
		var at=mid+Vector2(35 if handset else 42,6 if handset else 8)
		draw_string(Ink.BODY,at,verb(pair),HORIZONTAL_ALIGNMENT_LEFT,-1,15 if handset else 22,Glass.INK if handset else Ink.INK)
