extends RefCounted
## The benchmark moves down even when the visitor climbs. Twelve physical
## tread contacts read a complete backward descent, not a key or a timer.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const Walk=preload("res://scripts/campaign/safe07_walk.gd")
const Returns=preload("res://scripts/campaign/safe07_lost_property.gd")
const Seam=preload("res://scripts/campaign/safe07_seam.gd")
const ENTRY=.64
const VISIBLE=17
const CUT=.411
const GLOW=Color("ff7d36")
const BITS=[63,6,91,79,102,109,125,7,127,111]
const OFFSETS=[Vector2(0,.056),Vector2(.027,.028),Vector2(.027,-.028),Vector2(0,-.056),Vector2(-.027,-.028),Vector2(-.027,.028),Vector2(0,0)]
var room: Node3D
var leds: MultiMesh
var nosings: MultiMesh
var display_offset=Vector2i(-9999,0)

static func phase(at: Vector3) -> float:
	return Walk.phase(Walk.STAFF,at)

static func reading(book: Dictionary,p) -> Array:
	var row=book.sounding.readers.get(p.peer_id,{})
	var meters=(189+21*row.get("landings",1))*.1
	var status="沉降观测   −%.2f m"%meters
	if row.get("arm")!=null: status="扶手接点   %02d  /  12"%row.steps
	return ["B4  /  水准复测",status]

func install(map: Node3D,world):
	room=Node3D.new()
	room.name="RepeatingStaff"
	map.add_child(room)
	for i in range(-1,2):
		world.depth.notices.pin("sounding",L.LIP+L.INTERVAL*i+Vector3(1.37,1.657-L.HALF,-4.852),Vector3.LEFT)
	leds=diodes(35*VISIBLE,GLOW,Walk.view(Walk.STAFF))
	nosings=diodes(2*L.TREADS,Color("ffc24e"),1|Walk.view(Walk.STAFF))

func diodes(total: int,tint: Color,layers: int) -> MultiMesh:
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
	host.layers=layers
	room.add_child(host)
	return parts

func tick(game):
	var s=game.state
	var book=s.imprints
	var now=s.elapsed
	var dial=book.get("sounding",{})
	var finished=dial.has("restored")
	var cut=now-dial.get("restored",INF)>=CUT
	if cut and not dial.has("returned"):
		var n=Returns.collect(s,dial,Rect2(),L.LIP+Vector3(-1.19,.027,1.331),5,Walk.STAFF)
		if n:
			game.log_event("失物收转","接点闭合时，%d 件失物落在上行转角。"%n)
			game.broadcast("观测梯的失物已退到上面，留置室转角。",4.)
	for id in dial.get("readers",{}).keys():
		if not game.players.has(id): dial.readers.erase(id)
	for p in game.players.values():
		var lane=Walk.lane(s,p)
		if lane!=-1 and lane!=Walk.STAFF: continue
		if not Seam.member(game,p): continue
		if lane<0:
			if not s.get("section_file",{}).has("opened") or p.position.y>L.LIP.y-.5: continue
			if not L.SHAFT.has_point(Vector2(p.position.x,p.position.z)) or phase(p.position)<ENTRY: continue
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
	var yaw=p.yaw if p.local else p.target_yaw
	if -cos(yaw)<.72 or absf(above)>.342 or airborne or p.monitor or p.focus_blocked:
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
	var axes=Basis(Vector3.UP,PI*.5)
	for i in range(first,first+VISIBLE):
		var center=L.LIP+L.INTERVAL*i+Vector3(-1.349,-L.HALF+1.496,-4.852)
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
				leds.set_instance_transform(n,Transform3D(axes*Basis.from_scale(dims),center+axes*Vector3(x+p2.x,p2.y,0)))
				n+=1
	leds.visible_instance_count=n

func lights(id,steps: int):
	var n=0
	if id!=null:
		var at=L.LIP+L.INTERVAL*id
		for i in steps:
			for side in [-1,1]:
				var point=at+Vector3(side*.98,-(i+.5)*.175+.025,-(i+.5)*.29)
				nosings.set_instance_transform(n,Transform3D(Basis.from_scale(Vector3(.31,.006,.041)),point))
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
	var extended=Walk.lane(s,p)==Walk.STAFF
	room.visible=extended or (cut and p.position.distance_squared_to(L.LIP)<12.*12.)
	if not room.visible: return
	var trace=dial.get("readers",{}).get(p.peer_id,{})
	var index=trace.get("last",0)
	var offset=trace.get("landings",0)-index-1 if trace.has("last") else 0
	if extended:
		lettering(0 if cut else offset,floori(phase(p.position))-8)
		lights(floori(phase(p.position)) if cut else trace.get("arm"),L.TREADS if cut else trace.get("steps",0))
	else:
		lights(0,L.TREADS)
	var sound=game.world.imprint
	var back=L.LIP+L.INTERVAL+Vector3.UP*1.37
	if age>=.0:
		sound.play(game,dial.restored+.207,"lift_seal",back,-1.)
		sound.play(game,dial.restored+1.084,"door_knock",back,-2.)
		sound.play(game,dial.restored+1.739,"step_wet",back+Vector3.LEFT*1.74,-3.)
	if trace.has("click"): sound.play(game,trace.click,"click",p.position+Vector3.BACK*.627,-14.)
	if trace.has("slip"): sound.play(game,trace.slip,"spindle_return",p.position+Vector3.UP*.67,-8.)
	if not trace.has("last") or age>=.0: return
	var landing=L.LIP+L.INTERVAL*index+Vector3(-1.32,-.604,-4.852)
	sound.play(game,trace.arrived,"case_clasp",landing,-7.)
	# An answer travels up the next flight, one wet step too many.
	for k in 3:
		var position=landing+Vector3(1.379,-3.17+.36*k,-4.76+.59*k)
		sound.play(game,trace.arrived+.459+.312*k,"step_wet",position,-9.+k*1.3)
