extends "res://scripts/campaign/night_engraving.gd"
## Notebook input is self-contained. No key here can turn a handle, send a
## phone message, equip an object or complete a main story objective.
signal command(verb: String,value: String)
const Pad=preload("res://scripts/pad_caps.gd")
const EXTENT=Vector2(1200,714)
const LIVE=Color("853422")
const NOTICE=preload("res://assets/ui/registry/incoming_water_notice.png")
const PRINT=Rect2(685,185,396,264)
# Only the loose bill, not the handle or the rest of the door, can be picked up.
const BILL=Rect2(724,265,184,152)
var pages=[]
var jobs=[]
var slip={}
var leaf=0
var job=0
var nearby=false
var torch=false
var can_phone=false
var value=""
var caret=0
var correction=""
var pending=""
var buttons={}
var waiting=false
const Sketch=preload("res://scripts/campaign/street_sketch.gd")
var selected_insert=""
var show_sketch:bool:
	get: return insert()=="sketch"
var reverse_ticket=false

func has_ticket() -> bool:
	return not pages.is_empty() and not nearby and not receipt() and sheet().get("east_tag",false)

func turn_ticket():
	if not reversible(): return
	reverse_ticket=not reverse_ticket
	command.emit("turn","")
	rebuild()

func has_sketch() -> bool:
	return not pages.is_empty() and not nearby and not receipt() and sheet().get("portraits",0)>0

func has_fare() -> bool:
	return not pages.is_empty() and not nearby and not receipt() and sheet().get("fare",false)

func leaves() -> Array:
	var sides=[]
	if has_fare(): sides.append("fare")
	if has_ticket() or has_sketch(): sides.append("sketch")
	# Physical paperwork always takes the whole right page at its source.
	if not pages.is_empty() and not nearby and not receipt() and sheet().has("thread"):
		sides.append("thread")
	sides.append("slip")
	return sides

func insert() -> String:
	var sides=leaves()
	# Let the reader ask for a comparison rather than opening on a verdict.
	if selected_insert.is_empty() and sides.front()=="thread" and sheet().has("inquiry"): return "slip"
	return selected_insert if selected_insert in sides else sides.front()

func reversible() -> bool:
	return (insert()=="fare" and not sheet().returned) or (show_sketch and has_ticket())

func choose_insert(what:String):
	if what not in leaves() or insert()==what: return
	selected_insert=what
	reverse_ticket=false
	rebuild()

func face_leaf(on: bool):
	choose_insert("sketch" if on else "slip")

func next_leaf() -> String:
	var sides=leaves()
	return sides[(sides.find(insert())+1)%sides.size()]

func _init():
	name="NightBook"
	custom_minimum_size=EXTENT
	size=EXTENT
	mouse_filter=MOUSE_FILTER_STOP
	mount_paper()
	Pad.watch(rebuild)

func bind(entries: Array,options: Array,note: Dictionary,at_source: bool,dark: bool,phone: bool):
	var fresh=pages.is_empty() or entries.back().id!=pages.back().id
	var changed=fresh or note.state!=slip.state
	var focus="" if jobs.is_empty() or fresh else jobs[job].id
	if not fresh and nearby and slip.state=="letter" and note.state=="read":
		# Other inserts become available again once the door is no longer the target.
		selected_insert="slip"
	pages=entries; jobs=options; slip=note
	if fresh:
		leaf=pages.size()-1
		selected_insert=""; reverse_ticket=false
	leaf=clampi(leaf,0,pages.size()-1)
	nearby=at_source; torch=not dark; can_phone=phone
	job=0
	for i in jobs.size():
		if jobs[i].id==focus or (focus.is_empty() and jobs[i].get("side","")!="" and jobs[i].tracked): job=i
	if changed:
		pending=""; value=""; correction=""; caret=0; waiting=false
	rebuild()

func sheet() -> Dictionary: return pages[leaf]
func current() -> Dictionary: return jobs[job] if not jobs.is_empty() else {}
func receipt() -> bool: return sheet().live and current().has("receipt")
func entering() -> bool: return not slip.is_empty() and slip.state=="read" and nearby

func tab(key: String,caption: String,box: Rect2,fn: Callable,accent=false,pt=17):
	var b=Button.new()
	b.name="Note_"+key
	if key in ["sketch","slip","fare","thread"]: b.clip_text=true
	b.accessibility_name=caption
	b.text=caption
	b.focus_mode=FOCUS_ALL; b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	var fg=PAPER if accent else BLUE
	b.add_theme_font_override("font",Type.BODY)
	b.add_theme_font_size_override("font_size",pt)
	b.add_theme_color_override("font_color",fg)
	for mode in ["normal","hover","pressed","focus"]:
		var style=StyleBoxFlat.new()
		if key in ["sketch","slip","fare","thread"]:
			style.content_margin_left=6.
			style.content_margin_right=6.
		style.set_corner_radius_all(2)
		style.bg_color=(BLUE if accent else Color("4961591b")) if mode=="normal" else (LIVE if mode=="pressed" else Color("236660"))
		if mode=="focus":
			style.bg_color=Color.TRANSPARENT
			style.border_color=Color("c57840")
			style.set_border_width_all(2)
		else:
			style.border_width_bottom=2
			style.border_color=Color("172f3285")
			b.add_theme_color_override("font_"+mode+"_color",PAPER)
		b.add_theme_stylebox_override(mode,style)
	b.pressed.connect(fn)
	b.position=box.position; b.size=box.size
	add_child(b); buttons[key]=b
	return b

func mark(text: String,box: Rect2,id: String,accent=false,pt=17):
	tab(id,text,box,send.bind(id,""),accent,pt)

func take_tabs():
	mark("取下通知",Rect2(857,534,216,52),"take",true,20)
	var bill=tab("paper","",BILL,send.bind("take",""))
	bill.accessibility_name="取下通知"
	bill.focus_mode=FOCUS_NONE
	for mode in ["normal","hover","pressed"]:
		bill.add_theme_stylebox_override(mode,StyleBoxEmpty.new())
	bill.draw.connect(pull_arrow.bind(bill))

func pull_arrow(bill: Button):
	# A red pencil mark in the blank grid follows the direction of the pull.
	var active=bill.is_hovered() or bill.is_pressed()
	var at=Vector2(78,100 if active else 93)
	var ink=LIVE if active else RED
	bill.draw_line(at-Vector2(0,36),at,ink,3.5,true)
	bill.draw_polyline(PackedVector2Array([at-Vector2(13,14),at,at+Vector2(13,-14)]),ink,3.5,true)

func send(verb: String,argument=""):
	if not is_visible_in_tree() or (waiting and verb!="close"): return
	if verb in ["copy","take","seal","strip","listen"]: waiting=true
	command.emit(verb,argument)

func rebuild():
	if pages.is_empty(): return
	var previous=""
	for key in buttons:
		var b=buttons[key]
		if b.has_focus(): previous=key
		remove_child(b); b.queue_free()
	buttons.clear()
	var last=pages.size()-1
	var page=sheet()
	accessibility_name="值夜簿，第 %d 天，%s，%s。%s。%s。%s"%[page.day,page.heading,page.body,slip.heading,slip.body,slip.hint]
	var inserts=leaves()
	if inserts.size()>1:
		var key=Pad.label("F")+" · "
		var label=slip.title if slip.title.length()<=4 else "水务联单"
		var titles={"slip":label,"sketch":"东门纸牌" if has_ticket() else "北窗速写","fare":"票根" if page.get("returned",false) else "返程票"}
		titles["thread"]="对照页"
		if inserts.size()==4:
			titles={"slip":"水务","sketch":"纸牌" if has_ticket() else "速写","fare":"票根" if page.get("returned",false) else "船票","thread":"对照"}
		var width={4:90,3:116}.get(inserts.size(),123)
		for i in inserts.size():
			var side=inserts[i]
			var box=Rect2(1012-(inserts.size()-i)*(width+6),53,width,39)
			var caption=(key if side==next_leaf() else "")+titles[side]
			var b=tab(side,caption,box,choose_insert.bind(side),side==insert(),16)
			if side=="slip": b.accessibility_name=slip.title
		var head="值夜簿，%s。%s。"%[page.heading,page.body]
		if insert()=="thread":
			var clue=page.thread
			accessibility_name=head+"%s。%s：%s。%s：%s。%s"%[clue.title,clue.first[0],clue.first[1],clue.second[0],clue.second[1],clue.note]
			if not clue.back.is_empty():
				for i in leaf:
					if pages[i].id==clue.back:
						var caption="回看   第 %d 天  ·  %s"%[pages[i].day,pages[i].heading]
						tab("recall",caption,Rect2(788,544,291,44),turn.bind(i),true,17)
						break
		elif insert()=="fare":
			accessibility_name=head+load("res://scripts/campaign/ferry_counterfoil.gd").read(reverse_ticket,page.returned)
		elif has_ticket() and show_sketch:
			accessibility_name=head+load("res://scripts/campaign/porters_tag.gd").read(reverse_ticket,page.tooth)
		elif show_sketch: accessibility_name=head+Sketch.describe(page.portraits,page.again)
		if reversible():
			tab("reverse",Pad.label("R")+(" · 看正面" if reverse_ticket else " · 看背面"),Rect2(951,565,146,43),turn_ticket,true)
	if receipt():
		accessibility_name="值夜簿，%s。%s。槐荫照相馆，交接凭条。%s"%[current().side,current().receipt.body,current().receipt.postscript]
		if nearby and not showing_notice(): accessibility_name+="。"+slip.heading+"。"+slip.hint
	if showing_notice():
		if not receipt(): accessibility_name="值夜簿，第 %d 天，%s。%s。"%[page.day,page.heading,page.body]
		accessibility_name+="支线，"+slip.title+"。"
		if slip.state=="letter": accessibility_name+="前门内侧的投信口夹着一张槐荫水务通知。"
		accessibility_name+=slip.body
		if not nearby:
			accessibility_name+=slip.hint
			if slip.has("guide"): accessibility_name+="，按 "+journal_key()+" 再打开值夜簿"
		elif slip.state=="letter": accessibility_name+="不用开门，可以取下通知"
	if page.live and not jobs.is_empty(): accessibility_name+="。眼下要做："+current().title
	if entering(): accessibility_name+="。水表黑字："+"，".join(slip.number.split(""))+"。红字："+str(slip.tenth)
	# Only live leaves and already reached days get a tab.
	var seen=[]
	for i in range(last,-1,-1):
		var day=pages[i].day
		if day in seen: continue
		seen.append(day)
		var y=129+(day-1)*57
		var ear=tab("day"+str(day),"%02d"%day,Rect2(3,y,56,46),turn.bind(i),day==page.day)
		ear.add_theme_font_override("font",Type.INDEX)
		ear.add_theme_font_size_override("font_size",20)
		ear.accessibility_name="第 %d 天"%day
		var card=ear.get_theme_stylebox("normal")
		card.bg_color=RED if day==page.day else Color("bfa979")
		if day!=page.day: ear.add_theme_color_override("font_color",INSIDE)
	mark("合上    "+Pad.label("Esc"),Rect2(1014,53,122,39),"close")
	if leaf>0: tab("prev","上一页",Rect2(83,589,96,39),turn.bind(leaf-1))
	if leaf<last:
		tab("next","下一页",Rect2(189,589,96,39),turn.bind(leaf+1))
		tab("last","回到当前",Rect2(391,589,124,39),turn.bind(last),true)
	if page.live: live_tabs()
	else: index_tabs()
	match slip.state:
		"letter":
			if nearby: take_tabs()
		"listen":
			if nearby and not torch: mark("合上本子，贴门听",Rect2(786,542,282,46),"listen",true,18)
		"read":
			if nearby:
				for i in 4:
					var b=tab("counter"+str(i),"",Rect2(703+56*i,455,47,55),step.bind(i,1))
					b.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
					b.add_theme_stylebox_override("hover",StyleBoxEmpty.new())
					b.add_theme_stylebox_override("pressed",StyleBoxEmpty.new())
					b.tooltip_text="点击加一，右键减一"
					b.gui_input.connect(digit_input.bind(i))
					b.mouse_entered.connect(move_to.bind(i))
				tab("copy","落笔",Rect2(956,455,108,55),submit,true,19)
				tab("clear","重填",Rect2(981,535,83,37),clear_digits)
		"decide":
			if nearby:
				if pending.is_empty():
					tab("seal","垫进插销",Rect2(704,522,166,46),consider.bind("seal"),true,18)
					tab("strip","拆成材料",Rect2(910,522,166,46),consider.bind("strip"),false,18)
				else:
					tab("confirm","确定垫进插销" if pending=="seal" else "确定拆取材料",Rect2(708,528,225,46),send.bind(pending,""),true)
					tab("back","再想想",Rect2(952,528,111,46),consider.bind(""))
	if previous in buttons: buttons[previous].grab_focus()
	refresh_digits()
	queue_redraw()

func live_tabs():
	if jobs.is_empty(): return
	if job==0 and sheet().get("level",2)<2 and not current().has("side"):
		var caption="给点提示" if sheet().level==0 else "具体怎么做"
		tab("inquiry",caption,Rect2(386,589,138,39),send.bind("inquiry",sheet().inquiry))
	if jobs.size()>1:
		tab("before","‹",Rect2(397,280,43,36),move_job.bind(-1),false,25)
		tab("after","›",Rect2(493,280,43,36),move_job.bind(1),false,25)
	var task=current()
	var right=523
	if not task.route.is_empty():
		tab("track","取消追踪" if task.tracked else "沿路追踪",Rect2(right-126,477,126,45),send.bind("track",task.id),true)
		right-=143
	if task.have:
		tab("pack","在包中查看",Rect2(right-138,477,138,45),send.bind("pack",task.id))
	elif task.get("phone",false) and can_phone:
		mark("打开手机",Rect2(right-126,477,126,45),"phone",true)

func index_tabs():
	var row=0
	for i in pages.size():
		var p=pages[i]
		if p.day!=sheet().day: continue
		var b=tab("index"+str(i),p.clock+"      "+p.heading,Rect2(86,308+row*41,438,37),turn.bind(i),leaf==i)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		b.get_theme_stylebox("normal").content_margin_left=12.
		row+=1

func turn(index: int):
	if index<0 or index>=pages.size() or index==leaf: return
	leaf=index; pending=""; selected_insert=""; reverse_ticket=false
	command.emit("turn","")
	rebuild()

func move_job(offset: int):
	if jobs.is_empty(): return
	job=posmod(job+offset,jobs.size())
	command.emit("turn","")
	rebuild()

func consider(verb: String):
	pending=verb
	command.emit("turn","")
	rebuild()

func move_to(index: int):
	caret=index
	queue_redraw()

func refresh_digits():
	if not entering(): return
	for i in 4:
		buttons["counter"+str(i)].accessibility_name="第 %d 个黑字：%s"%[i+1,value[i] if value.length()>i and value[i]!=" " else "空"]

func digit_input(event: InputEvent,index: int):
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_WHEEL_DOWN: step(index,-1); accept_event()
			MOUSE_BUTTON_WHEEL_UP: step(index,1); accept_event()

func step(index: int,direction: int):
	var old=0
	if value.length()>index and value[index]!=" ": old=int(value[index])+direction
	elif direction<0: old=9
	caret=index
	ink(str(posmod(old,10)),false)

func ink(digit: String,advance: bool):
	if waiting: return
	correction=""
	var field=value.rpad(4)
	value=field.left(caret)+digit+field.substr(caret+1)
	if advance: caret=mini(3,caret+1)
	refresh_digits()
	command.emit("tick","")
	queue_redraw()

func erase():
	if value=="" or waiting: return
	if value[caret]==" ": caret=maxi(0,caret-1)
	ink(" ",false)

func clear_digits():
	if waiting: return
	caret=0; value=""; correction=""; refresh_digits(); queue_redraw()

func reject(note: String):
	correction=note; waiting=false; caret=0
	command.emit("error","")
	queue_redraw()

func submit():
	if waiting or not entering(): return
	if value.length()!=4 or " " in value:
		reject("还差黑字。四格都要填。")
		if value.length()==4: caret=value.find(" ")
	elif value!=slip.number:
		reject("对不上。只抄黑底的四格。")
	else: send("copy",value)

func key_input(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.alt_pressed or event.is_command_or_control_pressed(): return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code in [KEY_J,KEY_ESCAPE]:
		if not event.echo:
			if not pending.is_empty() and code==KEY_ESCAPE: consider("")
			else: send("close")
		return true
	if code==KEY_R and reversible():
		if not event.echo: turn_ticket()
		return true
	if code==KEY_F and leaves().size()>1:
		if not event.echo: choose_insert(next_leaf())
		return true
	if entering():
		if code in [KEY_ENTER,KEY_KP_ENTER]:
			if not event.echo: submit()
		elif code==KEY_BACKSPACE: erase()
		elif code==KEY_DELETE: clear_digits()
		elif code in [KEY_LEFT,KEY_RIGHT]: move_to(posmod(caret+(-1 if code==KEY_LEFT else 1),4))
		elif code in [KEY_UP,KEY_DOWN]: step(caret,1 if code==KEY_UP else -1)
		elif code>=KEY_0 and code<=KEY_9:
			if not event.echo: ink(str(code-KEY_0),true)
		elif code>=KEY_KP_0 and code<=KEY_KP_9:
			if not event.echo: ink(str(code-KEY_KP_0),true)
		else: return false
		return true
	if code in [KEY_LEFT,KEY_RIGHT,KEY_PAGEUP,KEY_PAGEDOWN]:
		turn(leaf+(-1 if code in [KEY_LEFT,KEY_PAGEUP] else 1)); return true
	if code in [KEY_UP,KEY_DOWN] and sheet().live and jobs.size()>1:
		move_job(-1 if code==KEY_UP else 1); return true
	return false

func _draw():
	if pages.is_empty(): return
	grain.seed=6519
	binding()
	draw_leaf()
	draw_insert()

func draw_leaf():
	var page=sheet()
	var y=79
	letter(Vector2(82,y),"值 夜 簿",24,LIVE,Type.DISPLAY)
	letter(Vector2(198,y),"槐荫里    /    A04" if receipt() else "槐荫里    /    A02",16,PALE)
	letter(Vector2(391,y),"DAY   %02d     %s"%[page.day,page.clock],20,BLUE,Type.INDEX,140,HORIZONTAL_ALIGNMENT_RIGHT)
	rule(80,535,99,BLUE,1.5); rule(80,535,104)
	letter(Vector2(82,163),current().side if receipt() else page.heading,38,TEXT,Type.DISPLAY,458)
	for i in 2: rule(83,534,218+i*34)
	draw_multiline_string(Type.BODY,Vector2(84,211),current().receipt.body if receipt() else page.body,HORIZONTAL_ALIGNMENT_LEFT,455,20,3,BLUE,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)
	if page.live: draw_tasks()
	else:
		letter(Vector2(86,289),"当日记事",18,LIVE,Type.DISPLAY)
		letter(Vector2(210,289),page.choice,17,BLUE,Type.BODY,310,HORIZONTAL_ALIGNMENT_RIGHT)
	rule(80,535,574)
	if not receipt() and page.live and page.get("done",0)>0: letter(Vector2(208,616),"已办完  %d  件"%int(page.done),16,PALE)
	letter(Vector2(420,654),"—    %02d  /  %02d    —"%[leaf+1,pages.size()],15,PALE,Type.INDEX,106,HORIZONTAL_ALIGNMENT_RIGHT)

func draw_tasks():
	var page=sheet()
	var task=current()
	var heading="主线任务" if showing_notice() else "眼下要做"
	if task.has("side"): heading="支线  /  "+("旧屋看护人" if receipt() else task.side)
	letter(Vector2(85,305),heading,21,LIVE,Type.DISPLAY)
	if jobs.size()>1: letter(Vector2(439,305),"%d / %d"%[job+1,jobs.size()],17,BLUE,Type.INDEX,53,HORIZONTAL_ALIGNMENT_CENTER)
	if task.is_empty():
		letter(Vector2(86,369),"听听周围的动静。",22)
		return
	var title=task.title
	var s=22 if title.length()<39 else 19
	draw_circle(Vector2(94,353),6.,RED,false,1.8,true)
	draw_multiline_string(Type.BODY,Vector2(114,361),title,HORIZONTAL_ALIGNMENT_LEFT,415,s,3,TEXT,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)
	var clue=task.get("place","")
	if task.choice: clue="到现场决定。"
	if job==0 and page.get("level",2)==0 and not task.has("side"): clue=""
	if task.busy: clue="同伴正在办这件事。"
	elif task.get("placed",false): clue=task.label+"    /    落在地上，沿路找回"
	elif task.label!="": clue=task.label+("    /    已随身带好" if task.have else "    /    未带在身上")
	elif task.tracked: clue="追踪中    /    "+clue
	var rows=Type.BODY.get_multiline_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,415,s,3,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE).y
	draw_multiline_string(Type.BODY,Vector2(114,minf(447.,382.+rows)),clue,HORIZONTAL_ALIGNMENT_LEFT,414,17,2,BLUE,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)
	var saved=task.receipt.last if receipt() else page.get("previous","")
	if saved!="":
		path([Vector2(83,546),Vector2(88,552),Vector2(100,538)],BLUE,2.)
		letter(Vector2(113,553),saved,16,PALE,Type.BODY,412)

func showing_notice() -> bool:
	return slip.state in ["letter","read"] and insert()=="slip" and (not receipt() or nearby)

func draw_insert():
	if receipt() and not nearby:
		preload("res://scripts/campaign/contact_copy.gd").draw(self,current().receipt)
		return
	if leaves().size()<3: letter(Vector2(663,80),"支 线" if showing_notice() else "随身夹页",20,BLUE,Type.DISPLAY)
	if insert()=="thread":
		draw_thread(sheet().thread)
		return
	if insert()=="fare":
		load("res://scripts/campaign/ferry_counterfoil.gd").draw(self,reverse_ticket,sheet().returned)
		return
	if has_ticket() and show_sketch:
		load("res://scripts/campaign/porters_tag.gd").draw(self,reverse_ticket,sheet().tooth)
		return
	if has_sketch() and show_sketch:
		Sketch.draw(self,sheet().portraits,sheet().again)
		return
	var state=slip.state
	if leaves().size()==1: letter(Vector2(735 if showing_notice() else 784,80),slip.title,17,PALE)
	plate(Vector2(657,108),506,state!="blank")
	if state=="letter":
		draw_notice()
	elif state=="blank":
		entry(Vector2(680,146))
		letter(Vector2(699,417),"前门   /   A02",24,TEXT,Type.DISPLAY)
		rule(695,1070,435)
		var lines=slip.body.split("\n",false)
		letter(Vector2(700,474),lines[0],20,BLUE)
		letter(Vector2(700,509),lines[1],19,BLUE)
		letter(Vector2(700,562),lines[2],19,TEXT)
	else:
		letter(Vector2(693,160),"槐 荫 水 务",23,BLUE,Type.DISPLAY)
		letter(Vector2(843,160),"A02   /   NO. "+slip.edition,18,PALE,Type.INDEX,181,HORIZONTAL_ALIGNMENT_RIGHT)
		rule(692,1077,178,BLUE,1.5); rule(692,1077,182)
		if state=="read": draw_meter()
		else: draw_letter()
	clip(Vector2(1065,108))

# Two pieces of paper sewn into the fold, not another list of tasks.
func draw_thread(clue: Dictionary):
	plate(Vector2(657,108),506,false)
	letter(Vector2(690,164),clue.title,28,BLUE,Type.DISPLAY,340)
	rule(687,1081,182,BLUE,1.5); rule(687,1081,186)
	var top=Vector2(687,217)
	var lower=Vector2(701,346)
	scrap(top,clue.first,-.022,Color("f7efd8"))
	scrap(lower,clue.second,.014,Color("dbdfd1"))
	var a=top+Vector2(21,50)
	var b=lower+Vector2(21,51)
	var thread=PackedVector2Array()
	for i in 24:
		thread.append(a.bezier_interpolate(a+Vector2(-71,30),b+Vector2(-25,-23),b,i/23.))
	draw_polyline(thread,Color("5e291852"),5.,true)
	draw_polyline(thread,RED,2.8,true)
	for hole in [a,b]:
		draw_circle(hole,5.8,Color("b29a73"),false,1.6,true)
		draw_circle(hole,3.8,INSIDE,true,-1,true)
		edge(hole+Vector2(-6,-7),hole+Vector2(5,7),RED,2.2)
		edge(hole+Vector2(-6,7),hole+Vector2(5,-7),RED,2.)
	letter(Vector2(693,508),clue.note,20,BLUE,Type.BODY,398)
	rule(688,1082,518)
	if not buttons.has("recall"): seal(Vector2(1008,565),"留  存",-.09)
	clip(Vector2(1065,108))

func scrap(at: Vector2,row: Array,angle: float,paper: Color):
	draw_set_transform(at,angle)
	draw_rect(Rect2(1,4,382,104),Color("38271033"))
	draw_rect(Rect2(0,0,382,104),paper)
	draw_rect(Rect2(0,0,382,104),Color("5b482037"),false,1.)
	draw_dashed_line(Vector2(36,0),Vector2(36,104),RULE,1.,4.)
	letter(Vector2(51,33),row[0],17,BLUE,Type.BODY,323)
	rule(50,366,46)
	var is_time=":" in row[1]
	letter(Vector2(51,82),row[1],28 if is_time else 20,TEXT,Type.INDEX if is_time else Type.BODY,325)
	draw_set_transform(Vector2.ZERO)

func draw_notice():
	letter(Vector2(690,161),slip.heading,29,TEXT,Type.DISPLAY)
	seal(Vector2(987,149),slip.stamp)
	draw_rect(Rect2(PRINT.position+Vector2(2,4),PRINT.size).grow(5),Color("30241940"))
	draw_rect(PRINT.grow(5),Color("fff6dc"))
	draw_texture_rect(NOTICE,PRINT,false)
	draw_rect(PRINT,Color("34261077"),false,1.)
	letter(Vector2(691,490),slip.body,21,BLUE,Type.DISPLAY)
	rule(688,1079,507)
	if nearby:
		letter(Vector2(706,568),"不用开门",20,BLUE)
	else:
		draw_approach()

func journal_key() -> String:
	# The indicated action happens back in the world, outside cursor mode.
	return "View·J" if Pad.active else "J"

func draw_approach():
	if not slip.has("guide"):
		letter(Vector2(690,568),slip.hint,21,RED,Type.BODY,386,HORIZONTAL_ALIGNMENT_CENTER)
		return
	# Same three landmarks on both sides: where to stand, what to face, which key.
	door_symbol(Vector2(749,545),slip.state=="letter")
	sight_symbol(Vector2(883,545))
	var cap=Rect2(999,527,36,36)
	if Pad.active:
		Pad.glyph(self,cap,journal_key(),BLUE,true)
	else:
		draw_rect(cap,BLUE)
		rule(1002,1032,559,Color("fbf3cf7f"),1.5)
		letter(Vector2(999,553),"J",24,PAPER,Type.INDEX,36,HORIZONTAL_ALIGNMENT_CENTER)
	for x in [816,950]:
		edge(Vector2(x-18,545),Vector2(x+18,545),RED,1.8)
		path([Vector2(x+9,538),Vector2(x+18,545),Vector2(x+9,552)],RED,1.8)
	var labels=[slip.guide[0],slip.guide[1],"再打开值夜簿"]
	for i in 3: letter(Vector2(682+i*134,593),labels[i],17,TEXT,Type.BODY,134,HORIZONTAL_ALIGNMENT_CENTER)

func draw_meter():
	letter(Vector2(690,217),slip.heading,21,TEXT,Type.DISPLAY)
	seal(Vector2(1008,219),slip.stamp)
	if nearby:
		dial_face(Vector2(878,318),slip.number,slip.tenth)
		for i in 4:
			var box=Rect2(703+56*i,455,47,55)
			draw_rect(box,Color("194c561a"))
			draw_rect(box,RED if caret==i else BLUE,false,2. if i==caret else 1.)
			if value!="" and value[i]!=" ": letter(box.position+Vector2(0,42),value[i],36,BLUE,Type.INDEX,47,HORIZONTAL_ALIGNMENT_CENTER)
			elif caret==i: rule(box.position.x+10,box.end.x-10,box.end.y-10,RED,2.)
		letter(Vector2(700,561),correction if correction!="" else slip.body,17,RED if correction!="" else BLUE)
		letter(Vector2(700,594),"点击数字格调整读数" if Pad.active else "数字键填表，回车确认   /   也可点击调数",16,PALE)
	else:
		entry(Vector2(676,247),true)
		letter(Vector2(691,490),slip.body,20,BLUE)
		rule(688,1079,507)
		draw_approach()

func draw_letter():
	letter(Vector2(692,243),slip.heading,29,TEXT,Type.DISPLAY)
	if slip.stamp!="": seal(Vector2(1008,236),slip.stamp)
	for i in 6: rule(691,1075,310+i*34,Color("54767238"))
	var lines=slip.body.split("\n")
	for i in lines.size():
		letter(Vector2(695,303+34*i),lines[i],19,BLUE if i!=lines.size()-1 else TEXT)
	if nearby and slip.state in ["decide","listen"]:
		if slip.state=="decide":
			if pending=="":
				letter(Vector2(698,595),"头一次多挡三下",16,PALE,Type.BODY,174,HORIZONTAL_ALIGNMENT_CENTER)
				letter(Vector2(906,595),"维修材料  ×1",16,PALE,Type.BODY,174,HORIZONTAL_ALIGNMENT_CENTER)
			else: letter(Vector2(700,506),"只这一片。用掉就不能换了。",17,RED)
		else:
			letter(Vector2(700,514),"先合上本子，按 "+Pad.label("F")+" 关掉手电。" if torch else "听完再动。转身或走开就会中断。",17,RED)
	else:
		rule(693,1075,519)
		letter(Vector2(695,559),slip.hint,18,RED)
		if slip.state in ["listen","decide"]: letter(Vector2(695,594),"在门边看向它，再按 "+Pad.label("J")+" 翻到这里。",16,PALE)
