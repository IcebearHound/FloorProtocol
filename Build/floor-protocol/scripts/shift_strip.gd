extends RefCounted
const Frame=preload("res://scripts/field_frame.gd")
## The independent 07 shift. The field guide owns selection and routing;
## this is one passive instrument on the existing 1440 x 900 canvas.
const Ink=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const Bearing=preload("res://scripts/travel_bearing.gd")
const Levels=preload("res://scripts/campaign/safe07_levels.gd")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const Items=preload("res://scripts/item_icons.gd")
const ShiftUse=preload("res://scripts/shift_use.gd")
const Brief=preload("res://scripts/facility_brief.gd")
const FACE=preload("res://assets/dispatch_pad/field_remote.png")
const PAPER=Color("f6eed9")
const DIM=Color("b6c9be")
const EDGE=Color("506663")
const GLASS=Color("081719e8")
const JADE=Color("89eed6")
const AMBER=Color("ffcb86")
const ALERT=Color("ff8868")
const SLOTS=["battery","aid","lure","tool"]
const SLOT_KEYS={"aid":"H","lure":"X"}

static func draw(h,objective: String,aim=null):
	var g=h.game
	var p=g.local_player
	var s: Dictionary=g.state
	var blocked=g.ui_block or h.rules_visible or h.modal!="" or p.monitor or h.backpack.visible or p.downed or g.pointer.blocked()
	Frame.dock(h.canvas,Frame.NE)
	clock(h.canvas,p,s.get("remaining",720.),not blocked and not p.badge and p.detector and (p.emf_until>0. or p.inventory.equipped=="detector"))
	Frame.dock(h.canvas)
	if blocked: return
	var guide=g.guidance
	var job: Dictionary=guide.current()
	if not job.is_empty() and not g.world.targets.has(job.key):
		# A dropped fuse has a live ledger position, not a station Area3D.
		if not job.key.begins_with("loose_") or guide.destination(job.key).is_empty(): job={}
	var meters=-1 if job.is_empty() else guide.walking_distance(job)
	navigator(h.canvas,p,guide,job,objective,s,meters)
	# A strip drawn on its own has no shared world marker layer.
	if not is_instance_valid(h.get("facility_markers")) and meters>=0:
		var routed=guide.routed and guide.route_at>0.
		pin(h.canvas,p,job,guide.waypoint if routed else job.pos,routed,ALERT if job.key=="rescue" else JADE,aim)
	var pursuit=preload("res://scripts/exposure_hunt.gd").seconds(s,p.peer_id)
	if p.exposure>0. or pursuit>0:
		Frame.dock(h.canvas,Frame.NW)
		exposure(h.canvas,p.exposure,pursuit)
		Frame.dock(h.canvas)
	if s.get("grip",{}).get(p.peer_id,0.)>0.: return
	var usable=g.pointer.gameplay() and not p.hidden and not p.traversing and not p.lift_riding and not p.revive_target
	equipment(h.canvas,p,h.backpack.pack.quick,s.get("case_carrier",0)==p.peer_id,usable)
	if s.get("elapsed",0.)<12. and usable: intro(h.canvas,not ShiftUse.verb(p,"terminal").is_empty())

# A strip of the remote's rubbed lower enamel, not a new texture per gauge.
static func plate(c: CanvasItem,area: Rect2):
	c.draw_rect(area,Color("071214b8"))
	c.draw_texture_rect_region(FACE,area,Rect2(142,780,1248,165),Color("69b2a69a"))
	c.draw_rect(Rect2(area.position,Vector2(area.size.x,1)),Color("acbdab94"))
	c.draw_rect(Rect2(area.end-Vector2(area.size.x,2),Vector2(area.size.x,2)),Color("071013ba"))

static func text(c: CanvasItem,x: float,y: float,value: String,px: int,ink: Color):
	c.draw_string(Ink.BODY,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

static func number(c: CanvasItem,x: float,y: float,value: String,px: int,ink: Color):
	c.draw_string(Ink.INDEX,Vector2(x-70,y),value,HORIZONTAL_ALIGNMENT_RIGHT,70,px,ink)

static func fit(value: String,width: float,px: int) -> String:
	if Ink.BODY.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=width: return value
	var count=mini(value.length()-1,ceili(width/px)*2)
	while count>0 and Ink.BODY.get_string_size(value.left(count)+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
		count-=1
	return value.left(count)+"…"

static func button(key: String) -> String:
	return "" if Pad.cursor else Pad.token(key)

static func cap(c: CanvasItem,x: float,y: float,key: String,ink: Color):
	if Pad.glyph(c,Rect2(x-13,y-13,26,26),button(key),ink): return
	var w=23. if key.length()==1 else 39. if key!="WASD" else 48.
	var box=Rect2(x-w*.5,y-11,w,22)
	c.draw_texture_rect_region(FACE,box.grow(1.),Rect2(69,380,272,187),Color("9bb4a9"))
	c.draw_rect(box,Color(ink,.68),false,1.)
	var font=Ink.BODY if key in ["空格","左键","右键"] else Ink.INDEX
	c.draw_string(font,Vector2(box.position.x,y+5),key,HORIZONTAL_ALIGNMENT_CENTER,w,14,ink)

static func clock(c: CanvasItem,p,remaining: float,probe: bool):
	var seconds=ceili(maxf(0.,remaining))
	var ink=ALERT if remaining<90. else PAPER
	# A live EMF readout already owns an identical terminal battery meter.
	plate(c,Rect2(1264,32,128,43) if probe else Rect2(1135,32,257,43))
	if not probe:
		var level=clampf(p.battery,0.,100.)
		var cell=ALERT if level<5. else AMBER if level<20. else DIM
		text(c,1147,59,"终端",15,cell)
		c.draw_rect(Rect2(1186,47,23,13),cell,false,1.5)
		c.draw_rect(Rect2(1210,51,2,5),cell)
		if level>0.: c.draw_rect(Rect2(1189,50,maxf(1.,.17*level),7),cell)
		number(c,1253,60,"%d%%"%floori(level),17,cell)
		c.draw_rect(Rect2(1263,41,1,25),EDGE)
	text(c,1276,59,"封楼",15,ink)
	number(c,1379,63,"%02d:%02d"%[seconds/60,seconds%60],25,ink)

static func dial(c: CanvasItem,direction: Vector2,ink: Color):
	var center=Vector2(87,81)
	c.draw_circle(center,37.,GLASS,true,-1.,true)
	c.draw_circle(center,36.,EDGE,false,1.5,true)
	for i in 12:
		var d=Vector2.UP.rotated(i*TAU/12.)
		c.draw_line(center+d*(27 if i%3==0 else 30),center+d*33,DIM if i%3==0 else EDGE,1.6,true)
	if direction==Vector2.ZERO:
		Signs.stamp(c,center,"register",30,DIM)
		return
	var angle=direction.angle()
	var side=direction.orthogonal()
	c.draw_arc(center,36.,angle-.41,angle+.41,15,ink,3.,true)
	c.draw_colored_polygon(PackedVector2Array([center+direction*24,center-direction*15+side*11,center-direction*9,center-direction*15-side*11]),ink)
	c.draw_circle(center,3.,GLASS,true,-1.,true)

# Reserve the whole waypoint pin, including its tip, outside the crosshair,
# interaction card and badge. The dial remains readable when the pin yields.
static func projection(camera: Camera3D,waypoint: Vector3,scale: Vector2,occupied=true,origin:=Vector2.ZERO) -> Vector2:
	if not is_instance_valid(camera) or camera.is_position_behind(waypoint): return Vector2.INF
	var point=(camera.unproject_position(waypoint)-origin)/scale
	if not Rect2(198,271,1044,309).has_point(point): return Vector2.INF
	if Rect2(650,399,140,130).has_point(point) or (occupied and Rect2(406,473,628,210).has_point(point)): return Vector2.INF
	return point.round()

static func pin(c: Control,p,job: Dictionary,waypoint: Vector3,routed: bool,ink: Color,aim):
	if p.hold_key==job.key or aim==job.key: return
	var point=projection(p.camera,waypoint,c.scale,aim!="" or p.hold_key!="",c.position)
	if point==Vector2.INF or (aim==null and p.aim_target()==job.key): return
	var at=point-Vector2(0,21)
	c.draw_colored_polygon(PackedVector2Array([point,point-Vector2(6,8),point+Vector2(6,-8)]),ink)
	c.draw_circle(at,15.,GLASS,true,-1.,true)
	c.draw_circle(at,14.,ink,false,1.6,true)
	Signs.stamp(c,at,"route" if routed else Signs.symbol(job.key),18,ink)

static func navigator(c: Control,p,guide,job: Dictionary,objective: String,s: Dictionary,meters: int):
	var key=str(job.get("key",""))
	var urgent=key=="rescue"
	var optional=job.get("optional",false)
	var ink=ALERT if urgent else JADE
	var mode="救援" if urgent else "支线" if optional else "追踪" if not key.is_empty() and key!=guide.entries[0].key else "主线"
	var label=str(job.get("label",objective)).trim_prefix("可选 · ").trim_prefix("紧急 · ")
	var routed=not key.is_empty() and guide.routed and guide.route_at>0.
	var note="沿通道" if routed else "目标方向"
	var direction=Vector2.ZERO
	if key=="exit" or key=="dossier": label=objective
	elif key=="power": label="校准主配电" if s.get("fuses_installed",false) else "安装保险丝 · %d/2"%s.get("fuses_inserted",0)
	if label.ends_with(" · 需供电"):
		label=label.trim_suffix(" · 需供电")
		note="需供电"
	elif label.begins_with("保险丝 · "):
		label="取"+label
		note="已备 %d/2"%mini(2,int(s.get("team_fuses",0))+int(s.get("fuses_inserted",0)))
	var brief=Brief.for_job(job,s)
	if key.begins_with("loose_fuse_"): brief[1]=job.hint
	Frame.dock(c,Frame.NW)
	plate(c,Rect2(40,32,364,124))
	c.draw_rect(Rect2(40,32,3,124),ink)
	text(c,60,143,"07 夜班",15,DIM)
	text(c,136,57,brief[0],17,AMBER if not urgent else ALERT)
	text(c,249,57,mode,15,AMBER if optional else ink)
	if guide.entries.size()>1:
		cap(c,300,51,"[",DIM)
		cap(c,330,51,"]",DIM)
		text(c,352,56,"切换",14,DIM)
	text(c,136,84,brief[1],16,DIM)
	text(c,136,113,fit(label,256,19),19,PAPER)
	if key.is_empty():
		text(c,136,142,"交接清单",15,DIM)
	else:
		# Never point to a previous task while the new path is pending.
		var here=Levels.number(p.position)
		var floor_id=Levels.number(Levels.public_pin(job.pos))
		if here!=floor_id:
			if note=="需供电" or note.begins_with("已备"): note+=" · B%d"%floor_id
			else: note="B%d → B%d"%[here,floor_id]
		if meters>=0:
			var waypoint: Vector3=guide.waypoint if routed else job.pos
			direction=Bearing.planar(waypoint-p.position,p.yaw)
			var instruction="看脚下" if key.begins_with("loose_") else "附近"
			if direction!=Vector2.ZERO: instruction=Bearing.instruction(Bearing.turn(direction))
			text(c,136,142,instruction,16,ink)
			number(c,369,144,str(meters),22,ink)
			text(c,375,142,"m",15,ink)
		elif here!=floor_id: text(c,136,142,"跨层",16,ink)
		else: note="定位中断"
		text(c,202,142,note,15,AMBER if note.begins_with("需供电") else DIM)
	dial(c,direction,ink)
	Frame.dock(c)

static func exposure(c: CanvasItem,value: float,pursuit:=0):
	var ink=ALERT if value>=65. or pursuit>0 else AMBER if value>=20. else DIM
	var title="追击 %d 秒"%pursuit if pursuit>0 else "身份暴露" if value>=65. else "被留意" if value>=20. else "暴露度"
	c.draw_rect(Rect2(40,156,247,34),GLASS)
	c.draw_rect(Rect2(40,156,3,34),ink)
	text(c,55,178,title,15,ink)
	c.draw_rect(Rect2(128,170,110,6),EDGE)
	c.draw_rect(Rect2(128,170,1.1*clampf(value,0.,100.),6),ink)
	for dx in [22,72]: c.draw_rect(Rect2(128+dx,168,2,10),GLASS)
	number(c,276,180,str(floori(value)),18,ink)

# The case is only the fallback when the hands are empty. Showing its drop
# prompt while another item is equipped would make G discard that item.
static func drop_target(key: String,carrying: bool) -> String:
	if key in ["none","case"]: return "case" if carrying else ""
	return key

static func shortcut(p,key: String,usable: bool) -> String:
	if not usable or not SLOT_KEYS.has(key) or ShiftUse.verb(p,key).is_empty(): return ""
	return SLOT_KEYS[key]

static func equipment(c: Control,p,belt: Array,carrying: bool,usable=true):
	var key: String=p.inventory.equipped
	if key=="case" and not carrying: key="none"
	Frame.dock(c,Frame.SW)
	plate(c,Rect2(40,788,560,76))
	for i in belt.size():
		var item=belt[i]
		var x=44.+i*56.
		var n=p.inventory.amount(item,p) if item in ["case","tapes"] else ShiftUse.count(p,item)
		var ink=PAPER if n>0 else Color("91a09c")
		if item==key:
			c.draw_rect(Rect2(x,790,54,71),Color(JADE,.10))
			c.draw_rect(Rect2(x,788,54,3),JADE)
		if not item.is_empty(): Items.draw(c,item,Rect2(x+6,791,42,42),n>0)
		if n>1: number(c,x+51,828,str(n),17,ink)
		cap(c,x+15,846,str(i+1),ink)
		var hot=shortcut(p,item,usable)
		if not hot.is_empty(): cap(c,x+41,846,hot,JADE)
		c.draw_rect(Rect2(x+54,798,1,56),EDGE)
	# Equipped is not always the same as carried. Never suggest a primary
	# click for a fuse/tape: those are handled by aiming at a receiver.
	var empty=key in SLOTS and ShiftUse.count(p,key)<=0
	var title=str(p.inventory.NAMES.get(key,"空手"))
	if empty: title+=" · 已用完"
	var drop=drop_target(key,carrying) if usable and not empty else ""
	if drop!="" and drop!="case":
		text(c,393,818,fit(title,124,18),18,PAPER)
		cap(c,537,812,"G",DIM)
		text(c,557,818,"放下",15,DIM)
	else:
		text(c,393,818,"装备",14,DIM)
		text(c,433,818,fit(title,156,18),18,PAPER)
	var verb=ShiftUse.verb(p,key) if usable else ""
	if not verb.is_empty():
		cap(c,415,844,"LMB" if Pad.active and not Pad.cursor else "右键",JADE)
		text(c,444,850,verb,15,JADE)
	if usable and not Pad.active: text(c,506,850,"滚轮切换",15,DIM)
	Frame.dock(c,Frame.SE)
	plate(c,Rect2(1170,820,222,44))
	cap(c,1194,842,"B",PAPER)
	text(c,1216,848,"背包",16,PAPER)
	c.draw_rect(Rect2(1267,830,1,24),EDGE)
	cap(c,1292,842,"R",AMBER)
	text(c,1314,848,"交接台",16,AMBER)
	if carrying:
		c.draw_rect(Rect2(1170,784,222,36),GLASS)
		Items.draw(c,"case",Rect2(1178,784,36,36))
		if drop=="case":
			text(c,1221,808,"携带档案",16,AMBER)
			cap(c,1318,802,"G",PAPER)
			text(c,1340,808,"放下",16,PAPER)
		else:
			text(c,1221,808,"出楼档案在背包内" if usable else "携带出楼档案",16,AMBER)
	Frame.dock(c)

static func intro(c: CanvasItem,terminal: bool):
	var slots=4 if terminal else 3
	var left=720-47*slots
	c.draw_rect(Rect2(left,866,94*slots,30),GLASS)
	for i in slots:
		var x=left+31+i*94
		cap(c,x,881,["WASD","空格","E","Tab"][i],DIM)
		text(c,x+29,886,["移动","跳跃","交互","监控"][i],14,DIM)
