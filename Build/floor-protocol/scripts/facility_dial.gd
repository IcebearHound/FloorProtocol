extends RefCounted
## One instrument for motion and progress. The needle follows the next
## traversable bend; distance always refers to the actual tracked object.
const PAPER=Color("f6ecdf")
const DIM=Color("bdc5bc")
const AMBER=Color("ffc185")
const MINT=Color("89e2ce")
const RED=Color("ff8063")
const SMOKE=Color("0a1014db")
const EDGE=Color("56605f")

static func keycap(h,at: Vector2,key: String):
	h.rect(Rect2(at,Vector2(23,23)),Color("101519ed"),Color("998f81"))
	h.canvas.draw_string(h.font,at+Vector2(0,17),key,HORIZONTAL_ALIGNMENT_CENTER,23,16,PAPER)

static func needle(h,guide,p,job: Dictionary,ink: Color):
	var center=Vector2(85,83)
	var destination: Vector3=guide.waypoint if guide.routed else job.pos
	var v=destination-p.position
	var angle=wrapf(atan2(-v.x,-v.z)-p.yaw,-PI,PI)
	var tip=Vector2.UP.rotated(-angle)
	var dot=h.canvas
	dot.draw_circle(center,35.,Color("0a1014"))
	dot.draw_arc(center,34.,0,TAU,52,EDGE,1.4,true)
	for i in 12:
		var ray=Vector2.UP.rotated(i*PI/6)
		h.line(center+ray*27,center+ray*31,DIM if i%3==0 else EDGE,1.3)
	dot.draw_arc(center,34.,-PI/2-angle-.32,-PI/2-angle+.32,12,ink,3.4,true)
	var side=tip.orthogonal()
	dot.draw_colored_polygon(PackedVector2Array([center+tip*22.,center-tip*13.+side*12.,center-tip*6.,center-tip*13.-side*12.]),ink)
	if not guide.routed: dot.draw_circle(center-tip*12.,2.,ink)

static func fuse(h,x: float,y: float,ready: bool,installed: bool):
	var color=MINT if installed else AMBER if ready else EDGE
	h.rect(Rect2(x+3,y+4,12,30),Color(color,.16),color)
	for dy in [0,31]: h.rect(Rect2(x,dy+y,18,7),color)
	if ready:
		h.line(Vector2(x+9,y+6),Vector2(x+9,y+32),color,3)
		h.line(Vector2(x+9,y+11),Vector2(x+9,y+27),PAPER,1.)

static func clock(h,remaining: float):
	var ink=RED if remaining<90 else PAPER
	var center=Vector2(1277,59)
	var seconds=ceili(maxf(0.,remaining))
	h.rect(Rect2(1248,34,150,50),SMOKE)
	h.canvas.draw_arc(center,13.,0,TAU,28,EDGE,2.,true)
	h.canvas.draw_arc(center,13.,-PI/2,-PI/2+TAU*clampf(remaining/1800.,0.,1.),40,ink,2.,true)
	h.line(center,center+Vector2(0,-8),ink,2)
	h.line(center,center+Vector2(6,4),ink,2)
	h.text(Vector2(1304,68),"%02d:%02d"%[seconds/60,seconds%60],24,ink)

static func draw(h,objective: String):
	var g=h.game; var guide=g.guidance; var state=g.state; var p=g.local_player
	clock(h,state.remaining)
	var job=guide.current()
	if job.is_empty() or p.monitor or g.ui_block or h.modal!="" or h.rules_visible or h.backpack.visible: return
	var ink=RED if job.key=="rescue" else Color("87e2c5") if job.key=="medical_station" else AMBER
	var fuse_job=job.get("cue",{}).get("fuses",false) and not state.fuses_installed
	var width=clampf(h.font.get_string_size(objective,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+124,344,644)
	var right=42.+width
	h.rect(Rect2(42,34,width+(68 if fuse_job else 0),98),SMOKE)
	h.line(Vector2(42,34),Vector2(42,132),ink,3.)
	needle(h,guide,p,job,ink)
	var meters=roundi(p.position.distance_to(job.pos))
	h.text(Vector2(136,69),"急救路线" if job.key=="medical_station" else "泵房维护道" if guide.prefer_maintenance else "正门电梯",16,DIM)
	h.text(Vector2(250,69),"%d m"%meters,18,ink)
	h.text(Vector2(136,106),objective,20,PAPER)
	if fuse_job:
		h.line(Vector2(right-6,52),Vector2(right-6,114),EDGE)
		var fitted=int(state.get("fuses_inserted",0))
		var ready=fitted+int(state.get("team_fuses",0))
		for i in 2: fuse(h,right+10+i*27,64,i<ready,i<fitted)
	if p.exposure>=20:
		var alert=RED if p.exposure>=65 else AMBER
		h.rect(Rect2(42,136,width,35),SMOKE)
		h.text(Vector2(53,159),"身份暴露" if p.exposure>=65 else "正在被留意",16,alert)
		h.line(Vector2(164,153),Vector2(right-18,153),EDGE,4)
		h.line(Vector2(164,153),Vector2(164+(right-182)*clampf(p.exposure/100.,0.,1.),153),alert,4)
	elif not h.interaction_indicator.visible and not p.task_hold:
		h.rect(Rect2(42,136,222,35),SMOKE)
		keycap(h,Vector2(50,142),"R")
		h.text(Vector2(80,159),"路线图",15,PAPER)
		keycap(h,Vector2(140,142),"["); keycap(h,Vector2(167,142),"]")
		h.text(Vector2(196,159),"切目标",15,DIM)
