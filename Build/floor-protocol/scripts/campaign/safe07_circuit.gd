extends RefCounted
## Five right angles in a four-sided telephone exchange. The two rooms
## overlap at 01 and 04. Sills, ceiling pipes, desk lamps and carriers all
## have the same local coordinates on either half of an overlap.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const File=preload("res://scripts/campaign/safe07_underprint.gd")
const Seam=preload("res://scripts/campaign/safe07_seam.gd")
const Hands=preload("res://scripts/campaign/physical_items.gd")
const Returns=preload("res://scripts/campaign/safe07_lost_property.gd")
const KEYS=["cord_short","cord_long"]
const HOLD=[.31,.58]
const REACH=2.21
const SIDES=[[1,2,3,4],[1,2,3,4],[1,2,4,5]]
const PATTERNS=["0011","0101","0110","1001","1010","1100"]
const APERTURE=1.32
const ELBOW=PI*.5
const ENTRY=5.53
const PULSE=3.86
const SETTLE=1.96
const OBSERVE=.282
var gaze={}

static func room_index(at: Vector3) -> int:
	return L.switchroom(Vector2(at.x,at.z))

static func centre(section: int) -> Vector3:
	return L.EXCHANGE+section*L.CORD

static func face(section: int,edge: int) -> Transform3D:
	var basis=Basis(Vector3.UP,ELBOW*edge)
	return Transform3D(basis,centre(section)+basis.z*L.CORE)

static func nearest(v: Vector3) -> int:
	if absf(v.z)>=absf(v.x): return 0 if v.z>0. else 2
	return 1 if v.x>0. else 3

static func inside(book: Dictionary,at: Vector3) -> bool:
	return L.off_hook(at) and book.has("ring") and not book.ring.has("closed")

static func bell_time(record: Dictionary,number: int,t: float) -> float:
	var start=record.at+.362+.825*(number-1)
	return start+PULSE*maxf(0.,floorf((t-start)/PULSE))

static func code(s: Dictionary) -> String:
	return PATTERNS[posmod(s.seed, PATTERNS.size())]

static func legend(message: String) -> String:
	var tape=PackedStringArray()
	for i in 4:
		match message[i] if i<message.length() else "":
			"0": tape.append("●")
			"1": tape.append("━")
			_: tape.append("□")
	return "   ".join(tape)

static func reading(book: Dictionary) -> Array:
	var record=book.ring
	var line="01 — 04    "+legend(record.lines)
	if record.has("reply"): return ["电话交换室  /  05","回铃接通   ·   等候转接"]
	if not record.sent.is_empty(): return ["已回铃   "+legend(record.sent),line]
	return ["电话交换室  /  逐窗听铃",line]

# A transfer has exactly one inverse. A 2.64 m overlap avoids jitter and
# lets a visitor walk backwards, stop, or change direction on the seam.
static func next(section: int,v: Vector3) -> Vector2:
	if section==0:
		if v.z<ENTRY: return Vector2(1,0)
	elif section==1:
		var edge=nearest(v)
		if edge==3 and v.z>APERTURE: return Vector2(2,-ELBOW)
		if edge==0 and v.x< -APERTURE: return Vector2(2,0)
	elif section==2 and v.x>APERTURE:
		return Vector2(1,ELBOW if v.z<0. else 0.)
	return Vector2.ZERO

static func move(game,p,section: int,v: Vector3,angle: float,iris: bool):
	var offset=v.rotated(Vector3.UP,angle)
	var dest=centre(section)+offset
	# Adjacent players can cross from opposite sides in the same tick. The
	# first free lane is also clear of the projecting key box and handles.
	if not Seam.free_landing(game,p,dest):
		var front=face(section,nearest(offset))
		var local=front.affine_inverse()*dest
		for dx in [0.,-.78,.78,-1.56,1.56,-2.34,2.34,-3.12,3.12]:
			var lane=front*Vector3(clampf(local.x+dx,-5.17,5.17),local.y,1.47)
			if Seam.free_landing(game,p,lane):
				dest=lane
				break
	Seam.relocate(game,p,dest,angle!=0.,iris,angle)

func sample(game,p,section: int,record: Dictionary):
	var edge=nearest(p.position-centre(section))
	var index=SIDES[section][edge]-1
	var id=p.peer_id
	if index==4 or record.lines[index]!="_" or p.monitor or p.focus_blocked or (p.local and (game.ui_block or game.hud.rules_visible)):
		gaze.erase(id)
		return
	var eye=p.position+Vector3.UP*(1.04 if p.crouching else 1.64)
	var yaw=p.yaw if p.local else p.target_yaw
	var look=Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,yaw)
	var bay=face(section,edge)
	var panel=bay*Vector3(-1.595,1.596,.245)
	var sight=eye.direction_to(panel)
	var s=game.state
	var t=s.elapsed
	var since=t-bell_time(record,index+1,t)
	var spot=bay.affine_inverse()*p.position
	# Either read the brass indicator, or stand at this receiver long
	# enough to hear its distinctive call. Walking by is not listening.
	var hearing=absf(spot.x)<1.28 and spot.z<2.29 and p.velocity.length_squared()<.21
	var looking=eye.distance_squared_to(panel)<=9.85 and look.dot(sight)>=.91 and sight.dot(bay.basis.z)<=-.295 and game.clear_line(eye,panel+bay.basis.z*.102)
	if not looking and not hearing:
		gaze.erase(id)
		return
	if not gaze.has(id) or gaze[id].index!=index or gaze[id].start>t or gaze[id].looking!=looking:
		gaze[id]={"index":index,"start":t,"looking":looking}
	var waited=t-gaze[id].start
	if (looking and waited>=OBSERVE) or (not looking and since>=.334 and since<=.88 and waited>=since):
		var signal_bit=code(s)[index]
		record.lines=record.lines.substr(0,index)+signal_bit+record.lines.substr(index+1)
		record["heard"]=t
		gaze.erase(id)
		if not record.lines.contains("_"):
			game.log_event("分机抄录","四路都响过。图上过了 04 就是入口，规程底下却有人写了个「五」。")
		game.notify_player(id,"0%d 分机   ·   %s铃"%[index+1,"短" if signal_bit=="0" else "长"],1.45)

func tick(game):
	var s=game.state
	var book=s.imprints
	var active=book.get("ring",{})
	for id in gaze.keys():
		if not game.players.has(id): gaze.erase(id)
	for p in game.players.values():
		var section=room_index(p.position)
		if section<0:
			gaze.erase(p.peer_id)
			continue
		var v=p.position-centre(section)
		var age=s.elapsed-active.get("reply",INF)
		if section>0 and age>=SETTLE-Seam.MID and age<SETTLE:
			# The room contracts at the darkest point of the missed beat.
			var blink=book.get("seams",{}).get(p.peer_id,{})
			if not blink.get("iris",false) or blink.has("rev"): Seam.reserve(s,p,true)
		if active.has("closed") or age>=SETTLE:
			if section>0 and not p.captured:
				# At the instant the fifth headset answers, the act of
				# turning to the exit resolves into the original desk.
				move(game,p,0,v,ELBOW if section==2 and nearest(v)!=0 else .0,true)
				p.safe_until=maxf(p.safe_until,s.elapsed+4.5)
			continue
		if not Seam.member(game,p):
			gaze.erase(p.peer_id)
			continue
		var shift=next(section,v)
		var pending=book.get("seams",{}).get(p.peer_id,{})
		var entering=section==0 and pending.get("phone_entry",false) and not pending.has("rev")
		if section==0 and shift.x>0. and not entering and cos(p.yaw)<.36:
			# Walking backwards should not let someone watch the cabinets
			# pop into the aperture. Use the stair's brief iris instead.
			var entry=Seam.reserve(s,p,true)
			entry["phone_entry"]=true
			continue
		if entering:
			if s.elapsed-pending.at<Seam.MID: continue
			shift=Vector2(1,0)
			v.z=minf(v.z,ENTRY)
		if active.is_empty() and (shift.x>0. or section>0):
			active={"at":s.elapsed,"lines":"____","sent":"","turns":0}
			book["ring"]=active
			game.log_event("交换室 / 接线","墙上画了四部分机。第一窗的电话响起来了。")
		if shift.x>0.:
			move(game,p,int(shift.x),v,shift.y,entering)
			section=int(shift.x)
			if shift.y!=0.:
				active.turns+=1
				active["bent"]=s.elapsed
		if section==0: continue
		p.safe_until=maxf(p.safe_until,s.elapsed+2.6)
		if not active.has("reply"): sample(game,p,section,active)
	if active.has("closed") or s.elapsed-active.get("reply",INF)<SETTLE: return
	gaze.clear()
	active["closed"]=s.elapsed
	# Both concealed sections fold into the same public hall. Collect
	# loose equipment once, without absorbing the physical public bench.
	Returns.collect(s,active,Rect2(centre(1).x-L.EXTERIOR,L.EXCHANGE.z-L.EXTERIOR,L.CORD.x+2.*L.EXTERIOR,2.*L.EXTERIOR),L.EXCHANGE+Vector3(-2.83,.018,5.047),10)
	if not File.evidence(game,File.SWITCH):
		game.log_event("夜班转接单",File.TRACE)
		game.broadcast(File.TRACE,5.21)

func hold(game,p,key: String,delta: float) -> bool:
	var digit=KEYS.find(key)
	if digit<0: return false
	var s=game.state
	var book=s.get("imprints",{})
	var record=book.get("ring",{})
	var t=s.elapsed
	if not inside(book,p.position) or not Seam.member(game,p) or p.monitor or p.focus_blocked or p.station_latched or record.has("reply"):
		p.hold_progress=0.
		return true
	if not game._near(p,key,REACH) or not Hands.aimed(p,game.world.targets[key].area,REACH+.43):
		p.hold_progress=0.
		return true
	if t<record.get("next_at",-INF):
		p.hold_progress=0.
		return true
	p.hold_progress+=delta
	if p.hold_progress<HOLD[digit]: return true
	p.hold_progress=0.; p.station_latched=true
	if record.lines.contains("_"):
		game.notify_player(p.peer_id,"还有分机没抄到。看那对铜铃下面的灯。",3.13)
		return true
	record["strike"]=t
	record["key"]=digit
	record.sent+=str(digit)
	record["next_at"]=t+(.32 if digit==0 else .85)
	if record.sent.length()<4: return true
	if record.sent!=code(s):
		record["wrong"]=t; record["rejected"]=record.sent
		record.sent=""; record["next_at"]=t+1.42
		game.notify_player(p.peer_id,"接错了。四只簧片弹了回来，抄下的铃声还在。",2.81)
		return true
	record["reply"]=t
	game.log_event("05 总机","耳机升到一个人头顶那么高，慢慢转向我。那副耳机里，有人在敲玻璃。")
	return true
