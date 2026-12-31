extends RefCounted
## Stop coordinates run along the car (x) and towards the platform (d).
## The server collides the exact same gaps, pillars and luggage rendered
## in the visible set. Prediction uses move() but never advances a hazard.
const Line=preload("res://scripts/campaign/night_junction.gd")
const Capsize=Line.Capsize
const Signals=Line.Signals
const CROSSING=Signals.CROSSING
const LIT_RADIUS=Signals.LIGHT
const RUN=4.45
const WALK=2.78
const LENGTH={"hooks":16.,"veil":24.,"flood":19.,"ward":19.,"kiln":23.,"claim":19.,"switch":24.,"print":21.}
const WIDTH={"hooks":1.63,"veil":1.63,"flood":1.63,"ward":2.05,"kiln":3.45,"claim":3.54,"switch":3.04,"print":2.68}
const LANES=[-1.12,0.,1.12]
const ARCH=Capsize.ARCH
const GAPS=[[0,2,1],[1,0,2],[2,1,0],[1,2,0],[2,0,1],[0,1,2]]
const COVERS=[4.,10.,16.,20.6]
const STACKS=[Rect2(-1.35,3.4,2.7,1.5),Rect2(.1,7.,3.4,1.8),Rect2(-3.5,11.3,3.45,1.6),Rect2(-1.22,14.7,2.44,1.5)]
const VALVES=Capsize.VALVES
const HIT={"hooks":44.,"veil":41.,"flood":36.,"ward":42.,"kiln":36.,"claim":40.,"switch":48.,"print":36.}
const BRUISE=.82
const HOLD=.53

# Steering, the close-up and predicted movement all read the same
# countdown. The last .29 s of the bruise are free movement again.
static func caught(p: Dictionary) -> bool:
	return p.get("phase","")=="escape" and float(p.get("hurt",0.))>BRUISE-HOLD

static func point(p: Dictionary) -> Vector2: return Vector2(p.x,p.d)
static func place(p: Dictionary,at: Vector2):
	p.x=at.x; p.d=at.y

static func doors_open(p: Dictionary) -> bool:
	return p.phase=="stop" and p.age>=Line.OPEN

static func close_doors(p: Dictionary,aisle):
	p.phase="leaving"; p.age=0.
	place(p,aisle.at_stop(point(p),false))

static func view(p: Dictionary) -> Vector2: return Vector2.UP.rotated(float(p.yaw)+PI)
static func gap(room: Dictionary,i: int) -> float:
	return LANES[GAPS[int(room.variant)][i]]
static func shade(room: Dictionary,i: int) -> float:
	return room.side*(1. if i%2==0 else -1.)*2.05
static func key_point(room: Dictionary) -> Vector2: return Vector2(-room.side*2.61,6.03 if room.side<0. else 9.86)
static func rail_side(r: Dictionary) -> float:
	return Signals.rail_side(r)

static func train_front(r: Dictionary) -> float:
	return Signals.front(r)

static func pool(r: Dictionary) -> Vector2:
	return Signals.pool(r)

static func inside_light(p: Dictionary,r: Dictionary) -> bool:
	return Signals.lit(point(p),r)

static func board_clear(r: Dictionary) -> bool:
	return Signals.run(r)==3 or (Signals.run(r)==2 and train_front(r)+Signals.TRAIN<Signals.SIGNAL_GATE-.73)

static func open(room: Dictionary) -> bool:
	match room.kind:
		"print": return pool(room).y>LENGTH["print"]-1.7
		"hooks": return room.get("act","")=="flight"
		"switch": return board_clear(room)
		"kiln": return room.get("chimes",0)==COVERS.size()
		"flood": return Capsize.drained(room)
		"ward","claim": return room.marks==2
	return true
static func lantern(room: Dictionary) -> float: return Signals.lantern(room)
static func furnace(room: Dictionary) -> float: return Signals.furnace(room)
static func depth(room: Dictionary) -> float: return Capsize.water(room)
# The metal tag briefly pins the porter to the far stack. Without that
# breathing space it can intercept the only aisle as the tag is touched.
static func collect(p: Dictionary,r: Dictionary) -> bool:
	if caught(p): return false
	if r.kind=="kiln":
		if r.chimes>=COVERS.size() or not alcove(p,r,int(r.chimes)): return false
		var late=Signals.resonance(r,p.d)
		if late<.18 or late>Signals.PULSE: return false
		r.chimes+=1
		return true
	if r.kind!="claim": return false
	if r.marks==0 and point(p).distance_to(key_point(r))<1.03:
		r.marks=1; r.t=0.
	elif r.marks==1 and not Signals.weighing(r) and Signals.over_scale(p):
		r.drop_time=.001
	else: return false
	return true

static func pinned(r: Dictionary) -> bool:
	return r.kind=="claim" and ((r.marks==1 and (r.t<2.26 or Signals.weighing(r))) or (r.marks==2 and r.t<.94))

static func alcove(p: Dictionary,room: Dictionary,i: int) -> bool:
	return absf(p.d-COVERS[i])<1.38 and absf(p.x-shade(room,i))<1.11

static func shelter(p: Dictionary,room: Dictionary) -> bool:
	for i in COVERS.size():
		if alcove(p,room,i): return true
	return false
static func wall(room: Dictionary,pos: Vector2) -> bool:
	if room.kind=="claim":
		for rect in STACKS:
			if rect.grow(.225).has_point(pos): return true
	elif room.kind=="kiln":
		for i in COVERS.size():
			if absf(pos.y-COVERS[i])<1.28 and absf(pos.x-signf(shade(room,i))*.76)<.39: return true
	return false

static func contact(a: Dictionary,b: Dictionary,room: Dictionary) -> bool:
	if a.get("phase","")!="escape" or a.room!=b.get("room","") or caught(a): return false
	var offset=point(b)-point(a)
	if offset.length()>2.3 or (offset.length()>.26 and view(a).dot(offset.normalized())<.55): return false
	for n in 10:
		if wall(room,point(a)+offset*(n*.1)): return false
	return true

# Return a collision kind only. Authority applies hits and moves the victim.
static func move(p: Dictionary,room: Dictionary,stick: Vector2,sprint: bool,dt: float,lift:=0.,aisle=null) -> bool:
	if p.phase not in ["stop","escape","gate","lock"] or caught(p): return false
	if stick.length_squared()<.001:
		if p.phase=="stop": place(p,aisle.at_stop(point(p),doors_open(p)))
		return false
	var dir=Vector2(stick.x,-stick.y).limit_length(1.).rotated(p.yaw)
	var speed=RUN if sprint else WALK
	var a=point(p)
	var b=a+dir*dt*speed
	if p.phase=="lock":
		# A divider separates the prisoner and rescue crew all the way to
		# the moving shutter. Both lanes feed the same blue-lit exit.
		b.y=clampf(b.y,-.44,Line.PASSAGE+.19 if lift>=Line.LIFT else 3.31)
		b.x=clampf(b.x,-2.44,2.44)
		if b.y<4.67:
			if a.y>=4.67:
				if absf(b.x)<.39: b.y=4.67
			else: b.x=signf(a.x)*maxf(.39,b.x*signf(a.x))
		if b.y>7.38 and absf(b.x)>1.03:
			if a.y>7.38: b.x=clampf(b.x,-1.03,1.03)
			else: b.y=7.38
	elif p.phase=="stop":
		b=aisle.at_stop(a,doors_open(p),b-a)
	elif p.phase=="gate":
		b.y=clampf(b.y,-.42,8.4)
		b.x=clampf(b.x,-2.84,2.84)
		if b.y>6.5: b.x=clampf(b.x,-.95,.95)
	else:
		var k=room.kind
		b.y=clampf(b.y,-.45,LENGTH[k]+.12)
		b.x=clampf(b.x,-WIDTH[k],WIDTH[k])
		if k=="ward" and room.marks<2:
			b.y=minf(b.y,maxf(a.y,Signals.round_gate(room)-.39))
		if k=="switch" and not board_clear(room):
			b.y=minf(b.y,maxf(a.y,Signals.SIGNAL_GATE-.41))
		if k=="flood" and room.marks<2:
			b.y=minf(b.y,VALVES[int(room.marks)].y+1.32)
		if k=="hooks":
			var gate=Capsize.arch(room)
			if Capsize.sealed(room):
				# Don't drag a passenger backwards as a swing rearms.
				b.y=minf(b.y,maxf(a.y,ARCH[gate]-.97))
			if gate<ARCH.size() and a.y<=ARCH[gate] and b.y>ARCH[gate] and absf(b.x-gap(room,gate))>.51:
				return true
			if a.y<=Capsize.LAST_RACK and b.y>Capsize.LAST_RACK and absf(b.x-Capsize.escape_lane(room,gap(room,2)))>.56:
				return true
		if wall(room,Vector2(b.x,a.y)): b.x=a.x
		if wall(room,b): b.y=a.y
		if b.y>LENGTH[k]-.6 and (absf(b.x)>1. or not open(room)):
			if a.y>LENGTH[k]-.6 and open(room): b.x=clampf(b.x,-1.,1.)
			else: b.y=LENGTH[k]-.6
	p.step+=a.distance_to(b)
	place(p,b)
	return false

static func watched(people: Array,room: Dictionary) -> bool:
	for person in people:
		var offset=point(room)-point(person)
		if view(person).dot(offset.normalized())>.81 and absf(person.pitch)<.88: return true
	return false

static func chase(people: Array,room: Dictionary,dt: float):
	var k=room.kind
	if k in Line.CARS and not people.is_empty():
		var lead=people[0]
		for p in people:
			if p.d>lead.d: lead=p
		if k=="veil":
			# The procession first materialises in front of the leader.
			# Everyone sees the same halted shafts BEFORE the bow warning.
			if lantern(room)<Signals.BELL: room.d=minf(22.162,lead.d+5.84)
			return
		Capsize.prepare(room,lead)
		if k=="hooks": Capsize.hooks(room,lead,dt,gap(room,2))
		else: Capsize.flood(room,lead,dt)
		return
	if k not in ["ward","claim"] or people.is_empty(): return
	var target=people[0]; var at=point(room)
	for p in people:
		if point(p).distance_to(at)<point(target).distance_to(at): target=p
	if k=="ward":
		var held=watched(people,room)
		var farthest=target.d
		for p in people: farthest=maxf(farthest,p.d)
		Signals.rounds(room,farthest,held,dt)
		if held or room.round_time>=Signals.LOOK: return
	elif Signals.weighing(room):
		# Merely running across the brass insert will not arm it. A crew
		# can share the weight, but all feet must clear the red circle.
		if not Signals.pressing(room) and not people.any(Signals.over_scale):
			room.drop_time=0.
		else: room.drop_time+=dt
		if room.drop_time>=Signals.DROP+Signals.CRUSH+Signals.LIFT:
			room.marks=2; room.drop_time=0.; room.t=0.
	if pinned(room):
		var hooked=Signals.pressing(room) or room.marks==2
		var anchor=Signals.PRESS if hooked else Vector2(-2.53,16.87)
		place(room,at.move_toward(anchor,dt*(15.7 if hooked else 9.4)))
		return
	# The porter is made of torn baggage tags. It can pass through the
	# luggage, unlike the owner of the ticket. Sprint and circle it.
	var speed=5.65 if k=="ward" else 4.14 if room.marks==2 else 2.93 if room.marks else 1.38
	if room.t>.95:
		if target.guard>.35 and point(target).distance_to(at)<1.72: return
		place(room,at.move_toward(point(target),speed*dt))

static func threat(p: Dictionary,room: Dictionary,moved: bool,blocked: bool,dt: float) -> bool:
	match room.kind:
		"switch":
			return Signals.train_hits(p,room)
		"print":
			p.noise=maxf(0.,p.noise-3.6*dt) if inside_light(p,room) else p.noise+dt
			return p.noise>1.17 or Signals.flash(point(p),room)
		"hooks": return blocked or Capsize.claw(p,room,gap(room,0))
		"veil":
			# A small input grace covers the last footfall at the bell.
			p.noise=p.noise+dt if moved and lantern(room)>Signals.STILL else maxf(0.,p.noise-dt*3.)
			return p.noise>.23 or (Signals.under_poles(p,room) and p.pitch>Signals.BOW)
		"flood": return Capsize.bite(p,room)
		"kiln": return Signals.blast(room,p.d) and not shelter(p,room)
		"ward": return Signals.rolling(p,room) or point(room).distance_to(point(p))<.85
		"claim": return Signals.ram_hit(p,room) or (not pinned(room) and point(room).distance_to(point(p))<.85)
	return false

static func repel(p: Dictionary,room: Dictionary):
	p.hurt=BRUISE; p.guard=2.4; p.noise=0.
	match room.kind:
		"switch":
			p.x=-rail_side(room)*1.45
			p.d=maxf(0.,p.d-1.35)
		"print":
			# A missed transfer burns one passenger, not the entire reel.
			# Never wind a healthy companion's moving pool out from under them.
			var target=Signals.second_pool(room) if Signals.exposure(room)>.54 else pool(room)
			p.d=minf(target.y,p.d+1.96)
			p.x=target.x
		"hooks","flood": Capsize.recoil(p,room)
		"veil": p.d=maxf(0.,p.d-2.8)
		"ward":
			if Signals.rolling(p,room): p.x=-Signals.round_side(room)*1.11
			else: room.d=p.d-4.6
		"claim":
			if Signals.ram_hit(p,room):
				room.drop_time=0.
				p.x=Signals.PRESS.x; p.d=Signals.PRESS.y-1.64
			room.d=maxf(-4.,p.d-4.2); room.x=-p.x

static func instruction(p: Dictionary,room: Dictionary) -> String:
	if room.kind in ["hooks","flood"]: return Capsize.instruction(p,room)
	var close=p.d>=LENGTH[room.kind]-2.4
	if close and room.kind!="ward" and open(room): return "穿过中央的蓝灯门"
	match room.kind:
		"switch":
			var leg=Signals.run(room)
			if leg==3 or (leg==2 and Signals.car_offset(room,p.d)>Signals.TRAIN): return "两列都过去了，冲进蓝灯门！"
			if leg==2: return "稳住，别偏离中线" if not Signals.rail_danger(room,p.x) else "两边都有车！站到正中的蓝灯带上"
			if not Signals.rail_danger(room,p.x): return "贴住蓝灯带，让身后的车过去" if leg==1 else "沿蓝灯带走，盯紧道岔"
			var side="左" if rail_side(room)*cos(p.yaw)>0. else "右"
			if leg==1: return "身后有车！换到%s轨的蓝灯带"%side
			return "迎面来车，走%s轨的蓝灯带"%side
		"print":
			if Signals.exposure(room)>=0.:
				var offset=(Signals.second_pool(room)-point(p)).rotated(-p.yaw)
				if offset.length()<=LIT_RADIUS: return "站稳，等快门落下"
				if offset.y<-.44: return "空圈在身后！回到光里"
				if absf(offset.x)<.61: return "影子进来了！快进前面的空圈"
				return "影子进来了！换到左边的空圈" if offset.x<0. else "影子进来了！换到右边的空圈"
			if inside_light(p,room): return "跟住光圈，影子进来就换圈"
			if absf(p.d-pool(room).y)<LIT_RADIUS: return "往左，回到光里！" if p.x>pool(room).x else "往右，回到光里！"
			return "追上前面的光圈！" if p.d<pool(room).y else "跑过头了，退回光圈！"
		"veil":
			var t=lantern(room)
			if t>Signals.BELL: return "保持低头，等轿子走远" if p.pitch<=Signals.BOW else "铃响了！停步，低头看脚下"
			return "沿红毯走，听见铃声就停下行礼"
		"ward":
			if room.round_time>=Signals.LOOK:
				return "让开推床！站进蓝光这一侧" if p.x*Signals.round_side(room)>=-.09 else "守在蓝光里，等推床过去"
			if not watched([p],room): return "回头盯住病人，倒着走！"
			if room.marks<2 and p.d>=Signals.ROUNDS[int(room.marks)]: return "盯住病人，留意哪边的灯亮了"
			if room.marks<2: return "继续盯着它，倒退到下一道栏杆"
			return "回到中间的蓝光里，继续倒退" if absf(p.x)>.93 else "看着它，倒着穿过蓝灯门"
		"kiln":
			if open(room): return "四口钟都响了，冲进蓝灯门！"
			if alcove(p,room,int(room.chimes)):
				if Signals.double_bell(room): return "有回声！等第二道声浪过去"
				return "留在铜钟下，等声浪撞响它"
			if Signals.resonance(room,p.d)<.34 and furnace(room)>1.47:
				return "声浪来了！先躲到柱后的蓝光里" if not shelter(p,room) else "别离开蓝光，等声浪过去"
			if COVERS[int(room.chimes)]<p.d-1.38: return "漏了一口钟，回到金光下"
			return "跑到发金光的钟下   ·   %d / 4"%int(room.chimes)
		"claim":
			if room.marks==2: return "锁砸开了！甩开搬运工，冲进蓝灯门"
			if Signals.pressing(room):
				if room.drop_time>=Signals.DROP+Signals.CRUSH: return "压印完了，冲向蓝灯门！"
				return "快退到红圈外！" if point(p).distance_to(Signals.PRESS)<=Signals.PRESS_RADIUS else "别回去，让压机砸中搬运工！"
			if Signals.weighing(room): return "踩住秤盘，等金圈转红" if Signals.over_scale(p) else "有人压住秤盘了，别进圈！"
			if room.marks: return "踩住右侧金圈，转红就跑"
			if p.d>key_point(room).y+1.: return "行李牌在身后！绕回去取"
			return "绕开搬运工，取左侧的金色行李牌" if room.side>0. else "绕开搬运工，取右侧的金色行李牌"
	return ""
