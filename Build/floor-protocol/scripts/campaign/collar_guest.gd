extends "res://scripts/campaign/guest_stage.gd"
## Attached to one real shoulder, not another roster slot. A light from
## someone else or a low, still bow loosens the weight. No damage or hold.
const Guest=preload("res://scripts/campaign/shoulder_hitcher.gd")
const Ground=preload("res://scripts/campaign/rain_ground.gd")
var weight
var token=""
var released=false
var tension=0.
var bow_at=Vector3.INF
var creature
var puddle
var pads=[]
var cue=-1
var off=false

static func active(f) -> bool:
	return f.done.has("ask") and not f.done.has("close") and not f.done.has("decline")

static func shoulder(p) -> Vector3:
	return p.global_position+Vector3(.19,1.04 if p.crouching else 1.53,.18).rotated(Vector3.UP,p.yaw)

static func first_person(id: int,s) -> bool:
	return id==s.id and s.fall<0.

static func occupied(p) -> bool:
	return p.perch.active() or p.perch.amount>0. or p.lift_riding

func guide(c,s: Dictionary) -> Array:
	var bearer=c.game.players.get(s.id)
	var p=c.game.local_player
	var age=c.public.five_day.event_seconds-s.at
	if age<1.86 or s.fall>=0. or not is_instance_valid(bearer) or not present_body(p): return []
	if (age>8.43 and s.struggle<.02) or bearer.global_position.distance_to(p.global_position)>9.: return []
	if p==bearer: return ["搭肩客","衣领里有另一道呼吸。","蹲下低头，保持不动"]
	return ["搭肩客","同伴的肩上趴着东西。","用手电照住它"]

static func assistant(c,p):
	for a in c.game.players.values():
		if a==p or not present_body(a) or a.focus_blocked or occupied(a) or not a.effective_flashlight(): continue
		if not c.member_tokens.has(a.peer_id) or a.inventory.amount("flashlight",a)<=0: continue
		if sees(c,a,shoulder(p),8.6,.938): return a.peer_id
	return 0

func find_collar(c,now: float):
	var best=5.6
	var door=c.targets.home_door.global_position
	for p in c.game.players.values():
		if not present_body(p) or occupied(p) or str(c.member_tokens.get(p.peer_id,"")).is_empty(): continue
		var gap=p.global_position.distance_to(door)
		if gap<best:
			weight=p
			best=gap
	if not is_instance_valid(weight): return
	token=c.member_tokens[weight.peer_id]
	shared={"id":weight.peer_id,"at":now,"fall":-1.,"struggle":0.,"torch":0}

func shed(w,now: float,torch: int):
	var c=w.c
	var front=Vector3.FORWARD.rotated(Vector3.UP,weight.yaw)
	var floor_point=weight.global_position
	for angle in [0.,.83,-.83,1.37,-1.37,2.19,-2.19,PI]:
		var foot=Ground.floor_at(c,weight.global_position+front.rotated(Vector3.UP,angle)*1.09)
		if not foot.is_finite(): continue
		var guess=foot+Vector3.UP*.32
		if not c.game.clear_line(eye(weight),guess): continue
		if not [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK].all(func(d):return c.game.clear_line(guess,guess+d*.35)): continue
		floor_point=foot
		break
	shared["before"]=shoulder(weight)
	shared["floor"]=floor_point+Vector3.UP*.294
	shared.fall=now
	var method="蹲下，低头，屏住一口气。那双手松开了。" if torch==0 else "同伴把手电照向我的肩。它顺着那道光，睁开了嘴里的眼睛。"
	remember(w,"hitcher","医院领条 · 衣领",method+"落到地上以后，它还在做跟我一样的呼吸。")

func tick(w,dt: float):
	if released: return
	var c=w.c
	var now=float(c.model.data.five_day.event_seconds)
	if shared.is_empty():
		if not c.model.has_fact("five_hitcher"): find_collar(c,now)
		return
	if shared.fall>=0.:
		if now-shared.fall>3.77:
			released=true
			shared={}
		return
	var id=shared.id
	if not is_instance_valid(weight) or c.game.players.get(id)!=weight or token!=c.member_tokens.get(id) or weight.downed or weight.captured or occupied(weight):
		weight=null
		token=""
		tension=0.
		bow_at=Vector3.INF
		shared={}
		return
	if now-shared.at<1.08: return
	var torch=assistant(c,weight)
	var steady=present_body(weight) and weight.crouching and weight.pitch<-.47 and not weight.focus_blocked
	if not steady or not bow_at.is_finite() or bow_at.distance_squared_to(weight.global_position)>.025:
		bow_at=weight.global_position
		steady=false
	if torch>0:
		tension+=dt/1.12
	elif steady:
		tension+=dt/1.48
	else:
		tension=maxf(0.,tension-dt*1.7)
	shared.struggle=snappedf(minf(1.,tension),.02)
	shared.torch=torch
	if tension>=1.: shed(w,now,torch)

func mount(_w):
	creature=Guest.new()
	add_child(creature)
	creature.build()
	var soot=Meshwork.new()
	soot.turn(Vector3.ZERO,[Vector2(0.,0.),Vector2(.238,.001),Vector2(.194,.004),Vector2(0.,.006)],Color("1d1114"),soot.GLAZE,21)
	for i in 28:
		var end=Vector3(.168+.147*absf(sin(i*6.7)),.002,0.).rotated(Vector3.UP,i*2.399)
		soot.sweep([Vector3.ZERO,end*.58,end.rotated(Vector3.UP,.064),1.17*end],.004+.003*(i%3),Color("31191b"),soot.GLAZE,5)
	puddle=prop(soot,self,"Trace")
	puddle.hide()
	for s in [-1,1]:
		var hand=Hand.new()
		add_child(hand)
		hand.flesh.set_shader_parameter("ambient",.17)
		pads.append(hand)

func sample(w,s: Dictionary,_dt: float):
	var c=w.c
	var p=c.game.players.get(int(s.id))
	var viewer=c.game.local_player
	var fallen=s.fall>=0.
	if not fallen and (not is_instance_valid(p) or p.hidden or p.traversing or occupied(p)):
		hide()
		return
	var age=time-s.at
	var dropping=maxf(0,time-s.fall) if fallen else 0.
	var run=smoothstep(.06,.88,dropping)
	var lift=smoothstep(.22,1.23,age)*(1.-smoothstep(2.59,3.62,dropping))
	if lift<.001:
		hide()
		return
	var pov=first_person(viewer.peer_id,s) and not viewer.dev_third_person
	var aim=eye(viewer)
	if fallen:
		creature.global_position=s.before.lerp(s.floor,run)+Vector3.UP*(.27*sin(run*PI))
		creature.rotation.y=atan2(aim.x-s.floor.x,aim.z-s.floor.z)
		puddle.global_position=s.floor-Vector3.UP*.288
		puddle.visible=run>.78
		puddle.scale=Vector3(1.,1.,.77)*maxf(.001,smoothstep(.78,1.,run)*lift)
	else:
		puddle.hide()
		creature.global_position=shoulder(p)+Vector3(-.19,.066,.11).rotated(Vector3.UP,p.yaw)
		creature.rotation.y=p.yaw
	creature.scale=Vector3.ONE*(.19+.83*lift)
	creature.visible=not pov
	if creature.visible: creature.pose(time,creature.to_local(aim),s.struggle*(1.-run),run)
	for i in 2:
		var hand=pads[i]
		hand.visible=pov and viewer.camera.current and not viewer.monitor and not c.game.ui_block
		if not hand.visible: continue
		var side=-1 if i==0 else 1
		var lens=viewer.camera
		var h=.273*tan(deg_to_rad(lens.fov)*.5)
		var size=lens.get_viewport().get_visible_rect().size
		var edge=h*size.aspect()
		var tremor=.014*sin(age*5.4+i)+s.struggle*.017*sin(age*23.)
		var high=lift*(1.-.41*s.struggle)
		var frame=Basis.from_euler(Vector3(.31,.086*side,side*1.22)).scaled_local(Vector3(-side,1.,1.)*.61)
		hand.global_transform=lens.global_transform*Transform3D(frame,Vector3(side*(edge+.017+.17*(1.-high)),-h*(.64+.36*(1.-high))+tremor,-.273))
		hand.reach(time+i,.16+.27*s.struggle+.09*sin(time*3.3+i*.56),.88+.14*sin(time*1.71))
	var beat=floori(age/8.77)
	if not fallen and beat!=cue:
		if fposmod(age,8.77)<1.17:
			if pov: c.game.sound.effect("other_collar",-19)
			else: c.game.sound.spatial("other_collar",creature.global_position,-17)
		cue=beat
	if fallen and not off:
		if dropping<.51: c.game.sound.spatial("other_fall",s.floor,-14)
		off=true
