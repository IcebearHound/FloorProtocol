extends RefCounted
## Standalone facility shift only. The campaign uses the phone and the
## platform has a punched ticket. This panel never queues a server action.
const Signals=preload("res://scripts/facility_signals.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Bearing=preload("res://scripts/travel_bearing.gd")
const Stamp=preload("res://scripts/action_glyph_paths.gd")
const CASE=Rect2(128,26,1184,848)
const CLOSE=Rect2(1024,69,136,45)
const BACK=Rect2(929,633,79,44)
const NEXT=Rect2(1117,633,79,44)
const PAPER=Color("e9e6d8")
const DIM=Color("9bb1a8")
const DARK=Color("101c1b")
const SEAM=Color("354841")
const HOVER=Color("29413c")
const LIVE=Signals.SAFE
const AMBER=Signals.WAIT
const RED=Signals.STOP
const TABS=["本层须知","检修工单","任务导向","现场留底"]
const Sheets=preload("res://scripts/campaign/safe07_notices.gd")
const PER_PAGE=9
static var shell: Texture2D
static var lamps={}

static func standalone(g) -> bool:
	return g.phase=="playing" and not (is_instance_valid(g.campaign) and g.campaign.enabled) and not g.subway.active()

static func shown(g) -> bool:
	return standalone(g) and g.hud.rules_visible and g.hud.modal.is_empty() and not g.ui_block and not g.local_player.monitor and not g.hud.backpack.visible

static func tab(i: int,compact:=false) -> Rect2:
	if compact: return Rect2(244+174*i,178,170,51)
	return Rect2(244+202*i,178,166 if i==3 else 193,51)

# There is no phone in an independent night shift. Show the fourth
# divider only after a real sheet has been found, with no empty slots
# for undiscovered prints (in particular the unlisted floor).
static func leaves(s: Dictionary) -> Dictionary:
	if s.get("imprints",{}).is_empty(): return {}
	var pages_found={}
	var entries=preload("res://scripts/campaign/safe07_underprint.gd").transcript(s,1)
	for id in entries:
		if entries[id].has("cutting"): pages_found[id]=entries[id]
	return pages_found

static func thumb(i: int,count:=12) -> Rect2:
	# Keep both rows in the lightbox when the October exhibits are filed.
	var across=maxi(6,ceili(count*.5))
	var pitch=492./across
	return Rect2(710+pitch*(i%across),512+86*floori(float(i)/across),pitch-6.,76.)

static func turn_sheet(g,items: Dictionary,step: int):
	if items.is_empty(): return
	var ids=items.keys()
	var current=maxi(0,ids.find(g.hud.journal_leaf))
	var next=ids[posmod(current+step,ids.size())]
	if next==g.hud.journal_leaf: return
	g.hud.journal_leaf=next
	g.sound.ui("tab")

static func progress(i: int) -> Rect2:
	return Rect2(802,279+48*i,394,45)

static func ticket(i: int,count: int) -> Rect2:
	var height=384/maxi(3,count)
	return Rect2(244,280+height*i,952,height-5)

static func target(i: int) -> Rect2:
	return Rect2(244,248+42*i,952,39)

static func pages(guide) -> int:
	return maxi(1,ceili(guide.entries.size()/float(PER_PAGE)))

static func follow(guide):
	for i in range(guide.entries.size()):
		if guide.entries[i].key==guide.selected:
			guide.page=i/PER_PAGE
			return

static func select(g,index: int):
	if index==g.hud.journal_page: return
	g.hud.journal_page=index
	if index==2: follow(g.guidance)
	g.sound.ui("tab")

static func flip(g,step: int):
	var guide=g.guidance
	var page=clampi(guide.page+step,0,pages(guide)-1)
	if page==guide.page: return
	guide.page=page
	g.sound.ui("tab")

static func has_stop(guide,key: String) -> bool:
	if not key.is_empty():
		for entry in guide.entries:
			if entry.key==key: return true
	return false

static func trace(g,key: String):
	if not has_stop(g.guidance,key): return
	g.guidance.track(key)
	if g.guidance.selected!=key: return
	follow(g.guidance)
	g.sound.ui("confirm")

static func tickets(g) -> Array:
	var out=[]
	var s=g.state
	var proof=s.has("double_entry")
	for i in range(s.orders.size()):
		var job=s.orders[i]
		if not job.active: continue
		var key=("order_console_" if job.seen else "order_note_")+str(i)
		if proof: key=preload("res://scripts/campaign/double_entry.gd").STATION if job.seen else "reception"
		var line={
			"i":i,"done":job.done,"seen":job.seen,
			"name":"档案冲印" if proof else g.orders.NAMES[i],
			"source":"接待台回执" if proof else g.orders.NOTE_ROOMS[i],
			"station":"档案室" if proof else g.orders.ROOMS[i],
			"key":key if not job.done and has_stop(g.guidance,key) else "",
			"reading":[],
		}
		# A replicated job contains the solution before the paper is found.
		# Only the handwritten clue may cross to the display, never the code.
		if job.seen and not job.done:
			var clue=g.orders.clue(i)
			line.reading=clue.split("   " if i%2 else " → ",false)
		out.append(line)
	return out

static func checklist(g) -> Array:
	var s=g.state
	var power=""
	var wing=""
	var archive=""
	# Pick the same live objective as the compass, including the pre-relay
	# jobs and dropped case. Never offer a completed or missing stop.
	for entry in g.guidance.entries:
		var key=entry.key
		if power.is_empty() and (key=="power" or key.begins_with("loose_fuse_") or s.get("containers",{}).get(key,{}).get("items",{}).get("fuse",0)>0): power=key
		if wing.is_empty() and not entry.optional and (key.begins_with("relay_") or key.begins_with("facility_")): wing=key
		if key in ["archive","dossier","exit"]: archive=key
	var fuses=2 if s.get("fuses_installed",false) else mini(2,int(s.team_fuses)+int(s.get("fuses_inserted",0)))
	var relays=s.wing_relays.values().count(true)
	return [
		["visitors","访客核验",s.visitor_index,s.visitor_required,s.reception_done,"reception" if has_stop(g.guidance,"reception") else ""],
		["fuse","主配电" if fuses>=2 else "保险丝",fuses,2,s.power_done,power],
		["repair","检修工单",s.orders_done,s.orders_required,s.orders_done>=s.orders_required,"tickets"],
		["relay","翼区中继",relays,3,relays>=3,wing],
		["file","出楼档案",int(s.archive_done)+int(s.case_delivered),2,s.case_delivered,archive],
	]

static func input(g,event: InputEvent) -> bool:
	var h=g.hud
	if not event is InputEventKey and not event is InputEventMouseButton: return false
	var items=leaves(g.state)
	var count=3 if items.is_empty() else 4
	if event is InputEventKey and event.pressed and not event.echo:
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if key in [KEY_ESCAPE,KEY_R]:
			h.toggle_rules()
			return true
		if key>=KEY_1 and key<KEY_1+count:
			select(g,key-KEY_1)
			return true
		if key in [KEY_LEFT,KEY_RIGHT]:
			select(g,posmod(h.journal_page+(-1 if key==KEY_LEFT else 1),count))
			return true
		if h.journal_page in [2,3] and key in [KEY_PAGEUP,KEY_PAGEDOWN]:
			if h.journal_page==3: turn_sheet(g,items,-1 if key==KEY_PAGEUP else 1)
			else: flip(g,-1 if key==KEY_PAGEUP else 1)
			return true
	if not event is InputEventMouseButton or not event.pressed: return false
	if h.journal_page in [2,3] and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
		if h.journal_page==3: turn_sheet(g,items,1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
		else: flip(g,1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
		return true
	if event.button_index!=MOUSE_BUTTON_LEFT: return false
	var at=h.canvas.get_global_transform_with_canvas().affine_inverse()*event.position
	if CLOSE.has_point(at):
		h.toggle_rules()
		return true
	for i in range(count):
		if tab(i,count==4 and Pad.active).has_point(at):
			select(g,i)
			return true
	match h.journal_page:
		0:
			var jobs_left=checklist(g)
			for i in range(jobs_left.size()):
				if not progress(i).has_point(at): continue
				var key=jobs_left[i][5]
				if key=="tickets": select(g,1)
				elif not jobs_left[i][4]: trace(g,key)
				break
		1:
			var jobs=tickets(g)
			for i in range(jobs.size()):
				if ticket(i,jobs.size()).has_point(at):
					trace(g,jobs[i].key)
					break
		2:
			var guide=g.guidance
			if BACK.has_point(at): flip(g,-1)
			elif NEXT.has_point(at): flip(g,1)
			else:
				for i in range(PER_PAGE):
					var index=guide.page*PER_PAGE+i
					if index>=guide.entries.size(): break
					if target(i).has_point(at):
						trace(g,guide.entries[index].key)
						break
		3:
			for i in items.size():
				if not thumb(i,items.size()).has_point(at): continue
				h.journal_leaf=items.keys()[i]
				g.sound.ui("tab")
				break
	return true

# Use the same 48 and 72 s clocks as the floor. The alarm phase and the
# enforcement phase are intentionally separate: there is time to react.
static func rule_state(key: String,s: Dictionary,p) -> Array:
	var t=fmod(float(s.elapsed),48.)
	match key:
		"bell":
			if t>=40 and t<44: return ["走廊止步","留在房间里可以继续工作。","解禁",44.-t,4.,RED]
			if t>=36 and t<40: return ["走廊准备停步","二铃响后停 4 秒。室内不受影响。","二铃",40.-t,4.,AMBER]
			return ["二铃后停步","首铃预警 4 秒，二铃后在走廊停 4 秒。","首铃",fposmod(36.-t,48.),40.,LIVE]
		"light":
			var help="按 Y 关手电" if Pad.active else "按 F 关手电"
			if s.get("blackout",false): return ["应急供电","黄灯熄灭。恢复供电后留意走廊。","断电",0.,0.,DIM]
			if t>=30 and t<39:
				var lit=p.effective_flashlight()
				return ["黄灯亮起",help+"，避开走廊监控。" if lit else "手电已关闭。离开走廊再打开。","熄灯",39.-t,9.,(RED if t>=32 else AMBER) if lit else LIVE]
			return ["黄灯时关闭手电","灯变黄后，2 秒内"+help+"。","黄灯",fposmod(30.-t,48.),39.,LIVE]
		"quiet":
			t=fmod(float(s.elapsed),Signals.Quiet.PERIOD)
			var now=t>=Signals.Quiet.START
			var left=(Signals.Quiet.PERIOD if now else Signals.Quiet.START)-t
			var span=Signals.Quiet.PERIOD-Signals.Quiet.START if now else Signals.Quiet.START
			return [Signals.LABELS.quiet[1] if now else "静默时段","蹲着走，别跑跳、喊话、摔门或启动有声设备。","解禁" if now else "静默",left,span,AMBER if now else LIVE]
	var down=p.crouching
	return ["红框门低姿通行","经过北侧红框门前先蹲下。","已蹲下" if down else ("B" if Pad.active else "Ctrl"),0.,0.,LIVE if down else AMBER]

# The native monitor and the painted hit regions both use the HUD's
# 1440 x 900 canvas. The metal rim is not a clickable margin.
static func label(h,x: float,y: float,words: String,px: int,color: Color,width=-1,align=HORIZONTAL_ALIGNMENT_LEFT,font: Font=Ink.BODY):
	h.canvas.draw_string(font,Vector2(x,y),words,align,width,px,color)

static func number(h,x: float,y: float,words: String,px: int,color: Color,width=-1):
	label(h,x,y,words,px,color,width,HORIZONTAL_ALIGNMENT_CENTER,Ink.INDEX)

static func fit(words: String,limit: float,size: int) -> String:
	if Ink.BODY.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x<=limit: return words
	var base=words
	while not base.is_empty():
		base=base.left(-1)
		if Ink.BODY.get_string_size(base+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,size).x<=limit: break
	return base+"…"

static func cap(h,x: float,y: float,key: String,button: String,color: Color,width=31):
	var area=Rect2(x,y,width,29)
	if Pad.active and Pad.glyph(h.canvas,area,button,color): return
	h.rect(area,Color("142221"),color)
	label(h,x,y+20,key,15,color,width,HORIZONTAL_ALIGNMENT_CENTER)

const SIGNS={
	"visitors":'<circle cx="8" cy="7" r="3.5"/><path d="M2 19v-2q0-5 6-5t6 5v2zM15 10l2 2 5-6"/>',
	"fuse":'<path d="M6 12h12m-16 0h2m16 0h2M4 8h16v8H4zm3 0v8m10-8v8"/>',
	"relay":'<path d="M6 13a5 5 0 0 1 0-8m-3 11A10 10 0 0 1 3 2m15 3a5 5 0 0 1 0 8m3-11a10 10 0 0 1 0 14M12 11l-4 10 4-3 4 3z"/><circle cx="12" cy="9" r="2"/>',
	"file":'<path d="M2 6h8l2 2h10v12H2zm0 5h20M8 14h8"/>',
	"eye":'<path d="M1 12Q12-3 23 12Q12 27 1 12z"/><circle cx="12" cy="12" r="4"/>',
	"scan":'<path d="M21 10a9 9 0 1 1-6-6m2.5 8a5.5 5.5 0 1 1-6-5.5M12 12l8-8"/><circle cx="12" cy="12" r="1"/>',
	"wardrobe":'<path d="M5 21V3h14v18zM9 7h6m-6 3h6m0 6v-2"/>',
	"ok":'<path d="M3 12l6 6L21 5"/>',
	"next":'<path d="M5 12h14m-6-6 6 6-6 6"/>',
	"prev":'<path d="M5 12h14M11 6l-6 6 6 6"/>',
	"clock":'<circle cx="12" cy="12" r="9"/><path d="M12 6v6l3 2"/>',
}
static func icon(h,key: String,x: float,y: float,d: float,color: Color):
	if not lamps.has(key):
		if Signals.PATHS.has(key): lamps[key]=Signals.icon(key)
		else:
			var shape=SIGNS[key] if SIGNS.has(key) else Stamp.PATHS[key]
			var im=Image.new()
			im.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="80" height="80" fill="none" stroke="white" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.8">%s</svg>'%shape)
			im.generate_mipmaps()
			lamps[key]=ImageTexture.create_from_image(im)
	h.canvas.draw_texture_rect(lamps[key],Rect2(x-d*.5,y-d*.5,d,d),false,color)

static func draw(h,g,p,s):
	if not shell: shell=load("res://assets/night_round/shift_log.png")
	h.rect(Rect2(0,0,1440,900),Color("030606b3"))
	h.canvas.draw_texture_rect(shell,CASE,false)
	var mouse=Pad.pointer_at(h.canvas)
	var left=Vector2(244,96)
	# Old stencilled metal: the power lamp and the two grille vents belong
	# to the shell; the clock and the selection are behind the glass.
	h.rect(Rect2(231,76,55,32),Color("cab892"))
	number(h,232,101,"07",22,Color("252523"),53)
	label(h,left.x+65,101,"夜 班 交 接 台",22,PAPER)
	h.line(Vector2(482,79),Vector2(482,105),Color("807966"))
	label(h,510,99,g.ROLES[p.role],18,AMBER)
	label(h,611,99,fit(str(p.name_tag),352.,18),18,PAPER)
	var over=CLOSE.has_point(mouse)
	h.rect(CLOSE,Color("554933") if over else Color("171815bf"),AMBER if over else Color("7f7867"))
	cap(h,1039,77,"R","B",AMBER if over else PAPER)
	label(h,1089,99,"收起",18,PAPER)
	var items=leaves(s)
	var compact=Pad.active and not items.is_empty()
	if h.journal_page==3 and items.is_empty(): h.journal_page=0
	for i in range(3 if items.is_empty() else 4):
		var box=tab(i,compact)
		var x=box.position.x
		var chosen=h.journal_page==i
		over=box.has_point(mouse)
		var ink=LIVE if chosen else PAPER if over else DIM
		h.rect(box,Color("1b3731") if chosen else HOVER if over else Color("101918"))
		if chosen: h.rect(Rect2(x,226,box.size.x,3),LIVE)
		if Pad.active: icon(h,["alarm_on","repair","track","file"][i],x+36,203,26,ink)
		else: cap(h,x+23,189,str(i+1),"",ink)
		label(h,x+(64 if i==3 else 72),211,TABS[i],21,ink)
	if compact:
		cap(h,949,189,"","LB",DIM)
		cap(h,991,189,"","RB",DIM)
	elif Pad.active:
		cap(h,856,189,"","LB",DIM)
		cap(h,901,189,"","RB",DIM)
		label(h,947,210,"切换",16,DIM)
	var time=ceili(maxf(0,s.remaining))
	var tint=RED if time<90 else AMBER
	icon(h,"clock",1052,202,26,tint)
	number(h,1076,217,"%02d:%02d"%[time/60,time%60],37,tint,120)
	match h.journal_page:
		0: overview(h,g,p,s,mouse)
		1: repairs(h,g,s,mouse)
		2: routes(h,g,p,mouse)
		3: originals(h,items,mouse)
	# Printed below the screen, between the two metal ribs.
	var rail=["查阅时，夜班照常计时","同伴查到的读数会同步到这里","直线距离   /   收起后跟随路标","同班留底   /   对准现场规程即可收录"][h.journal_page]
	label(h,536,788,rail,16,Color("d1c5aa"),368,HORIZONTAL_ALIGNMENT_CENTER)

static func place_sheet(h,key: String,area: Rect2):
	if not h.journal_prints.has(key): h.journal_prints[key]=Sheets.cutting(key)
	var texture=h.journal_prints[key]
	var span=texture.get_size()
	var ratio=minf(area.size.x/span.x,area.size.y/span.y)
	h.canvas.draw_texture_rect(texture,Rect2(area.get_center()-span*ratio*.5,span*ratio),false)

static func originals(h,items: Dictionary,mouse: Vector2):
	var ids=items.keys()
	if not items.has(h.journal_leaf): h.journal_leaf=ids[0]
	var page=items[h.journal_leaf]
	place_sheet(h,page.cutting,Rect2(244,248,426,426))
	h.line(Vector2(688,251),Vector2(688,674),Color("575155"))
	label(h,710,276,page.source,23,AMBER)
	number(h,1070,278,"%02d / %02d"%[ids.find(h.journal_leaf)+1,ids.size()],24,PAPER,126)
	h.canvas.draw_multiline_string(Ink.BODY,Vector2(710,323),page.text,HORIZONTAL_ALIGNMENT_LEFT,482.,19,6,PAPER,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)
	label(h,710,490,"原件留底",18,AMBER)
	if ids.size()>1:
		label(h,845,490,"选择下方原件" if Pad.active else "滚轮  /  PgUp  PgDn   翻页",16,PAPER,350,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in ids.size():
		var slot=thumb(i,ids.size())
		var active=ids[i]==h.journal_leaf
		var hot=slot.has_point(mouse)
		place_sheet(h,items[ids[i]].cutting,slot.grow(-5.))
		h.canvas.draw_rect(slot,AMBER if active else PAPER if hot else Color("4c4643"),false,2. if active else 1.)

static func overview(h,g,p,s,mouse: Vector2):
	label(h,244,264,"本班警戒",17,DIM)
	label(h,802,264,"交接进度",17,DIM)
	icon(h,"track",1071,257,19,LIVE)
	var aiming=g.guidance.selected
	label(h,1090,264,"选择追踪",16,LIVE,106,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in range(s.rules.size()):
		var key=s.rules[i]
		var state=rule_state(key,s,p)
		var y=279+106*i
		var ink=state[5]
		h.rect(Rect2(244,y,530,99),DARK)
		h.rect(Rect2(244,y,4,99),ink)
		var center=Vector2(294,y+49)
		h.canvas.draw_circle(center,31,SEAM,false,2.5,true)
		if state[4]>0:
			h.canvas.draw_arc(center,31,-PI/2,-PI/2+TAU*state[3]/state[4],48,ink,3.,true)
		icon(h,key,center.x,center.y,35,ink)
		label(h,344,y+38,state[0],22,ink)
		label(h,344,y+72,state[1],16,PAPER)
		if state[4]>0:
			label(h,676,y+37,state[2],15,DIM)
			number(h,713,y+40,"%02ds"%ceili(state[3]),22,ink,50)
		else:
			if key=="crouch" and not p.crouching: cap(h,708,y+15,"Ctrl","B",ink,46)
			else: label(h,684,y+38,state[2],16,ink,72,HORIZONTAL_ALIGNMENT_RIGHT)
	if s.rules.is_empty():
		icon(h,"ok",290,325,29,LIVE)
		label(h,332,332,"本班无需警戒",20,LIVE)
	var stops=checklist(g)
	for i in range(stops.size()):
		var row=stops[i]
		var r=progress(i)
		var key=row[5]
		var chosen=not key.is_empty() and key==aiming and not row[4]
		var hover=r.has_point(mouse) and not key.is_empty() and (not row[4] or key=="tickets")
		var y=r.position.y
		var ink=LIVE if row[4] or chosen else PAPER if hover else DIM
		h.rect(r,HOVER if hover else Color("16352e") if chosen else DARK)
		icon(h,row[0],828,y+22,24,ink)
		label(h,854,y+29,row[1],18,ink if row[4] or chosen else PAPER)
		var ready=row[0]=="fuse" and row[2]==2 and not row[4]
		var status="待校准" if ready else "已入柜" if row[0]=="file" and row[4] else "已封存" if row[0]=="file" and row[2]==1 else "待封存" if row[0]=="file" else "%d / %d"%[row[2],row[3]]
		var tone=AMBER if ready or not row[4] and not chosen else ink
		var n=maxi(1,row[3])
		for j in range(n):
			var gap=91./n
			h.rect(Rect2(965+j*gap,y+18,gap-4,9),tone if j<row[2] else SEAM)
		label(h,1068,y+29,status,16,tone,70,HORIZONTAL_ALIGNMENT_RIGHT)
		if chosen: icon(h,"track",1169,y+22,22,LIVE)
		elif row[4]: icon(h,"ok",1169,y+22,22,LIVE)
		elif not key.is_empty(): icon(h,"next",1169,y+22,23,ink)
	var case_status=g.director.case_status()
	label(h,802,547,fit(case_status,394.,17),17,RED if s.case_ground else DIM)
	h.line(Vector2(244,504),Vector2(774,504),SEAM)
	icon(h,"eye",259,531,27,AMBER)
	label(h,286,538,"凝视客",18,AMBER)
	var tips=[
		["eye","显形","短暂直视，让它停步。别一直盯着。"],
		["scan","隐身","用监控雷达扫描，再发显形脉冲。"],
		["wardrobe","藏身","久躲会引来查看。柜门把手一转就走。"],
	]
	for i in range(3):
		var y=569+i*41
		icon(h,tips[i][0],261,y,25,DIM)
		label(h,287,y+7,tips[i][1],17,DIM)
		label(h,359,y+7,tips[i][2],18,PAPER)
	h.line(Vector2(802,560),Vector2(1196,560),SEAM)
	# These are field controls. Inside the reader RB turns the page.
	label(h,802,596,"收起后，在背包使用电池和工具",16,DIM)
	var tool="警戒闪光" if p.role==1 else "工具补电"
	label(h,1049,596,tool+"  × %d"%p.tool_charges,17,LIVE if p.tool_charges>0 else DIM,147,HORIZONTAL_ALIGNMENT_RIGHT)
	var tool_keys=[["B","RB","背包"],["H","View·H","急救"],["X","View·X","诱饵"],["G","十字→","放下手中物"],["Space","A","跳跃"],["F","Y","手电"],["Ctrl","B","低姿"]]
	for i in range(tool_keys.size()):
		var key=tool_keys[i]
		var y=614 if i<4 else 650
		var x=802+90*i if i<4 else 802+127*(i-4)
		var w=54 if not Pad.active and key[0]=="Space" else 41 if not Pad.active and key[0]=="Ctrl" else 29
		cap(h,x,y,key[0],key[1],DIM,w)
		label(h,x+w+7,y+20,key[2],16,PAPER)

static func repairs(h,g,s,mouse: Vector2):
	var jobs=tickets(g)
	label(h,244,264,"完工   %d / %d"%[s.orders_done,s.orders_required],17,AMBER)
	label(h,455,264,"查记录",16,DIM)
	label(h,621,264,"到现场",16,DIM)
	label(h,763,264,"抄录读数",16,DIM)
	label(h,1070,264,"选择追踪",16,LIVE,116,HORIZONTAL_ALIGNMENT_CENTER)
	for i in range(jobs.size()):
		var job=jobs[i]
		var r=ticket(i,jobs.size())
		var y=r.get_center().y
		var hot=not job.key.is_empty() and r.has_point(mouse)
		var chosen=not job.key.is_empty() and g.guidance.selected==job.key
		var ink=DIM if job.done else AMBER if not job.seen else LIVE
		h.rect(r,HOVER if hot else Color("16332d") if chosen else Color("0e1716") if job.done else DARK)
		h.rect(Rect2(r.position,Vector2(4,r.size.y)),ink if not job.done else SEAM)
		h.rect(Rect2(263,y-18,44,36),Color("0c1514"),ink if hot else SEAM)
		number(h,263,y+10,"%02d"%(job.i+1),24,ink,44)
		label(h,327,y+7,job.name,19,DIM if job.done else PAPER)
		label(h,455,y+7,job.source,17,AMBER if not job.seen and not job.done else DIM)
		icon(h,"next",589,y,22,SEAM if job.done else DIM)
		label(h,621,y+7,job.station,17,LIVE if job.seen and not job.done else DIM)
		if job.done:
			for j in range(3): h.rect(Rect2(764+20*j,y-4,14,8),Color("609887"))
			label(h,842,y+7,"已校准",17,DIM)
		elif job.reading.is_empty():
			icon(h,"read",775,y,24,AMBER)
			label(h,800,y+7,"等交档回执" if s.has("double_entry") else "还没查到记录",17,AMBER)
		elif job.reading.size()==1: label(h,763,y+7,job.reading[0],17,AMBER)
		else:
			for j in range(job.reading.size()):
				var text=job.reading[j]
				var x=763+98*j
				var width=49 if job.i%2==0 else 91
				h.rect(Rect2(x,y-18,width,36),Color("070e0d"),SEAM)
				if job.i%2==0:
					number(h,x,y+10,text,24,LIVE,width)
					if j<2: icon(h,"next",x+73,y,21,DIM)
				else: label(h,x,y+6,text,17,LIVE,width,HORIZONTAL_ALIGNMENT_CENTER)
		if not job.done and not chosen and not job.key.is_empty():
			h.rect(Rect2(1069,y-20,115,40),ink if hot else Color.TRANSPARENT,ink if hot else SEAM)
		var tone=DARK if hot and not chosen else LIVE if chosen else ink
		icon(h,"ok" if job.done else "track",1094,y,21,tone)
		var action="已完成" if job.done else "追踪中" if chosen else "待交接" if job.key.is_empty() else "去检修" if job.seen else "查记录"
		label(h,1113,y+6,action,17,tone)
	if jobs.size()<3:
		h.line(Vector2(244,568),Vector2(1196,568),SEAM)
		for i in range(3):
			var x=259+316*i
			icon(h,["read","track","repair"][i],x+22,619,32,DIM)
			label(h,x+55,626,["先查同编号的纸条","追踪检修点","按读数调整旋钮"][i],18,DIM)
			if i<2: icon(h,"next",x+268,619,27,SEAM)

static func routes(h,g,p,mouse: Vector2):
	var guide=g.guidance
	if guide.entries.is_empty():
		icon(h,"ok",679,428,38,LIVE)
		label(h,728,435,"暂无待办",21,DIM)
	for i in range(PER_PAGE):
		var index=guide.page*PER_PAGE+i
		if index>=guide.entries.size(): break
		var job=guide.entries[index]
		var r=target(i)
		var y=r.get_center().y
		var chosen=job.key==guide.selected
		var urgent=job.key=="rescue" or job.key=="valve"
		var over=r.has_point(mouse)
		var tint=RED if urgent else LIVE if chosen else DIM if job.optional else PAPER
		h.rect(r,HOVER if over else Color("16352e") if chosen else Color("101b19") if i%2==0 else Color("0c1514"))
		if chosen: h.rect(Rect2(r.position,Vector2(4,r.size.y)),tint)
		number(h,256,y+8,"%02d"%(index+1),18,tint,44)
		var tag="紧急" if urgent else "支线" if job.optional else "交接"
		label(h,322,y+6,tag,16,tint if chosen or urgent else DIM)
		label(h,405,y+7,fit(str(job.label).trim_prefix("可选 · ").trim_prefix("紧急 · "),454,18),18,tint)
		# Untraced stops on a different storey have a floor, not a walking
		# bearing. The selected row follows the exact leg shown on the dial.
		var meters=guide.walking_distance(job)
		if meters>=0:
			var next_point=guide.waypoint if chosen and guide.routed and guide.route_at>0. else job.pos
			var at=Vector2(906,y)
			var dir=Bearing.planar(next_point-p.position,p.yaw)
			if dir.length_squared()>.01 and meters>1:
				var side=dir.orthogonal()*7
				h.canvas.draw_colored_polygon(PackedVector2Array([at+dir*12,at-dir*9+side,at-dir*5,at-dir*9-side]),tint)
			else: h.canvas.draw_circle(at,4.,tint)
			number(h,941,y+8,"%d m"%meters,19,tint,65)
		if not g.subway.active():
			var levels=preload("res://scripts/campaign/safe07_levels.gd")
			number(h,1014,y+8,"B%d"%levels.number(levels.public_pin(job.pos)),18,tint,45)
		var ink=LIVE if chosen else PAPER if over else DIM
		icon(h,"track" if chosen else "next",1087,y,21,ink)
		label(h,1113,y+6,"追踪中" if chosen else "追踪",17,ink)
	if not guide.entries.is_empty():
		for i in range(2):
			var x=244+i*45
			cap(h,x,641,"]" if i else "[","View·]" if i else "View·[",PAPER)
		label(h,344,663,"切换追踪",17,DIM)
	if pages(guide)>1:
		label(h,653,663,"右摇杆翻页" if Pad.active else "滚轮  /  PgUp  PgDn",16,DIM,248,HORIZONTAL_ALIGNMENT_RIGHT)
		for i in range(2):
			var r=NEXT if i else BACK
			var enabled=guide.page<pages(guide)-1 if i else guide.page>0
			h.rect(r,HOVER if enabled and r.has_point(mouse) else DARK,SEAM if enabled else DARK)
			icon(h,"next" if i else "prev",r.get_center().x,r.get_center().y,28,LIVE if enabled else SEAM)
		number(h,1008,664,"%d  /  %d"%[guide.page+1,pages(guide)],22,PAPER,109)
