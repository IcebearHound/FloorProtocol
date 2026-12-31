extends RefCounted
## One hazard per physical car, even during rescue. Only the host advances
## act / beat / focus. x,d are the pursuing mask or the eel's locked aim;
## both the stage and the contact test sample the same strike from them.
const ARCH=[4.,8.,12.]
const VALVES=[Vector2(1.46,4.),Vector2(-1.46,11.)]
const HOOKS=["swing","behind","roll","perch","shriek","fall","flight"]
const SNAP=1.08
const RELEASE=1.64
const TURN=1.16
const STARE=.42
const HEAR=3.9
const REACH=4.6
const DUCK=2.08
const WIND=1.18
const DASH=.54
const RECOVER=.67
const RESURFACE=.48
const ROOF=3.14
const LAST_RACK=14.36
const BREAKER=13.53

static func change(r: Dictionary,act: String):
	r.act=act; r.beat=0.; r.focus=0.

static func prepare(r: Dictionary,lead: Dictionary):
	if r.has("act"): return
	# Old saves had only marks and aisle coordinates. Never put a new
	# locked arch behind a passenger who has already crossed it.
	if r.kind=="hooks":
		change(r,"flight" if lead.d>ARCH[2] else "perch" if lead.d>ARCH[1] else "behind" if lead.d>ARCH[0] else "swing")
		r.x=lead.x; r.d=lead.d-3.6
	elif r.kind=="flood":
		change(r,"gone" if r.marks==2 else "lure")
		r.x=lead.x; r.d=lead.d

static func valid(r: Dictionary) -> bool:
	if not r.has("act"): return not r.has("beat") and not r.has("focus")
	if r.kind=="hooks": return r.act in HOOKS and r.marks==0
	if r.kind!="flood": return false
	if r.marks==2: return r.act in ["last","bite","gone"]
	return r.act in ["lure","ram","bite"] or (r.act=="reverse" and r.marks==1)

static func arch(r: Dictionary) -> int:
	match r.get("act","swing"):
		"swing": return 0
		"behind","roll": return 1
		"flight": return 3
	return 2

static func sealed(r: Dictionary) -> bool:
	match r.get("act","swing"):
		"swing": return r.get("beat",0.)<RELEASE
		"roll","fall": return r.beat<TURN
		"flight": return false
	return true

static func inversion(r: Dictionary) -> float:
	match r.get("act",""):
		"roll": return smoothstep(0.,TURN,r.beat)
		"perch","shriek": return 1.
		"fall": return 1.-smoothstep(0.,TURN,r.beat)
	return 0.

static func spring(r: Dictionary) -> float:
	var t=r.get("beat",0.)
	return smoothstep(SNAP-.24,SNAP,t)*(1.-smoothstep(SNAP+.26,RELEASE,t))

static func perch_point(gap: float) -> Vector3:
	return Vector3(gap,2.54,-ARCH[2]+.46)

# The hands through the roof grab the lane just used. Always leave a
# neighbouring lane open: never ask for a two-lane dash in the last 4 m.
static func escape_lane(r: Dictionary,gap: float) -> float:
	return r.side*1.12 if is_zero_approx(gap) else 0.

static func sight(p: Dictionary,at: Vector3) -> bool:
	var forward=Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	return forward.dot(Vector3(p.x,1.579,-p.d).direction_to(at))>.92

static func concentrate(r: Dictionary,watch: bool,dt: float) -> bool:
	r.focus=clampf(r.focus+(dt if watch else -dt*2.5),0.,STARE)
	return r.focus>=STARE

static func hooks(r: Dictionary,p: Dictionary,dt: float,gap: float):
	var at=Vector2(p.x,p.d)
	match r.act:
		"swing":
			if p.d>ARCH[0]:
				change(r,"behind")
				r.x=p.x; r.d=.23
			elif p.d>1.05 or r.beat>0.:
				r.beat+=dt
				if r.beat>=4.22: change(r,"swing")
		"behind":
			# A passenger has come loose. It crosses the rack the player
			# just cleared and closes to arm's length behind their neck.
			r.beat+=dt
			r.x=move_toward(r.x,p.x,dt*3.8)
			r.d=maxf(-1.15,p.d-lerpf(3.83,.67,smoothstep(0.,HEAR,r.beat)))
			if concentrate(r,cos(p.yaw)<-.64 and sight(p,Vector3(r.x,1.64,-r.d)),dt): change(r,"roll")
		"roll":
			r.beat+=dt
			if p.d>ARCH[1]: change(r,"perch")
		"perch":
			if p.d>8.4:
				r.beat+=dt
				if concentrate(r,p.pitch>.19 and sight(p,perch_point(gap)),dt): change(r,"shriek")
			else: r.beat=0.; r.focus=0.
		"shriek":
			r.beat+=dt
			if concentrate(r,p.pitch<-.65,dt): change(r,"fall")
		"fall":
			r.beat+=dt
			if p.d>ARCH[2]:
				change(r,"flight")
				r.x=p.x; r.d=p.d-2.78
		"flight":
			r.beat+=dt
			var mask=Vector2(r.x,r.d).move_toward(at,dt*3.81)
			r.x=mask.x; r.d=mask.y

static func claw(p: Dictionary,r: Dictionary,gap: float) -> bool:
	match r.get("act",""):
		"swing":
			return spring(r)>.81 and absf(p.x-gap)<.83 and p.d>ARCH[0]-2.24
		"behind","flight":
			return Vector2(p.x,p.d).distance_to(Vector2(r.x,r.d))<.78
		"perch": return r.beat>=REACH and p.d>8.4
		"shriek": return r.beat>=DUCK and p.d>8.4
	return false

static func bait(p: Dictionary,r: Dictionary) -> bool:
	return r.marks<2 and Vector2(p.x,p.d).distance_to(VALVES[int(r.marks)])<.95

static func water(r: Dictionary) -> float:
	return clampf(.28+r.t*.117-r.marks*1.44,.17,1.74) if r.marks<2 else .12

static func from_roof(r: Dictionary) -> float:
	if r.get("act","")=="reverse": return smoothstep(.09,TURN,r.beat)
	return 1. if r.marks==1 else 0.

static func charging(r: Dictionary) -> bool:
	return r.get("act","") in ["ram","bite"]

static func breaking(r: Dictionary) -> bool:
	return r.marks==2 and r.get("act","")=="bite"

static func gate_dive(r: Dictionary) -> float:
	if r.marks<2: return from_roof(r)
	if r.get("act","gone")=="gone": return 0.
	if not breaking(r): return 1.
	return 1.-smoothstep(0.,RESURFACE,r.beat-wind(r)-DASH)

static func drained(r: Dictionary) -> bool:
	return r.marks==2 and gate_dive(r)<=0.

static func wind(r: Dictionary) -> float:
	return .78 if r.marks==2 else WIND

static func rush(r: Dictionary) -> float:
	return smoothstep(wind(r),wind(r)+DASH,r.beat) if charging(r) else 0.

static func mouth(r: Dictionary) -> Vector2:
	# The mouth, not the tail, is the hit volume. Once it flares it
	# traverses a fixed strip; turning the camera cannot steer a strike.
	var s=-1. if r.marks==1 else 1.
	var reach=lerpf(3.54,-1.17,rush(r))
	var sway=0. if charging(r) else .56*sin(r.t*2.36)
	return Vector2(clampf(r.x+sway,-1.61,1.61),r.d+s*reach)

static func flood(r: Dictionary,p: Dictionary,dt: float):
	r.beat+=dt
	match r.act:
		"lure":
			r.x=p.x; r.d=p.d
			var head=mouth(r)
			var ready=bait(p,r) and (r.marks==0 or (p.pitch>.16 and sight(p,Vector3(head.x,2.49,-head.y))))
			if concentrate(r,ready,dt):
				var valve=VALVES[int(r.marks)]
				r.x=valve.x*.83; r.d=valve.y
				change(r,"ram")
			elif r.beat>=(3.53 if r.marks==0 else 5.41) and not ready:
				change(r,"bite")
		"ram","bite":
			if r.beat<wind(r)+DASH+RECOVER: return
			if r.act=="ram":
				r.marks+=1
				change(r,"reverse" if r.marks==1 else "last")
			else:
				change(r,"gone" if r.marks==2 else "lure")
		"reverse":
			if r.beat>=TURN: change(r,"lure")
		"last":
			# The adult bites an entire half-car. Commit to a side before
			# the wind-up; circling the valve cannot re-aim the attack.
			if p.d>=BREAKER:
				r.x=.83 if p.x>=0. else -.83
				r.d=15.22
				change(r,"bite")

static func bite(p: Dictionary,r: Dictionary) -> bool:
	if water(r)>1.59: return true
	if not charging(r) or r.beat<wind(r) or r.beat>=wind(r)+DASH: return false
	if breaking(r):
		return absf(p.d-mouth(r).y)<.931 and p.x*signf(r.x)>-.24
	return Vector2(p.x,p.d).distance_to(mouth(r))<.79

static func recoil(p: Dictionary,r: Dictionary):
	if r.kind=="hooks":
		p.d=maxf(0.,p.d-1.7)
		match r.get("act",""):
			"behind": r.beat=0.; r.d=p.d-3.83
			"perch","shriek": change(r,"perch")
			"flight": r.d=p.d-3.6
	else:
		if water(r)>1.59: r.t=(.87+r.marks*1.44)/.117
		if charging(r):
			p.d=maxf(0.,p.d-1.26)
			# A body between the mouth and the wheel takes the blow.
			if r.act=="ram" and r.beat>=WIND and r.beat<WIND+DASH: change(r,"lure")

static func instruction(p: Dictionary,r: Dictionary) -> String:
	match r.get("act",""):
		"swing":
			if not sealed(r): return "它缩回去了，冲过蓝箭头！"
			return "退开！它正抓向箭头" if r.beat>0. else "靠近第一排，引它扑向蓝箭头"
		"behind": return "身后有拖链声，回头盯住它！"
		"roll": return "吊环在脚下……" if sealed(r) else "转回去，沿头顶蓝箭头过第二排"
		"perch": return "靠近最后一排，抬头找那张脸" if p.d<=8.4 else "抬头，看准最后一排探下来的脸"
		"shriek": return "别看它！低头看脚下！"
		"fall": return "它松手了……" if sealed(r) else "穿过脚下的箭头，接着换道！"
		"flight": return "它追上来了，跑进蓝灯门！" if p.d>LAST_RACK else "巨手抓住了原路！换到相邻的蓝箭头"
		"lure":
			if r.marks==0: return "等水纹变红再闪开" if bait(p,r) else "贴近右边黄阀，把它引过来"
			return "回头往上看，把它引向阀门" if bait(p,r) else "水在头顶！靠近前面左侧的黄阀"
		"ram": return "离开黄阀，往过道中间闪！" if r.beat<WIND+DASH else "咬住了，快走！"
		"reverse": return "水往上流了……"
		"last": return "闸门外还有一条……向前引它出来"
		"bite":
			if r.beat>=wind(r)+DASH: return "趁它潜下去，快走！"
			if breaking(r): return "整排座位都要被吞了！闪到另一边的蓝光里"
			return "它冲过来了，横向闪开！"
	return "穿过中央的蓝灯门"
