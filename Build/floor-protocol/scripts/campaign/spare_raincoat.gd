extends "res://scripts/campaign/guest_stage.gd"
## No physics joint and no player drag. The game host owns both ends of a
## single rescue line. It must disappear at a wall, a doorway or a handoff.
const Raincoat=preload("res://scripts/campaign/loose_oilskin.gd")
const Cord=preload("res://shaders/slack_line.gdshader")
const Floor=preload("res://scripts/campaign/rain_ground.gd")
const Space=preload("res://scripts/campaign/campaign_space.gd")
const HOUSE=AABB(Vector3(-18.71,-.12,-31.111),Vector3(13.58,1.32,12.101))
var pair={}
var reach=-1.
var first=-1.
var done=false
var pulse=0.
var coat
var lines=[]
var last=-1.
var step_no=-1
var clicked=false
var gone=false

static func active(f) -> bool:
	return f.done.has("delay") and not f.done.has("gather")

static func hand(p) -> Vector3:
	return p.global_position+Vector3(-.225,.571 if p.crouching else .89,-.213).rotated(Vector3.UP,p.yaw)

static func resident(c,p) -> bool:
	if not present_body(p) or p.perch.active() or p.lift_riding or not c.member_tokens.has(p.peer_id): return false
	var at=Space.legacy(c,"A02",p.global_position-c.ORIGIN)
	return HOUSE.has_point(at)

static func clear_floor(c,guess: Vector3) -> Vector3:
	var at=Floor.floor_at(c,guess,.44,.71)
	if not at.is_finite() or not c.game.clear_line(at+Vector3.UP*.05,at+Vector3.UP*2.12): return Vector3.INF
	for side in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		if not c.game.clear_line(at+Vector3.UP*1.1,at+Vector3.UP*1.1+side*.48): return Vector3.INF
	return at

static func dry_point(c,a,b) -> Vector3:
	if a.global_position.distance_squared_to(b.global_position)>7.*7. or not c.game.clear_line(hand(a),hand(b)): return Vector3.INF
	var at=clear_floor(c,(a.global_position+b.global_position)*.5)
	if not at.is_finite(): return Vector3.INF
	for body in [a,b]:
		if not c.game.clear_line(eye(body),at+Vector3.UP*1.24): return Vector3.INF
	return at

static func alone(c,p) -> Vector3:
	var front=Vector3.FORWARD.rotated(Vector3.UP,p.yaw)
	for angle in [0.,.48,-.48,1.12,-1.12,1.82,-1.82,PI]:
		for distance in [3.47,2.37]:
			var guess=p.global_position+front.rotated(Vector3.UP,angle)*distance
			if not HOUSE.has_point(Space.legacy(c,"A02",guess-c.ORIGIN)): continue
			var at=clear_floor(c,guess)
			if at.is_finite() and c.game.clear_line(eye(p),at+Vector3.UP*1.13) and c.game.clear_line(hand(p),at+Vector3.UP*.72): return at
	return Vector3.INF

func guide(c,s: Dictionary) -> Array:
	var id=c.game.local_player.peer_id
	var age=c.public.five_day.event_seconds-s.at
	if (id!=s.a and id!=s.b) or s.tied>=0. or age<.93 or age>8.54 or not present_body(c.game.local_player): return []
	if s.b==0: return ["集合绳","另一头系在一件空雨衣上。","往那双湿靴子靠近"]
	return ["集合绳","中间还站着一个人。","沿绳靠近彼此，别让它绷紧"]

func reset_line():
	reach=-1.
	pair={}
	shared={}

func cast(c,now: float):
	if first<0.: first=now
	var people=c.game.players.values().filter(func(p): return resident(c,p))
	if people.is_empty(): return
	var a
	var b
	var mark=Vector3.INF
	for i in people.size():
		for j in range(i+1,people.size()):
			if people[i].global_position.distance_squared_to(people[j].global_position)<2.57*2.57: continue
			var dry=dry_point(c,people[i],people[j])
			if not dry.is_finite(): continue
			a=people[i]
			b=people[j]
			mark=dry
			break
		if a!=null: break
	if not mark.is_finite() and people.size()==1 and (c.game.players.size()==1 or now-first>13.):
		a=people.front()
		mark=alone(c,a)
	if not mark.is_finite(): return
	for person in [a,b]:
		if is_instance_valid(person): pair[person.peer_id]=[person.get_instance_id(),c.member_tokens[person.peer_id]]
	shared={"at":now,"a":a.peer_id,"b":b.peer_id if b else 0,"point":mark,"pull":1.,"tied":-1.}

func tick(w,dt: float):
	if done: return
	var c=w.c
	var now=float(c.model.data.five_day.event_seconds)
	if shared.is_empty() and c.model.has_fact("five_coat"): return
	if not shared.is_empty() and shared.tied>=0.:
		if now-shared.tied>3.42:
			done=true
			reset_line()
		return
	for id in pair:
		var body=c.game.players.get(id)
		if not is_instance_valid(body) or body.get_instance_id()!=pair[id][0] or c.member_tokens.get(id)!=pair[id][1] or not resident(c,body):
			reset_line()
			return
	pulse-=dt
	if pulse>0.: return
	pulse=.17 if shared.is_empty() else .071
	if shared.is_empty():
		cast(c,now)
		return
	var a=c.game.players[shared.a]
	var b=c.game.players.get(shared.b)
	var point=dry_point(c,a,b) if b else shared.point
	if not point.is_finite() or a.global_position.distance_to(point)>6.1 or not c.game.clear_line(hand(a),point+Vector3.UP*.72):
		reset_line()
		return
	shared.point=point
	var gap=a.global_position.distance_to(b.global_position if b else point)
	shared.pull=snappedf(smoothstep(1.05,3.15,gap),.02)
	if gap<(1.71 if b else 1.33) and now-shared.at>1.4:
		if reach<0.: reach=now
	else: reach=-1.
	if reach>=0. and now-reach>=.51:
		shared.tied=now
		var words="我沿着绳子，找到一双自己会走路的雨靴。它们停在雨衣下面，没接上脚。"
		if b: words="我和同伴各牵着绳子的一头。走到一起时，雨衣空了，地上还有第三双鞋在原地踏步。"
		remember(w,"coat","卫生间转移 · 集合绳",words)

func mount(_w):
	coat=Raincoat.new()
	add_child(coat)
	coat.weave()
	for i in 2:
		var line=MeshInstance3D.new()
		var tube=CylinderMesh.new()
		tube.cap_top=false
		tube.cap_bottom=false
		tube.top_radius=.012
		tube.bottom_radius=.012
		tube.height=1.
		tube.radial_segments=9
		tube.rings=63
		line.mesh=tube
		line.material_override=ShaderMaterial.new()
		line.material_override.shader=Cord
		line.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		line.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		line.set_meta("optical_only",true)
		line.extra_cull_margin=8.
		add_child(line)
		lines.append(line)

func sample(w,s: Dictionary,dt: float):
	var c=w.c
	var a=c.game.players.get(s.a)
	var b=c.game.players.get(s.b)
	if not is_instance_valid(a) or s.b>0 and not is_instance_valid(b):
		hide()
		return
	var age=time-s.at
	var loose=time-s.tied if s.tied>=0. else 0.
	var drop=smoothstep(.14,1.05,loose)
	var size=smoothstep(.11,1.37,age)*(1.-smoothstep(2.57,3.27,loose))
	if age<.11 or size<.002:
		hide()
		return
	var aim=eye(c.game.local_player)
	var pos=s.point
	var look_at_a=a.global_position
	var approach=look_at_a-pos
	var yaw=atan2(approach.x,approach.z)-(PI*.5 if b else 0.)
	if s.at!=last:
		coat.global_position=pos
		coat.rotation.y=yaw
		step_no=-1
		clicked=false
		gone=false
		last=s.at
	coat.global_position=coat.global_position.lerp(pos,1.-exp(-dt*12.))
	if loose==0.: coat.rotation.y=lerp_angle(coat.rotation.y,yaw,1.-exp(-dt*13.))
	coat.scale=Vector3.ONE*maxf(.003,size*.94)
	coat.pose(time,s.pull,drop,coat.to_local(aim))
	coat.chest.scale.y=maxf(.007,coat.chest.scale.y*(1.-drop*.948))
	coat.chest.position.y*=1.-drop
	coat.lamp.light_energy=size*.49
	var tension=clampf(1.-.58*s.pull,.24,1.)
	for i in 2:
		var line=lines[i]
		line.visible=drop<.96
		if not line.visible: continue
		var owner=b if i==1 else a
		var cuff=coat.marks[1-i].global_position
		var start=hand(owner) if owner else coat.global_position+Vector3.UP*.021
		var toward=cuff-start
		if toward.length()<.037:
			line.hide()
			continue
		line.global_position=start
		line.material_override.set_shader_parameter("toward",toward)
		line.material_override.set_shader_parameter("draw",Vector4(time,.46*tension if owner else .043,s.pull,drop))
	var beat=floori(age*1.331)
	if not clicked and age<.83:
		c.game.sound.spatial("other_rescue",pos+Vector3.UP*1.43,-18)
		clicked=true
	if loose>.08 and not gone:
		if loose<.53: c.game.sound.spatial("other_shed",pos+Vector3.UP*.37,-15)
		gone=true
	if beat!=step_no and age>.96:
		step_no=beat
		if beat<7 or beat%6==0 or loose>.52: c.game.sound.spatial(Floor.splash(beat),pos,-19)
