extends "res://scripts/campaign/safe07_stairs.gd"
## The levelling flight beyond the unmarked turn. The benchmark loses
## 2.10 m on EVERY new landing, even if you are climbing. A single person
## has to walk a complete flight under the twelve handrail contacts.
const Walk=preload("res://scripts/campaign/safe07_walk.gd")
const Returns=preload("res://scripts/campaign/safe07_lost_property.gd")
const Seam=preload("res://scripts/campaign/safe07_seam.gd")
const ENTRY=.834
const CUT=.411
const GLOW=Color("ff7d36")
const BITS=[63,6,91,79,102,109,125,7,127,111]
const OFFSETS=[Vector2(0,.056),Vector2(.027,.028),Vector2(.027,-.028),Vector2(0,-.056),Vector2(-.027,-.028),Vector2(-.027,.028),Vector2(0,0)]
var ends: Node3D
var gate: CollisionShape3D
var fixtures=[]
var leds: MultiMesh
var nosings: MultiMesh
var display_offset=Vector2i(-9999,0)

static func phase(at: Vector3) -> float:
	return (L.LIP.x-at.x)/L.SHAFT_SPAN

static func reading(book: Dictionary,p) -> Array:
	var row=book.sounding.readers.get(p.peer_id,{})
	var meters=(189+21*row.get("landings",1))*.1
	var status="沉降观测   −%.2f m"%meters
	if row.get("arm")!=null: status="扶手接点   %02d  /  12"%row.steps
	return ["B4  /  水准复测",status]

func landing(point: Vector3) -> Vector3:
	ramp_support(point,-1.,2.92)
	var rest=point+Vector3(-4.35,-RISE,0.)
	solid(rest+Vector3.DOWN*.09,Vector3(1.74,.18,3.10),"")
	solid(rest+Vector3.UP*3.017,Vector3(1.74,.325,3.10),"")
	var soffit=solid(point+Vector3(-L.RUN*.5,1.961,0),Vector3(4.067,.302,3.1),"")
	soffit.rotation.z=atan(RISE/L.RUN)
	for side in [-1,1]:
		solid(point+Vector3(-2.61,.354,side*1.548),Vector3(L.SHAFT_SPAN,5.16,.18),"")
		solid(rest+Vector3(0,1.633,side*1.408),Vector3(1.619,.936,.266),"")
	return rest

func install(map: Node3D,world):
	stock=world.checkpoint.stock
	begin(map,"RepeatingStaff",{})
	var treads=[]
	var walls=[]
	for i in L.SHAFT_RUNS:
		var point=L.LIP+L.INTERVAL*i
		var frame=Basis(Vector3.UP,PI).scaled(Vector3(1.,1.,2.92/2.16))
		treads.append(Transform3D(frame,point))
		walls.append(Transform3D(Basis.IDENTITY,point))
		var rest=landing(point)
		world.depth.notices.pin("sounding",rest+Vector3(0,1.657,1.352),Vector3.FORWARD)
		var lamp=OmniLight3D.new()
		lamp.position=rest+Vector3(0,2.145,-.871)
		lamp.light_color=Color("ffe7cc")
		lamp.omni_range=4.77; lamp.omni_attenuation=1.165
		lamp.distance_fade_enabled=true; lamp.distance_fade_begin=12.; lamp.distance_fade_length=4.1
		room.add_child(lamp)
		fixtures.append(lamp)
	series("check_sounding",walls)
	series("check_flight",treads)
	var last=L.LIP+L.SHAFT_RUNS*L.INTERVAL
	partition(last+Vector3.UP*1.422,Vector3(.135,2.902,3.1),OXIDE,"")
	var seal=L.LIP+L.INTERVAL
	ends=stock.piece("check_bulkhead_end",room,seal)
	ends.rotation.y=PI*.5
	ends.hide()
	gate=solid(seal+Vector3(.055,1.417,0),Vector3(.305,2.864,3.1),"")
	gate.disabled=true
	leds=diodes(35*L.SHAFT_RUNS,GLOW)
	nosings=diodes(2*L.TREADS,Color("ffc24e"))
	finish()
	room.get_node("Millwork").visibility_range_end=0.

func diodes(total: int,tint: Color) -> MultiMesh:
	var material=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color=tint*1.91
	var host=MultiMeshInstance3D.new()
	host.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	host.material_override=material
	var parts=MultiMesh.new()
	parts.mesh=BoxMesh.new()
	parts.transform_format=MultiMesh.TRANSFORM_3D
	parts.instance_count=total
	parts.visible_instance_count=0
	host.multimesh=parts
	host.layers=1|Walk.view(Walk.STAFF)
	room.add_child(host)
	return parts

func trim(done: bool):
	ends.visible=done
	if gate.disabled==done: gate.disabled=not done

func tick(game):
	var s=game.state
	var book=s.imprints
	var now=s.elapsed
	var dial=book.get("sounding",{})
	var finished=dial.has("restored")
	var cut=now-dial.get("restored",INF)>=CUT
	trim(cut)
	if cut and not dial.has("returned"):
		var folded=L.SHAFT
		folded.size.x-=L.SHAFT_SPAN-.43
		var n=Returns.collect(s,dial,folded,L.LIP+Vector3(.583,.027,0),5,Walk.STAFF)
		if n:
			game.log_event("失物收转","接点闭合时，%d 件失物落在上行转角。"%n)
			game.broadcast("观测梯的失物已退到上面，留置室转角。",4.)
	for id in dial.get("readers",{}).keys():
		if not game.players.has(id): dial.readers.erase(id)
	for p in game.players.values():
		var lane=Walk.lane(s,p)
		if lane!=-1 and lane!=Walk.STAFF: continue
		if not Seam.member(game,p): continue
		if lane<0 and (not L.SHAFT.has_point(Vector2(p.position.x,p.position.z)) or phase(p.position)<ENTRY): continue
		if dial.is_empty():
			dial={"at":now,"readers":{},"deepest":1}
			book["sounding"]=dial
			game.log_event("沉降观测","下面又是 B4。那块铜钉没有挪过，水准数倒又低了两米一。")
		if finished or dial.has("restored"): continue
		Walk.enter(s,p,Walk.STAFF)
		if not dial.readers.has(p.peer_id):
			dial.readers[p.peer_id]={"landings":0,"arm":null,"steps":0}
		p.safe_until=maxf(p.safe_until,now+2.39)
		footfall(game,p,dial.readers[p.peer_id],dial)

static func disarm(record: Dictionary,t: float):
	if record.steps>0: record["slip"]=t
	record.arm=null
	record.steps=0

static func footfall(game,p,record: Dictionary,dial: Dictionary):
	var t=game.state.elapsed
	var u=phase(p.position)
	var i=floori(u)
	var dist=(u-i)*L.SHAFT_SPAN
	var on_apron=dist>=L.RUN-.006
	if on_apron and record.get("last")!=i:
		record.last=i
		record.landings+=1
		record["arrived"]=t
		dial.deepest=maxi(dial.deepest,record.landings)
		if record.landings==3: game.notify_player(p.peer_id,"鞋跟在低处，鞋尖朝上。扶手旁的灯还没有亮。",4.)
	# The contacts measure physical progress, not a key, the frame rate
	# or a countdown. You may pause at any step. You cannot turn around
	# halfway, run up, jump from the landing, or start on the last step.
	var above=p.position.y-Walk.level(Walk.STAFF,p.position)
	var airborne=not p.grounded and (p.velocity.y>.4 or absf(above)>.185)
	if -sin(p.yaw)<.72 or absf(above)>.342 or airborne or p.monitor or p.focus_blocked:
		disarm(record,t)
		return
	if record.arm==i:
		if dist<record.farthest-.15 or dist>record.farthest+1.91:
			disarm(record,t)
			return
		record.farthest=maxf(record.farthest,dist)
		var contact=clampi(floori((dist+.006)*L.TREADS/L.RUN),0,L.TREADS)
		if contact>record.steps:
			record.steps=contact
			record["click"]=t
		if record.steps==L.TREADS and on_apron:
			dial["restored"]=t
			game.log_event("水准闭合","人朝上，走下去。十二盏灯全亮了。铜钉指回第一跑。")
			for visitor in game.players.values():
				if Walk.lane(game.state,visitor)==Walk.STAFF:
					game.notify_player(visitor.peer_id,"十二个接点闭合。沿原路回到留置室。",3.8)
			return
	if on_apron:
		record.arm=i+1; record.farthest=.0
		record.steps=0
	elif record.arm!=i:
		disarm(record,t)

func lettering(offset: int,first:=0):
	var span=Vector2i(offset,first)
	if display_offset==span: return
	display_offset=span
	var n=0
	for i in range(first,first+L.SHAFT_RUNS):
		var center=L.LIP+L.INTERVAL*i+Vector3(-4.35,-RISE+1.496,-1.299)
		var centimeters=1890+210*maxi(1,i+1+offset)
		var digits="%05d"%(centimeters%100000)
		for j in 5:
			if not j and digits[0]=="0": continue
			var bits=BITS[int(digits[j])]
			var x=.172+j*.078+(.029 if j>2 else .0)
			for k in 7:
				if not (bits & (1<<k)): continue
				var p2=OFFSETS[k]
				var dims=Vector3(.048,.01,.004) if k in [0,3,6] else Vector3(.009,.047,.004)
				leds.set_instance_transform(n,Transform3D(Basis.from_scale(dims),center+Vector3(x+p2.x,p2.y,0)))
				n+=1
	leds.visible_instance_count=n

func lights(id,steps: int):
	var n=0
	if id!=null:
		var at=L.LIP+L.INTERVAL*id
		for i in steps:
			for side in [-1,1]:
				var point=at+Vector3(-(i+.424)*.29,-(i+.5)*.175+.011,side*.969)
				nosings.set_instance_transform(n,Transform3D(Basis.from_scale(Vector3(.041,.005,.315)),point))
				n+=1
	nosings.visible_instance_count=n

func display(game):
	if not is_instance_valid(game.local_player): return
	var p=game.local_player
	var s=game.state
	var clock=s.elapsed
	var dial=s.get("imprints",{}).get("sounding",{})
	var age=clock-dial.get("restored",INF)
	var cut=age>=CUT
	trim(cut)
	var extended=Walk.lane(s,p)==Walk.STAFF
	room.visible=extended or (p.position.x< -19.43 and p.position.z< -49.6 and p.position.y< -7.16)
	if not room.visible: return
	var trace=dial.get("readers",{}).get(p.peer_id,{})
	var index=trace.get("last",0)
	var offset=trace.get("landings",0)-index-1 if trace.has("last") else 0
	var first=floori(phase(p.position))-8 if extended else 0
	lettering(0 if cut else offset,first)
	lights(0 if cut else trace.get("arm"),L.TREADS if cut else trace.get("steps",0))
	for i in fixtures.size():
		fixtures[i].light_energy=.0 if extended or (cut and i>0) else 1.93
	var sound=game.world.imprint
	var back=L.LIP+L.INTERVAL+Vector3.UP*1.37
	if age>=.0:
		sound.play(game,dial.restored+.207,"lift_seal",back,-1.)
		sound.play(game,dial.restored+1.084,"door_knock",back,-2.)
		sound.play(game,dial.restored+1.739,"step_wet",back+Vector3.LEFT*1.74,-3.)
	if trace.has("click"): sound.play(game,trace.click,"click",p.position+Vector3.BACK*.627,-14.)
	if trace.has("slip"): sound.play(game,trace.slip,"spindle_return",p.position+Vector3.UP*.67,-8.)
	if not trace.has("last") or age>=.0: return
	var landing=L.LIP+L.INTERVAL*index+Vector3(-4.35,-.61,-1.26)
	sound.play(game,trace.arrived,"case_clasp",landing,-7.)
	# An answer travels up the next flight, one wet step too many.
	for k in 3:
		var position=landing+Vector3(-3.93+.59*k,-3.17+.36*k,1.25)
		sound.play(game,trace.arrived+.459+.312*k,"step_wet",position,-9.+k*1.3)
