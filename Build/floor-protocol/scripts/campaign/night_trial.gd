extends RefCounted
## Coordinates are metres across the aisle (x) and towards the exit (d).
## The server collides the exact same gaps, pillars and luggage rendered
## in the visible set. Prediction uses move() but never advances a hazard.
const Line=preload("res://scripts/campaign/night_junction.gd")
const Capsize=Line.Capsize
const CROSSING=5.24
const LIT_RADIUS=1.32
const RUN=4.45
const WALK=2.78
# From the centre poles to the front edge of B10's benches; leave
# shoulder room on either side of the 1.36 m cut in the actual shell.
const AISLE_END=.52
const EXIT_HALF=.45
const LENGTH={"hooks":16.,"veil":24.,"flood":19.,"ward":19.,"kiln":23.,"claim":19.,"switch":24.,"print":21.}
const WIDTH={"hooks":1.63,"veil":1.63,"flood":1.63,"ward":2.05,"kiln":3.45,"claim":3.54,"switch":3.04,"print":2.68}
const LANES=[-1.12,0.,1.12]
const ARCH=Capsize.ARCH
const GAPS=[[0,2,1],[1,0,2],[2,1,0],[1,2,0],[2,0,1],[0,1,2]]
const COVERS=[4.,10.,16.,20.6]
const STACKS=[Rect2(-1.35,3.4,2.7,1.5),Rect2(.1,7.,3.4,1.8),Rect2(-3.5,11.3,3.45,1.6),Rect2(-1.22,14.7,2.44,1.5)]
const VALVES=Capsize.VALVES
const HIT={"hooks":44.,"veil":55.,"flood":36.,"ward":50.,"kiln":46.,"claim":50.,"switch":53.,"print":39.}
const BRUISE=.82
const HOLD=.53

# Steering, the close-up and predicted movement all read the same
# countdown. The last .29 s of the bruise are free movement again.
static func caught(p: Dictionary) -> bool:
	return p.get("phase","")=="escape" and float(p.get("hurt",0.))>BRUISE-HOLD

static func point(p: Dictionary) -> Vector2: return Vector2(p.x,p.d)
static func place(p: Dictionary,at: Vector2):
	p.x=at.x; p.d=at.y

# Also project older stop saves out of the benches before the first input.
static func vestibule(at: Vector2) -> Vector2:
	at.x=clampf(at.x,-2.84,2.84)
	at.y=clampf(at.y,0.,2.36 if absf(at.x)<=EXIT_HALF else AISLE_END)
	return at

static func view(p: Dictionary) -> Vector2: return Vector2.UP.rotated(float(p.yaw)+PI)
static func gap(room: Dictionary,i: int) -> float:
	return LANES[GAPS[int(room.variant)][i]]
static func shade(room: Dictionary,i: int) -> float:
	return room.side*(1. if i%2==0 else -1.)*2.05
static func key_point(room: Dictionary) -> Vector2: return Vector2(-room.side*2.61,6.03 if room.side<0. else 9.86)
static func rail_side(r: Dictionary) -> float:
	return r.side*(1. if floori(r.t/CROSSING)%2==0 else -1.)

static func train_front(r: Dictionary) -> float:
	return 26.74-36.42*smoothstep(.332,.838,fmod(r.t,CROSSING)/CROSSING)

static func pool(r: Dictionary) -> Vector2:
	var d=clampf((r.t-.71)*1.923,.19,LENGTH["print"]-.35)
	return Vector2(1.702*sin(d*.509)*smoothstep(0.,2.1,d)*(1.-smoothstep(17.2,20.1,d)),d)

static func inside_light(p: Dictionary,r: Dictionary) -> bool:
	return point(p).distance_squared_to(pool(r))<=LIT_RADIUS*LIT_RADIUS

static func open(room: Dictionary) -> bool:
	if room.kind=="print": return pool(room).y>LENGTH["print"]-1.7
	if room.kind=="hooks": return room.get("act","")=="flight"
	return room.kind!="flood" and room.kind!="claim" or (room.kind=="flood" and room.marks==2) or (room.kind=="claim" and room.marks==1)
static func lantern(room: Dictionary) -> float: return fmod(room.t,5.4)
static func furnace(room: Dictionary) -> float: return fmod(room.t,4.15)
static func depth(room: Dictionary) -> float: return Capsize.water(room)
# The metal tag briefly pins the porter to the far stack. Without that
# breathing space it can intercept the only aisle as the tag is touched.
static func collect(p: Dictionary,r: Dictionary) -> bool:
	if r.kind!="claim" or r.marks or caught(p) or point(p).distance_to(key_point(r))>=1.03: return false
	r.marks=1; r.t=0.
	return true

static func pinned(r: Dictionary) -> bool:
	return r.kind=="claim" and r.marks and r.t<1.91

static func shelter(p: Dictionary,room: Dictionary) -> bool:
	for i in COVERS.size():
		if absf(p.d-COVERS[i])<1.42 and absf(p.x-shade(room,i))<1.18: return true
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
static func move(p: Dictionary,room: Dictionary,stick: Vector2,sprint: bool,dt: float,lift:=0.) -> bool:
	if p.phase not in ["stop","escape","gate","lock"] or caught(p) or stick.length_squared()<.001: return false
	if p.phase=="stop" and p.age<Line.OPEN: return false
	var dir=Vector2(stick.x,-stick.y).limit_length(1.).rotated(p.yaw)
	var speed=RUN if sprint else WALK
	var a=point(p)
	if p.phase=="stop": a=vestibule(a)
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
		if a.y>AISLE_END: b.x=clampf(b.x,-EXIT_HALF,EXIT_HALF)
		b=vestibule(b)
	elif p.phase=="gate":
		b.y=clampf(b.y,-.42,8.4)
		b.x=clampf(b.x,-2.84,2.84)
		if b.y>6.5: b.x=clampf(b.x,-.95,.95)
	else:
		var k=room.kind
		b.y=clampf(b.y,-.45,LENGTH[k]+.12)
		b.x=clampf(b.x,-WIDTH[k],WIDTH[k])
		if k=="flood" and room.marks<2:
			b.y=minf(b.y,VALVES[int(room.marks)].y+1.32)
		if k=="hooks":
			var gate=Capsize.arch(room)
			if Capsize.sealed(room):
				# Don't drag a passenger backwards as a swing rearms.
				b.y=minf(b.y,maxf(a.y,ARCH[gate]-.97))
			if gate<ARCH.size() and a.y<=ARCH[gate] and b.y>ARCH[gate] and absf(b.x-gap(room,gate))>.51:
				return true
		if wall(room,Vector2(b.x,a.y)): b.x=a.x
		if wall(room,b): b.y=a.y
		if b.y>LENGTH[k]-.6 and (absf(b.x)>1.05 or not open(room)): b.y=LENGTH[k]-.6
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
	if k in ["hooks","flood"] and not people.is_empty():
		var lead=people[0]
		for p in people:
			if p.d>lead.d: lead=p
		Capsize.prepare(room,lead)
		if k=="hooks": Capsize.hooks(room,lead,dt,gap(room,2))
		else: Capsize.flood(room,lead,dt)
		return
	if k not in ["ward","claim"] or people.is_empty(): return
	var target=people[0]; var at=point(room)
	for p in people:
		if point(p).distance_to(at)<point(target).distance_to(at): target=p
	if k=="ward" and watched(people,room): return
	if pinned(room):
		place(room,at.move_toward(Vector2(-2.53,15.64),dt*9.4))
		return
	# The porter is made of torn baggage tags. It can pass through the
	# luggage, unlike the owner of the ticket. Sprint and circle it.
	var speed=5.65 if k=="ward" else 3.24 if room.marks else 1.38
	if room.t>.95:
		if target.guard>.35 and point(target).distance_to(at)<1.72: return
		place(room,at.move_toward(point(target),speed*dt))

static func threat(p: Dictionary,room: Dictionary,moved: bool,blocked: bool,dt: float) -> bool:
	match room.kind:
		"switch":
			var head=train_front(room)
			return p.d>=head-.75 and p.d<head+6.43 and p.x*rail_side(room)>-.31
		"print":
			p.noise=maxf(0.,p.noise-3.6*dt) if inside_light(p,room) else p.noise+dt
			return p.noise>1.17
		"hooks": return blocked or Capsize.claw(p,room,gap(room,0))
		"veil":
			# A small input grace covers the last footfall at the bell.
			p.noise=p.noise+dt if moved and lantern(room)>3.21 else maxf(0.,p.noise-dt*3.)
			return p.noise>.23
		"flood": return Capsize.bite(p,room)
		"kiln": return furnace(room)>3.56 and not shelter(p,room)
		"ward","claim": return not pinned(room) and point(room).distance_to(point(p))<.85
	return false

static func repel(p: Dictionary,room: Dictionary):
	p.hurt=BRUISE; p.guard=2.4; p.noise=0.
	match room.kind:
		"switch":
			p.x=-rail_side(room)*1.45
			p.d=maxf(0.,p.d-1.35)
		"print":
			# Running into the dark never fast-forwards the projector.
			p.d=minf(pool(room).y,maxf(0.,p.d-1.67))
			room.t=.71+p.d/1.923
			p.x=pool(room).x
		"hooks","flood": Capsize.recoil(p,room)
		"veil": p.d=maxf(0.,p.d-2.8)
		"ward": room.d=p.d-4.6
		"claim": room.d=maxf(-4.,p.d-4.2); room.x=-p.x

static func instruction(p: Dictionary,room: Dictionary) -> String:
	if room.kind in ["hooks","flood"]: return Capsize.instruction(p,room)
	var close=p.d>=LENGTH[room.kind]-2.4
	if close and open(room): return "穿过中央的蓝灯门"
	match room.kind:
		"switch":
			if train_front(room)+6.43<p.d: return "车过去了，向蓝灯门跑！"
			return "右轨来车，走左边蓝箭头" if rail_side(room)>0. else "左轨来车，走右边蓝箭头"
		"print":
			if inside_light(p,room): return "跟住那束光，别让影子碰到你"
			return "回到光圈里！" if p.d<pool(room).y else "跑过头了，退回光圈！"
		"veil":
			var t=lantern(room)
			return "盖头掀起来了，别动" if t>3.21 else "铃响了，停步" if t>2.47 else "往前走，听见铃声就停"
		"ward": return "盯住它，倒退到蓝灯门" if watched([p],room) else "回头！看着它，它才会停"
		"kiln":
			if furnace(room)>2.2: return "别出蓝光" if shelter(p,room) else "汽笛！快躲进柱后的蓝光"
			return "沿蓝光穿过厂房，汽笛响时躲到柱后"
		"claim":
			if pinned(room): return "它被行李牌弹开了，快跑！"
			if room.marks: return "甩开搬运工，带着行李牌冲向蓝灯门"
			return "绕开搬运工，碰到悬空的金色行李牌"
	return ""
