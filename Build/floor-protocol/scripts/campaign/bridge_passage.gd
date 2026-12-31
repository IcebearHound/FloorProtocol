extends RefCounted
## Only the host samples the real planks. A stillness timer is transient;
## a completed pause and a completed walk belong to the resident, not a peer ID.
const Motion=preload("res://scripts/player_motion_guard.gd")
const CENTRE=.60
const HOLD=.85
const Gallery=preload("res://scripts/campaign/bridge_gallery.gd")
const HALF_TURN=Basis(Vector3.LEFT,Vector3.UP,Vector3.FORWARD)
var still={}
var bend: Vector3
var second: Vector3
var seam: float
var repeat_frame: Transform3D
var gallery: Gallery

func setup(r):
	close()
	still.clear()
	# The two maps share the same west-to-north elbow, at different chainages.
	bend=Vector3(-27.,-10.,-45.) if r.e.Space.active(r.e.c) else Vector3(-30.,r.at.y,-55.5)
	for point in r.e.c.map.get_meta("metro_connector_path",[]):
		if point.x<r.end.x and absf(point.z-r.at.z)<.1:
			bend=point
			break
	# Walk west, north, then east. The straight after the second right
	# shares its sightline with the original approach to the first right.
	second=bend+Vector3.FORWARD*9.
	var length=r.end.x-bend.x
	var next_bend=second+Vector3.RIGHT*length
	seam=second.x+length*.5
	repeat_frame=Transform3D(HALF_TURN,next_bend-HALF_TURN*bend)

func sync(r,enabled: bool):
	if enabled==is_instance_valid(gallery): return
	if not enabled:
		close()
		return
	gallery=Gallery.new()
	r.props.add_child(gallery)
	gallery.build(r,bend,second,repeat_frame)

func close():
	if is_instance_valid(gallery): gallery.free()
	gallery=null

static func active(f: Dictionary) -> bool:
	return f.event=="E-01" and f.done.has("open") and not f.done.has("bridge")

static func valid(s: Dictionary) -> bool:
	for key in ["steady","turns"]:
		var rows=s.get(key,{})
		if not rows is Dictionary or rows.size()>128: return false
		for token in rows:
			if not s.crossings.has(token): return false
			var n=rows[token]
			if key=="steady":
				if not n is bool or not n or s.crossings[token]!=2: return false
			elif not (n is float or n is int) or not is_finite(n) or n!=floor(n) or n<1 or n>3: return false
	return true

func reset_attempt(s: Dictionary,token: String,stage: int):
	s.crossings[token]=stage
	s.steady.erase(token)
	still.erase(token)

func walk(r,p,token: String,point: Vector3,previous: Vector3,dt: float,contact: bool):
	var s=r.state()
	var f=r.e.c.model.data.five_day
	var d=point-r.at
	var stage=int(s.crossings.get(token,0))
	var upright=not p.downed and not p.hidden and not p.traversing and not p.captured and not p.perch.active() and not p.lift_riding
	var start=upright and d.x>=2.52 and d.x<3.85 and absf(d.z)<.84 and absf(d.y)<.19
	if start:
		reset_attempt(s,token,1)
		return
	if stage==3: return
	if not s.crossings.has(token): s.crossings[token]=0
	if stage==0 or not f.done.has("steps"): return
	var step=point.distance_to(previous)
	var patient=token==f.injury.get("token","")
	var held=not patient or contact
	# No jumping the middle, wading beside the planks or catching the rail
	# at the exit. The existing short IK regrip window never earns a stamp.
	if not upright or step>.4 or absf(d.z)>.48 or d.y<.065 or d.y>.19 or d.x< -3.03 or d.x>=2.52:
		reset_attempt(s,token,0)
		return
	if not held:
		if step>.006 or absf(d.x)>CENTRE: still.erase(token)
		if s.support.is_empty() or r.support_acquire<=0.: reset_attempt(s,token,0)
		return
	if stage==1:
		if d.x<1.92: reset_attempt(s,token,0); return
		s.crossings[token]=2
	if not s.steady.has(token):
		if absf(d.x)>CENTRE or step>.006 or Vector2(p.velocity.x,p.velocity.z).length()>.13 or p.focus_blocked:
			still.erase(token)
			return
		still[token]=float(still.get(token,0.))+minf(.1,dt)
		if still[token]>=HOLD:
			s.steady[token]=true
			still.erase(token)
		return
	if d.x> -2.85: return
	reset_attempt(s,token,3)
	if s.cargo.mode=="held" and s.cargo.holder==token and p.inventory.equipped=="evac_toolbox" and not r.case_contact.is_empty() and r.case_contact.peer==p.peer_id and Time.get_ticks_msec()-int(r.case_contact.ticks)<250:
		s.cargo.crossed=true

static func absent(s: Dictionary,c) -> bool:
	for token in s.get("gate_cohort",{}):
		if s.crossings.get(token,0)!=3 and not c.game.players.has(c.member_tokens.find_key(token)): return true
	return false

static func missing(s: Dictionary,c) -> String:
	if absent(s,c): return "还有同伴没过桥，等他用原身份回来。"
	for id in c.game.players:
		if s.crossings.get(c.member_tokens.get(id,""),0)!=3: return "从黄标上桥，在桥心停到灯变白。伤者要一路扶稳。"
	return ""

static func clue(r,token: String,lap: int) -> String:
	if lap<2: return ""
	var c=r.e.c
	var s=r.state()
	var f=c.model.data.five_day
	if lap==2: return "又是这个弯。转身往回走，桥上还有脚步声。"
	if not f.done.has("steps"): return "回到铁门前，站定看着铁网三秒，再从黄标上桥。"
	if absent(s,c): return "有人还留在桥那头。等离线的同伴用原身份回来过桥。"
	if c.game.players.size()==1 and s.crossings.get(token,0)!=3:
		return "提箱回黄标处，蹲下按左键扶栏。桥心停到灯变白再走。"
	for id in c.game.players:
		var who=c.member_tokens.get(id,"")
		if s.crossings.get(who,0)==3: continue
		var who_name="你" if who==token else str(c.game.roster.get(id,{}).get("name","队友")).left(10)
		if who==f.injury.get("token",""): return who_name+"还没过。回黄标处并肩搀扶，桥心停到灯变白再走。"
		return who_name+"还没过。从黄标上桥，桥心停到灯变白，别踩进水里。"
	if not s.cargo.crossed: return "人齐了，箱子没过。回黄标处把工具箱提在手上，停稳再过桥。"
	return "别往前走了。带上工具箱，在桥尾等所有人站到一起。"

func in_gallery(point: Vector3,width: float) -> bool:
	var d=point-second
	return d.x>=-width and point.x<=2.*seam-second.x+width and absf(d.z)<=width and d.y>-.35 and d.y<2.3

func fold(r,p,token: String,point: Vector3,previous: Vector3):
	if point.x<seam or point.x<previous.x or not in_gallery(point,r.half_width): return
	if p.downed or p.traversing or p.hidden or p.captured or p.lift_riding: return
	var c=r.e.c
	# The half-turn is its own inverse. Keep the exact lane, height and
	# overshoot; if another resident is here, walk a little farther first.
	var at=c.ORIGIN+repeat_frame*point
	if c.game.players.values().any(func(other): return other!=p and other.global_position.distance_squared_to(at)<.36): return
	if not p.get_world_3d().direct_space_state.intersect_shape(p.motion_guard.motion_query(at,p),1).is_empty(): return
	if p.perch.active(): c.shoulders.leave(c,p.peer_id)
	var s=r.state()
	var lap=mini(3,int(s.turns.get(token,0))+1)
	s.turns[token]=lap
	if s.support==token or token==c.model.data.five_day.injury.get("token",""): s.support=""
	if s.cargo.mode=="held" and s.cargo.holder==token:
		# Keep the original case on this side of the fold even if the player
		# releases it before the next skinning frame.
		r.case_contact={}
		r.cargo_acquire=.95
		var box=at-c.ORIGIN
		s.cargo.position=[box.x,box.y+.14,box.z]
	var words=clue(r,token,lap)
	place(c,p,p.trail_revision+1,at,words)
	r.poses[token]=at-c.ORIGIN
	if not p.local and not c.game.practice:
		c._bridge_turn.rpc_id(p.peer_id,c.session_clock_epoch,p.trail_revision,at,words)

func place(c,p,revision: int,at: Vector3,words: String):
	# Retain the fraction of a stride predicted while the host's seam
	# acknowledgement was in flight. The next pose gets the normal sweep.
	if p.local:
		var predicted=c.ORIGIN+repeat_frame*(p.global_position-c.ORIGIN)
		if predicted.distance_to(at)<.32: at=predicted
	var stride=HALF_TURN*p.velocity
	var facing=p.rotation.y+PI
	var bob=p.bob
	var clock=p.foot_clock
	var guard=p.motion_guard
	var air=[p.grounded,guard.air_since,guard.takeoff_y,guard.peak_y]
	p.trail_revision=revision
	Motion.place(p,at,wrapf(p.yaw+PI,-PI,PI))
	p.face_yaw(facing)
	p.velocity=stride
	p.bob=bob
	p.foot_clock=clock
	p.grounded=air[0]; guard.air_since=air[1]; guard.takeoff_y=air[2]; guard.peak_y=air[3]
	p.reset_physics_interpolation()
	if not p.local: return
	if is_instance_valid(p.camera): p.camera.reset_physics_interpolation()
	if not words.is_empty(): c.message(words,6.,"bridge_turn")
