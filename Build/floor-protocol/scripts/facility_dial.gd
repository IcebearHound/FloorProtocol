extends RefCounted
const Frame=preload("res://scripts/field_frame.gd")
## One instrument for motion and progress. The needle follows the next
## traversable bend; distance includes each run to the selected floor.
const PAPER=Color("f6ecdf")
const DIM=Color("c4cbe1")
const AMBER=Color("ffc185")
const MINT=Color("92ceff")
const RED=Color("ff8063")
const SMOKE=Color("0a1014db")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const NUM=preload("res://assets/fonts/Oswald-Variable.ttf")
const Ink=preload("res://scripts/campaign/field_ink.gd")
const Bearing=preload("res://scripts/travel_bearing.gd")
const Pin=preload("res://scripts/shift_strip.gd")
const Levels=preload("res://scripts/campaign/safe07_levels.gd")
const Brief=preload("res://scripts/facility_brief.gd")
const Fault=preload("res://scripts/campaign/safe07_fault.gd")
const EDGE=Color("515e83")

static func keycap(h,at: Vector2,key: String):
	if preload("res://scripts/pad_caps.gd").draw(h.canvas,Rect2(at-Vector2.ONE,Vector2(25,25)),key,PAPER): return
	h.rect(Rect2(at,Vector2(23,23)),Color("101519ed"),Color("998f81"))
	h.canvas.draw_string(h.font,at+Vector2(0,17),key,HORIZONTAL_ALIGNMENT_CENTER,23,16,PAPER)

static func needle(h,guide,p,job: Dictionary,ink: Color,center:=Vector2(85,83)):
	var destination: Vector3=guide.waypoint if guide.routed else job.pos
	var tip=Bearing.planar(destination-p.position,p.yaw)
	var c=h.canvas
	c.draw_circle(center,35.,Color("071013bc"),true,-1.,true)
	c.draw_circle(center,34.5,Color("d2e1de8a"),false,1.15,true)
	for i in 24:
		var ray=Vector2.UP.rotated(i*PI/12)
		h.line(center+ray*(26 if i%6==0 else 30),center+ray*32,PAPER if i%6==0 else Color("a0b3b8af"),1.35)
	if tip==Vector2.ZERO:
		Signs.stamp(c,center,Signs.symbol(job.key),25,ink)
		return
	var side=tip.orthogonal()
	c.draw_arc(center,34.5,tip.angle()-.31,tip.angle()+.31,17,ink,3.5,true)
	for i in [-1.,1.]:
		var facet=PackedVector2Array([center+tip*23.,center-tip*13.+side*(11.6*i),center-tip*5.])
		c.draw_colored_polygon(facet,ink if i>0 else ink.darkened(.24))
	if not guide.routed: c.draw_circle(center-tip*13.,2.3,ink,true,-1.,true)

static func fuse(h,x: float,y: float,ready: bool,installed: bool):
	var c=h.canvas
	var color=MINT if installed else AMBER if ready else Color("c0ccc5ae")
	c.draw_rect(Rect2(x+2.,y+4.,10.,24.),Color("0a1519bb"))
	c.draw_rect(Rect2(x+2.,y+4.,10.,24.),color,false,1.3)
	for dy in [0,26]: c.draw_rect(Rect2(x,dy+y,14,6),color)
	if ready:
		h.line(Vector2(x+7,y+6),Vector2(x+7,y+26),color,4.)
		h.line(Vector2(x+7,y+10),Vector2(x+7,y+22),PAPER,1.25)
	if installed:
		h.line(Vector2(x+2,y+36),Vector2(x+12,y+36),color,2.)

static func number(c: CanvasItem,at: Vector2,value: String,px: int,ink: Color):
	c.draw_string(NUM,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

static func clock(h,remaining: float):
	var ink=RED if remaining<90 else PAPER
	var center=Vector2(1257,54)
	var seconds=ceili(maxf(0.,remaining))
	var emergency=h.game.state.get("blackout",false) and h.game.guidance.campaign_facility()
	var c=h.canvas
	Frame.dock(c,Frame.NE)
	Ink.corner(c,Rect2(1440,0,-292,160 if emergency else 120))
	Ink.shade(c,Rect2(1250,44,140,23))
	c.draw_circle(center,13.,Color("728181"),false,2.25,true)
	c.draw_arc(center,13.,-PI/2,-PI/2+TAU*clampf(remaining/1800.,0.,1.),42,ink,2.3,true)
	h.line(center,center+Vector2(0,-8),ink,2)
	h.line(center,center+Vector2(5,3),ink,2)
	h.text(Vector2(1280,60),"封楼",17,ink)
	number(c,Vector2(1326,65),"%02d:%02d"%[seconds/60,seconds%60],27,ink)
	if emergency:
		Ink.shade(c,Rect2(1305,80,80,13))
		Signs.stamp(c,Vector2(1310,86),"power",18,RED)
		h.text(Vector2(1326,92),"应急供电",16,RED)
	Frame.dock(c)

static func summary(h,job: Dictionary,ink: Color,incident:=false):
	var brief=["七号梯 · 联锁跳脱","应急灯亮了，梯门没再开。"] if incident else Brief.for_job(job,h.game.state)
	h.text(Vector2(129,52),brief[0],19,ink)
	h.text(Vector2(129,79),brief[1],17,PAPER)

# Preserve the real bearing and the map's detailed instructions. The first
# automatic entry is a room observation, not a repair order. A deliberate
# map selection or the first fuse picked up by either player takes priority.
static func incident_lead(g,job: Dictionary) -> bool:
	var s=g.state
	return s.has("intake_arrival") and g.guidance.manual_target.is_empty() and not s.power_done \
		and not s.fuses_installed and s.team_fuses==0 and s.get("fuses_inserted",0)==0 \
		and job.get("cue",{}).get("fuses",false) and g.storage.sealed_fuse(job.key)

static func dispatch(h,guide,p,job: Dictionary,objective: String):
	var g=h.game; var s=g.state; var car=g.director.Car
	var waiting=s.elapsed<s.elevator_ready_at
	var ink=AMBER if waiting else MINT
	var full=car.aboard(s,p)
	Ink.corner(h.canvas,Rect2(0,0,541,268))
	Ink.shade(h.canvas,Rect2(123,36,250,106))
	summary(h,job,ink)
	if not full:
		needle(h,guide,p,job,ink)
	else:
		# In the cabin the compass becomes a pair of lit sliding leaves.
		h.rect(Rect2(62,55,46,56),Color("0b1317"),EDGE)
		var w=6.+15.*smoothstep(0.,car.CLOSE,car.close_age(s))
		for x in [63.,107.-w]: h.rect(Rect2(x,57,w,52),ink)
		h.line(Vector2(79,76),Vector2(85,84),PAPER,2.)
		h.line(Vector2(85,84),Vector2(91,76),PAPER,2.)
	h.text(Vector2(129,111),objective,21,PAPER)
	if waiting:
		var remaining=car.eta(s)
		h.text(Vector2(290,111),"%02d"%remaining,26,ink)
		h.text(Vector2(326,110),"秒",17,DIM)
		for i in 10:
			h.rect(Rect2(130+22*i,134,17,8),ink if i<10-remaining else EDGE)
		if cos(p.yaw)<-.8 and p.can_pivot() and p.turn_phase==1. and p.position.z>14. and absf(p.position.x)<4. and preload("res://scripts/pursuit_cue.gd").mark(g,p).is_empty():
			h.rect(Rect2(42,156,144,36),SMOKE)
			keycap(h,Vector2(50,162),"C")
			h.text(Vector2(82,179),"回看走廊",16,PAPER)
		return
	var n=car.passengers(g)
	h.text(Vector2(290,110),"%d / %d"%[n.x,n.y],21,ink)
	for i in n.y:
		var pos=Vector2(138+27*i,134)
		var tone=MINT if i<n.x else EDGE
		h.canvas.draw_circle(pos,4.,tone)
		h.canvas.draw_arc(pos+Vector2(0,14),7.,PI,TAU,16,tone,4.,true)
	if full and s.has("lift_full_at"):
		h.rect(Rect2(42,167,349*clampf((s.elapsed-s.lift_full_at)/car.DWELL,0.,1.),3),ink)

static func mode(guide,job: Dictionary) -> String:
	if job.key=="medical_station": return "急救路线"
	if job.key=="rescue": return "紧急救援"
	if job.optional: return "支线"
	if job.key in ["campaign_manifest","campaign_service","facility_inlet","facility_outlet","relay_pump"]: return "泵房维护道"
	if job.key in ["reception","archive","order_console_5","exit","dossier"]: return "正门电梯"
	return "泵房维护道" if guide.prefer_maintenance else "正门电梯"

static func landmark(h,g,p,job,ink):
	# Bare route cells are not objects. Pin only the visible face of a
	# doorway or an actual usable target, never a floating point in a wall.
	var guide=g.guidance
	var door=guide.turns.threshold
	if p.task_hold or h.interaction_indicator.visible or p.hidden or p.captured: return
	if door=="" and (guide.routed or p.position.distance_squared_to(job.pos)>36.): return
	var target=guide.waypoint if not door.is_empty() else job.pos
	var screen=Pin.projection(p.camera,target,h.canvas.scale,false,h.canvas.position)
	if screen==Vector2.INF: return
	var key=door if not door.is_empty() else job.key
	if not guide.can_aim(p.position,key): return
	var c=h.canvas
	Ink.shade(c,Rect2(screen-Vector2(8,12),Vector2(16,10)))
	for d in [-1.,1.]:
		var point=screen+Vector2(d*8,-7.)
		c.draw_line(point,screen,Color("071014"),4.5,true)
		c.draw_line(point,screen,ink,2.4,true)

static func route(h,guide,p,job,ink):
	var c=h.canvas
	var door=guide.turns.threshold
	var show_gate=not door.is_empty() and not h.game.world.doors[door].opened
	var source=Levels.number(p.position)
	var dest=Levels.number(Levels.public_pin(job.pos))
	var label="B%d"%source if source==dest else "B%d → B%d"%[source,dest]
	if not show_gate and source!=dest:
		var stair=guide.turns.stair()
		if not stair.is_empty(): label+=" · "+stair
	if source==dest: label+=" · "+mode(guide,job)
	Signs.stamp(c,Vector2(138,135),Signs.symbol(job.key),19,ink)
	h.text(Vector2(155,141),label,16,DIM)
	var edge=168+h.font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	var meters=guide.walking_distance(job)
	if meters>=0: number(c,Vector2(edge,142),"%d m"%meters,18,ink)
	if show_gate:
		edge+=61 if meters>=0 else 18
		h.line(Vector2(edge-8,127),Vector2(edge-8,142),Color("91989391"))
		Signs.stamp(c,Vector2(edge+10,135),"door",17,MINT)
		h.text(Vector2(edge+26,141),guide.turns.passage,16,MINT)

static func off_grid(h,reading: Array):
	var p=h.game.local_player
	if reading.is_empty() or h.game.ui_block or p.monitor or p.task_hold or h.rules_visible or h.backpack.visible or h.modal!="": return
	Frame.dock(h.canvas,Frame.NW)
	Ink.corner(h.canvas,Rect2(0,0,442,169 if reading.size()>2 else 144))
	h.text(Vector2(45,61),reading[0],18,AMBER)
	h.text(Vector2(45,93),reading[1],20,PAPER)
	if reading.size()>2:
		var origin="手机  /  记录与核验" if is_instance_valid(h.game.campaign) and h.game.campaign.enabled else "交接台  /  现场留底"
		h.text(Vector2(45,125),"规程已收录    ·    "+origin,16,DIM)
	Frame.dock(h.canvas)

static func draw(h,objective: String):
	var g=h.game; var guide=g.guidance; var state=g.state; var p=g.local_player
	clock(h,state.remaining)
	var job=guide.current()
	var lane=guide.Passage.lane(state,p)
	if lane>=0 or Levels.private_floor(p.position):
		if p.monitor or g.ui_block or h.modal!="" or p.task_hold: return
		Frame.dock(h.canvas,Frame.NW)
		Ink.corner(h.canvas,Rect2(0,0,424,154))
		h.text(Vector2(45,61),"07  /  信标中断",19,AMBER)
		var back=state.get("section_file",{}).has("choice")
		var line="沿原梯返回西干管" if back else "最后读数   −14.70 m"
		if lane in [guide.Passage.MAIN,guide.Passage.WEST]:
			line="梯间    ·    两次读数相同"
		elif lane==guide.Passage.RETURN:
			line="交档厅    ·    04 窗停止叫号"
			if preload("res://scripts/campaign/safe07_paper_feed.gd").offered(state):
				line="04 窗有纸    ·    请取回存根"
		elif Levels.off_hook(p.position): line="电话交换室   ·   −14.70 m"
		h.text(Vector2(45,96),line,20,PAPER)
		Frame.dock(h.canvas)
		return
	if job.is_empty() or p.monitor or g.ui_block or h.modal!="" or h.rules_visible or h.backpack.visible: return
	# The first warning is in the room, not in the route finder. A
	# deliberate lookup, rescue or medical detour still takes precedence.
	if Fault.quiet(state):
		var age=Fault.since_trip(state)
		var fault=g.campaign.facility_story.landing.fault
		if age>=Fault.CALL and age<fault.heard_until:
			var px=[25,30,35][g.subtitle_size]
			var span=h.font.get_string_size(fault.transmission,HORIZONTAL_ALIGNMENT_CENTER,-1,px).x+44
			h.rect(Rect2(720.-span*.5,742.-px*.5,span,px+26),Color("050708f7") if g.dark_subtitles else Color("071218c8"))
			h.canvas.draw_string(h.font,Vector2(720.-span*.5,755.+px*.34),fault.transmission,HORIZONTAL_ALIGNMENT_CENTER,span,px,PAPER)
		if guide.manual_target=="" and job.key not in ["rescue","medical_station"]:
			if age<8.1 or age<fault.heard_until: return
			Frame.dock(h.canvas,Frame.NW)
			Ink.corner(h.canvas,Rect2(0,0,452,157))
			Ink.shade(h.canvas,Rect2(54,41,248,41))
			Signs.stamp(h.canvas,Vector2(64,63),"power",31,RED)
			h.text(Vector2(97,55),"07 层    /    故障记录",17,AMBER)
			h.text(Vector2(97,84),"B3 西区：备用回路断开。",19,PAPER)
			Frame.dock(h.canvas)
			return
	Frame.dock(h.canvas,Frame.NW)
	if job.key=="exit" and g.director.Car.called(state):
		dispatch(h,guide,p,job,objective)
		Frame.dock(h.canvas)
		return
	var ink=RED if job.key=="rescue" else MINT if job.key=="medical_station" else AMBER
	var tubes=job.get("cue",{}).get("fuses",false) and not state.fuses_installed
	var lead=incident_lead(g,job)
	if lead: objective="应急备件 · "+job.cue.area
	var c=h.canvas
	var size=h.font.get_string_size(objective,HORIZONTAL_ALIGNMENT_LEFT,-1,21)
	var right=roundf(132.+size.x)
	var width=maxf(422.,right+(76 if tubes else 15))
	var advice=not h.interaction_indicator.visible and not p.task_hold and (state.elapsed<12. or p.velocity.length_squared()<.13)
	var pursuit=preload("res://scripts/exposure_hunt.gd").seconds(state,p.peer_id)
	Ink.corner(c,Rect2(0,0,width*1.42,303 if advice or p.exposure>=20 or pursuit>0 else 261))
	Ink.shade(c,Rect2(124,36,maxf(238.,width-146.),108))
	needle(h,guide,p,job,ink,Vector2(77,71))
	summary(h,job,ink,lead)
	h.text(Vector2(129,111),objective,21,PAPER)
	route(h,guide,p,job,ink)
	if tubes:
		var fitted=int(state.get("fuses_inserted",0))
		var ready=fitted+int(state.get("team_fuses",0))
		h.line(Vector2(right+14,88),Vector2(right+14,118),Color("9dada587"))
		for i in 2: fuse(h,right+31+i*22,87,i<ready,i<fitted)
	if p.exposure>=20 or pursuit>0:
		var alert=RED if p.exposure>=65 or pursuit>0 else AMBER
		Ink.shade(c,Rect2(53,162,255,15))
		h.text(Vector2(48,174),"追击 %d 秒"%pursuit if pursuit>0 else "身份暴露" if p.exposure>=65 else "正在被留意",16,alert)
		h.line(Vector2(143,168),Vector2(305,168),EDGE,4)
		h.line(Vector2(143,168),Vector2(143+162*clampf(p.exposure/100.,0.,1.),168),alert,4)
	elif advice:
		Ink.shade(c,Rect2(55,162,204,14))
		keycap(h,Vector2(47,156),"R")
		if guide.west_signal() and Levels.number(p.position)==3 and job.key!="rescue":
			h.text(Vector2(77,174),"西干管  ·  07-乙",17,AMBER)
			for i in 4:
				var q=Vector2(231.+8*i,159.+4*i)
				c.draw_line(q,q+Vector2(8,0),RED,2.,true)
				if i<3: c.draw_line(q+Vector2(8,0),q+Vector2(8,4),RED,2.,true)
		else:
			h.text(Vector2(77,173),"路线图",15,PAPER)
			keycap(h,Vector2(142,156),"["); keycap(h,Vector2(169,156),"]")
			h.text(Vector2(201,173),"切换目标",15,DIM)
	Frame.dock(c)
	landmark(h,g,p,job,ink)
