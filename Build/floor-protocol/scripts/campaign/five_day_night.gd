extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const BINDINGS={"chicken":"five_night_chicken","contaminated_bin":"five_night_bin","bedroom_window":"five_night_window"}
const UNWRAPPED_TITLE="地面污染物 · 包裹并移走"
const LEAVES={"back_door":"garden_door_left","garage_inner":"hall_door","garage_shutter":"garage_front"}
const Motion=preload("res://scripts/campaign/five_day_chicken_motion.gd")
const Fracture=preload("res://scripts/campaign/patio_fracture.gd")
const WALK_SPEED=.38
const SILL_STRIDE=.2
const SILL_TIME=.38
var START:
	get: return Space.point(c,"A02",Vector3(-14.35,.2,-25.65))
var END: Vector3
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var props: Node3D
var chicken: CharacterBody3D
var bird: Node3D
const Cover=preload("res://scripts/campaign/quarantine_bundle.gd")
var package: Node3D
var cinch=0.
var wrap_seconds=0.
var receiver
var lifting=false
var fracture
var board_grip: Node3D
var seated=-1.
var cues=preload("res://scripts/campaign/garage_cues.gd").new()
var original: MeshInstance3D
var original_layer=1
var original_visibility=true
var pane: MeshInstance3D
var glass_root: Node3D
var glass_body: StaticBody3D
var boards: Node3D
var face: Node3D
var face_height=0.0
var saved_cameras={}
var skip_camera=false
var skip_hold
var heard=0
var trace: Node3D
var heard_face=false
var mist: MeshInstance3D
var street_glow: SpotLight3D
var west
var threshold: SpotLight3D
var beam_time={}

var blood: Node3D
var feathers: Node3D

func setup(world):
	w=world; c=w.c; props=Node3D.new(); props.name="ThirdNight"; w.root.add_child(props)
	# Use the service side of the real dispenser, not the door mat.
	var tap=c.targets.water_HouseA_0
	END=props.to_local(tap.get_parent().to_global(tap.get_meta("approach")))
	w.anchor("five_night_chicken",UNWRAPPED_TITLE,END+Vector3.UP*.24,END+Vector3.BACK*.82)
	c.targets.five_night_chicken.collision_layer=0
	receiver=preload("res://scripts/campaign/yard_receiver.gd").new()
	receiver.fit(w)
	w.anchor("five_night_window","卧室西窗 · 气声",Space.point(c,"A02",Vector3(-18.5,5.4,-25.25)),Space.point(c,"A02",Vector3(-17.6,3.85,-25.25)))
	chicken=CharacterBody3D.new(); chicken.name="ChickenBody"; chicken.collision_layer=0; chicken.collision_mask=1; chicken.floor_snap_length=.25; props.add_child(chicken)
	var shape=CollisionShape3D.new(); shape.shape=CapsuleShape3D.new(); shape.shape.radius=.18; shape.shape.height=.59; shape.position.y=.297; chicken.add_child(shape)
	bird=w.Assets.instantiate("blood_chicken_animation"); chicken.add_child(bird)
	blood=preload("res://scripts/campaign/flight_feathers.gd").transfer(); props.add_child(blood)
	feathers=preload("res://scripts/campaign/flight_feathers.gd").new().scatter(); props.add_child(feathers)
	bird.position.y=shape.position.y-shape.shape.height*.5
	package=Cover.new().assemble()
	package.add_to_group("travelling_prop")
	props.add_child(package); package.hide()
	var lib=preload("res://scripts/asset_library.gd").new()
	build_glass(lib)
	face=load("res://scripts/staff_avatar.gd").new(); props.add_child(face); face.build(false,3,"cast/psx/Character_07"); face.scale=Vector3(7,5.5,6); face.rotation.y=PI/2; face.set_process(false); face.animation.stop()
	# Keep the evaluated height for scene diagnostics; the imported bind
	# AABB is sideways. WestWindow places the actual nose at the pane.
	var fb=preload("res://scripts/cast.gd").posed_bounds(face.model,face); face_height=(fb.end.y-.13)*5.5
	beam_time.clear()
	# Cold reflected light under the open garage shutter stays on the
	# threshold even with the torch switched off. It cannot follow the bird.
	threshold=SpotLight3D.new(); props.add_child(threshold)
	threshold.position=START+Vector3(-.63,.81,-.66)
	threshold.look_at(props.to_global(START.lerp(END,.58)+Vector3.UP*.14))
	threshold.spot_range=3.55; threshold.spot_angle=23.
	threshold.spot_angle_attenuation=1.
	threshold.light_color=Color("cadffc"); threshold.light_energy=.87
	threshold.hide()
	var glass=c.map.get_node("Buildings/A02/Glass_003")
	west=preload("res://scripts/campaign/west_window.gd").new()
	west.attach(face,props.global_transform.affine_inverse()*glass.global_transform*glass.mesh.get_aabb())
	mist=west.mist; trace=west.trace; street_glow=west.street
	heard=int(c.public.five_day.get("world",{}).get("night",{}).get("sound",0))
	heard_face=bool(c.public.five_day.get("world",{}).get("night",{}).get("face_started",false))
	cues.reset(c.public.five_day)
	if DisplayServer.get_name()!="headless": c.game.sound.samples["five_reverse_breath"]=load("res://assets/five-day/reversed_breath.wav")

func build_glass(lib):
	var pivot=c.door_pivot("garden_door_left"); original=pivot.get_node("garden_gate"); original_visibility=original.visible
	var old_body=original.get_node("AssetCollision"); original_layer=old_body.collision_layer; old_body.collision_layer=0; original.hide()
	glass_root=Node3D.new(); glass_root.name="NightPaneAndFrame"; pivot.add_child(glass_root); glass_root.transform=original.transform
	var source: ArrayMesh=original.get_meta("home_portal_source",original.mesh)
	for part in [0,1]:
		var node=MeshInstance3D.new(); node.name="PatioFrame" if part==0 else "PatioPane"
		node.mesh=ArrayMesh.new(); node.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source.surface_get_arrays(part)); node.material_override=original.get_active_material(part); glass_root.add_child(node); node.create_trimesh_collision()
		node.get_child(0).set_meta("campaign_target","garden_door_left")
		if part==1: pane=node; glass_body=node.get_child(0)
		preload("res://scripts/campaign/home_patio_receivers.gd").split(node,c.map.get_node("Buildings/HouseA"),c.home_lighting.LAYER)
	boards=Node3D.new(); glass_root.add_child(boards); seated=-1.
	var bounds=pane.mesh.get_aabb()
	# Build original indexed timber in map coordinates; board pivots follow the
	# sliding leaf so repairing glass cannot detach the patch from its door.
	var global_box=c.map.global_transform.affine_inverse()*pane.global_transform*bounds
	var spacing=global_box.size.y/7.
	for i in 7:
		var holder=Node3D.new(); boards.add_child(holder)
		holder.global_position=c.ORIGIN+Vector3(global_box.get_center().x,global_box.position.y+(.5+i)*spacing,global_box.get_center().z+.07)
		holder.global_basis=Basis.IDENTITY
		holder.set_meta("seat",holder.transform)
		var plank=w.Assets.instantiate("window_board"); holder.add_child(plank); var pb=lib.bounds(plank)
		plank.scale=Vector3((global_box.size.x+.12)/pb.size.x,.93*spacing/pb.size.y,.07/pb.size.z); plank.position=-pb.get_center()*plank.scale
		var body=StaticBody3D.new(); holder.add_child(body); var collider=CollisionShape3D.new(); collider.shape=BoxShape3D.new(); collider.shape.size=Vector3(global_box.size.x+.12,.93*spacing,.07); body.add_child(collider); body.set_meta("campaign_target","garden_door_left")
	for mesh in boards.find_children("*","MeshInstance3D",true,false): c.home_lighting.prepare_receiver(mesh,{})
	var floor_mesh=c.map.get_node("Buildings/A02/Floor_01")
	var floor_box=c.map.global_transform.affine_inverse()*floor_mesh.global_transform*floor_mesh.mesh.get_aabb()
	fracture=Fracture.new()
	fracture.fit(props,glass_root,global_box,floor_box.end.y)

func progress(key: String) -> float:
	var f=c.public.five_day
	if f.event!="D3-06" or not f.holds.has(key): return 0.
	return clampf(float(f.holds[key].progress)/float(w.Rules.find_task(c.public,key).seconds),0.,1.)

func seat_boards(amount: float):
	if amount==seated: return
	seated=amount
	boards.visible=amount>0.
	board_grip=null
	for i in boards.get_child_count():
		var holder=boards.get_child(i)
		var seat: Transform3D=holder.get_meta("seat")
		var u=clampf(amount*7.-i,0.,1.)
		holder.visible=u>0.
		holder.get_child(1).collision_layer=1 if u>=1. else 0
		if u<=0.: continue
		var drift=1.-smoothstep(.06,.92,u)
		holder.transform=seat*Transform3D(Basis(Vector3.BACK,.12*drift),Vector3(0,-.13,.26)*drift)
		if u<1.: board_grip=holder

func work_grip(task: String) -> Node3D:
	if task=="glass": return board_grip
	if task=="bolt":
		var handle=w.reinforcement.hardware.inner[0].get_node("ReleaseHandle")
		if handle.is_visible_in_tree(): return handle
	return null

func restore():
	if west:
		west.clear()
		west=null
	clear_contacts()
	cinch=0.; wrap_seconds=0.
	if receiver: receiver.restore()
	ground=Vector3.INF; receiver=null; lifting=false; fracture=null; board_grip=null
	if c:
		for p in c.game.players.values(): release_camera(p)
	if is_instance_valid(original): original.visible=original_visibility; original.get_node("AssetCollision").collision_layer=original_layer
	if is_instance_valid(glass_root): glass_root.queue_free()
	props=null; glass_root=null; pane=null; original=null; saved_cameras={}; skip_camera=false; heard_face=false

func initialize(event: String):
	if event!="D3-06": return
	var f=c.model.data.five_day
	if not f.has("doors"):
		f.doors={}
		for key in ["front","back","shutter","inner"]: f.doors[key]={"reinforced":true,"damage":"none"}
	f.world["night"]={"age":0.0,"sound":0,"broken":false,"started":false,"scene":0.0,"scene_observer":0,"fallen":false,"chicken":[START.x,START.y,START.z],"wrapped":false,"carrier":0,"parcel":[END.x,END.y,END.z],"disposed":false,"lid":0.0,"shutter_manual":false,"shutter_fixed":false,"glass_fixed":false,"bolt_fixed":false,"resting":false,"wake_at":0.0,"face_started":false,"face_time":0.0,"face_finished":false,"trace":false}
	skip_camera=false
	for key in f.world.actors:
		if str(key).begins_with("camp_pursuer_"): f.world.actors[key].phase="dispersing"; f.world.actors[key]["disperse_leg"]=0
	w.set_door("hall_door",false); w.set_door("garden_door_left",false); w.set_door("garage_front",false)

func sleep_scene(id: int,event: String=""):
	var previous=c.model.data.get("sleep_scene",{})
	c.model.data["sleep_scene"]={"serial":float(c.model.data.total_time),"started":float(c.model.data.total_time),"duration":7.2,"nightmare":false,"station":"bed","owner":id}
	if not event.is_empty():
		c.model.data.sleep_scene["beds"]=c.furniture.hand_over(event)
	elif c.model.data.five_day.event=="D4-03":
		# The intruder's nightmare continues the same sleep, in the same
		# pillow lanes. Do not make the party climb into bed a second time.
		c.model.data.sleep_scene["beds"]=previous.get("beds",{})

func safe_group() -> bool:
	for p in c.game.players.values():
		var at=Space.legacy(c,"A02",p.global_position-c.ORIGIN)
		if p.downed or p.hidden or p.traversing or at.x< -12.7 or at.x> -7.2 or at.z< -29 or at.z> -22 or at.y>1.8: return false
	return not c.game.players.is_empty()

func shutter_target() -> float:
	if not w or not w.enabled(): return -1.0
	var f=c.public.five_day; var s=f.get("world",{}).get("night",{})
	if str(f.get("event",""))!="D3-06" or not s.get("broken",false) or s.get("shutter_fixed",false) or s.get("shutter_manual",false): return -1.0
	return .45

# No opening hint or host-side opening during the impact. A closed
# inner leaf in an older checkpoint must still be openable.
func crossing(view: Dictionary,key: String) -> bool:
	if view.five_day.event!="D3-06": return false
	var s=view.five_day.get("world",{}).get("night",{})
	var opened=view.flags.get(key+"_open",false)
	if key=="garden_door_left" and not opened:
		return not s.get("broken",false) or s.get("release_pending",false)
	return key=="hall_door" and opened and s.get("started",false) and not s.get("fallen",false)

func door_intercept(id: int,key: String) -> bool:
	if c.model.data.five_day.event!="D3-06": return false
	if crossing(c.model.data,key): return true
	var s=c.model.data.five_day.world.get("night",{})
	if key=="garage_front" and s.get("broken",false):
		s["shutter_manual"]=true
		s["shutter_actor"]=id
	return false

func approach_glass(f: Dictionary,s: Dictionary):
	if not s.broken:
		if float(s.age)>7.3 and int(s.sound)<1: s.sound=1
		if float(s.age)>8.1 and int(s.sound)<2: s.sound=2
		for id in c.game.players:
			var p=c.game.players[id]
			# No fixed wait or gaze test. An upstairs sleeper or someone
			# behind the wall cannot spend the impact before it is seen.
			if absf(props.to_local(p.global_position).y-END.y)>.95 or p.downed or p.hidden or p.traversing: continue
			if not c.Reach.accessible(p,c.targets.garden_door_left,3.1): continue
			s.broken=true; s.sound=3; s["break_at"]=float(s.age)
			s["release_pending"]=true
			f.doors.back.damage="glass"; f.doors.shutter.damage="release"
			w.set_door("garage_front",true)
			break
	if not s.broken: return
	if s.get("release_pending",false) and float(s.age)-float(s.break_at)>=.53:
		s.release_pending=false
		w.set_door("garden_door_left",true)
	if f.done.has("breach") or float(s.age)-float(s.get("break_at",-1))<Fracture.SNAP: return
	for id in c.game.players:
		var who=w.station_context(id,"back_door",3.5)
		if not who.is_empty():
			w.finish_task("D3-06","breach",who)
			return

func catch_shutter(s: Dictionary):
	# Credit the actual end stop even if E closed it on the way to the bins.
	if not s.disposed or s.shutter_fixed or not s.get("shutter_manual",false): return
	if not w.interaction.closed("garage_front") or c.game.players.is_empty(): return
	var id=int(s.get("shutter_actor",0))
	if not c.game.players.has(id): id=int(c.game.players.keys()[0])
	w.finish_task("D3-06","shutter",{"id":id,"online":c.game.players.keys(),"station":"garage_shutter","token":c.member_tokens.get(id,"")})

func observe_inner():
	var f=c.model.data.five_day; var s=f.world.night
	if s.started or s.get("release_pending",false) or not f.done.has("breach") or not safe_group(): return
	var target=w.station_target("garage_inner")
	for id in c.game.players:
		if not w.interaction.looking(c.game.players[id],target): continue
		s.started=true; s.scene=0.0; s["scene_observer"]=int(id)
		f.doors.inner.damage="bolt"; w.set_door("hall_door",true)
		s.sound=4
		return

func finish_chicken():
	var f=c.model.data.five_day; var s=f.world.night
	if f.done.has("chicken") or not settled(s) or not safe_group(): return
	var id=int(s.get("scene_observer",0))
	if not c.game.players.has(id): id=int(c.game.players.keys()[0])
	w.finish_task("D3-06","chicken",{"id":id,"online":c.game.players.keys(),"station":"garage_inner","all_here":true,"token":c.member_tokens.get(id,"")})

func settled(s: Dictionary) -> bool:
	return s.started and s.fallen and float(s.scene)>=3. and float(s.scene)-float(s.get("fell_at",0.))>=Motion.FALL

func guard(event: String,task: String,who: Dictionary) -> String:
	if event!="D3-06": return ""
	var s=c.model.data.five_day.world.night
	if task=="breach" and not s.broken: return "刚躺下，先听听屋外的动静。"
	if task=="chicken" and (not safe_group() or not settled(s)): return "先都回到客厅，看看车库里有什么。"
	if task=="wrap" and not settled(s): return "等它倒下再靠近。"
	if task=="dispose" and (not s.wrapped or int(s.carrier)!=int(who.id)): return "需要实际把污染包裹抱到家门口的垃圾桶，掉落后可接手。"
	if task=="dispose" and float(s.lid)<.98: return "抬起桶盖，把包裹放进垃圾桶。"
	if task=="shutter" and not w.interaction.closed("garage_front"): return "等卷帘门降到底。"
	if task=="glass" and not w.interaction.closed("garden_door_left"): return "先让后门合实，再将应急板固定在玻璃缺口上。"
	if task=="bolt" and not w.interaction.closed("hall_door"): return "先关闭车库内门，再安装替换插销。"
	if task=="rest" and not c.game.players.values().all(func(p): return p.global_position.y>c.ORIGIN.y+3.3 and c.residential_space.inside_home(c,p.global_position)): return "请让全队回楼上卧室休息。"
	if task=="face" and not s.face_finished: return "窗沿下方有东西正在升起……"
	return ""

static func at_window(view: Dictionary) -> bool:
	var f=view.get("five_day",{})
	return f.get("event","")=="D3-06" and f.get("world",{}).get("night",{}).get("face_started",false) and not f.done.has("face")

func watch_window(delta: float,s: Dictionary):
	if not s.resting or s.face_started or float(c.model.data.total_time)<float(s.wake_at): return
	var target=c.targets.five_night_window
	# Looking with the lamp is the action. Don't use a camera frustum or a
	# client's elapsed time: the host checks reach, gaze, light and focus.
	var current={}
	for p in c.game.players.values():
		if not p.effective_flashlight() or not w.interaction.looking(p,target,false,null,c.Reach.LOOK_RANGE): continue
		if not preload("res://scripts/campaign/physical_items.gd").aimed(p,target,c.Reach.LOOK_RANGE): continue
		var who=w.station_context(p.peer_id,"bedroom_window",c.Reach.LOOK_RANGE)
		if who.is_empty(): continue
		var token=str(who.token)
		current[token]=float(beam_time.get(token,0))+minf(delta,.1)
		if current[token]>=.36:
			begin_face(who); break
	beam_time=current

func begin_face(who: Dictionary):
	var s=c.model.data.five_day.world.night
	if float(c.model.data.total_time)<float(s.wake_at): c.send_message(int(who.id),"先躺下休息，枕边的气声稍后将你惊醒。"); return
	if not s.face_started: s.face_started=true; s.face_time=0.0; s["observer"]=int(who.id); w.commit()

func effect(event: String,task: String,who: Dictionary):
	if event=="D3-05" and task=="rest": sleep_scene(int(who.id),event); return
	if event!="D3-06": return
	var s=c.model.data.five_day.world.night
	match task:
		"wrap": s.wrapped=true; s.carrier=int(who.id)
		"dispose": s.disposed=true; s.carrier=0; s.lid=1.0
		"shutter": s.shutter_fixed=true
		"glass": s.glass_fixed=true
		"bolt": s.bolt_fixed=true
		"rest": s.resting=true; s.wake_at=float(c.model.data.total_time)+7.2; sleep_scene(int(who.id),event)
		"face": s.trace=true

func inputs(_delta: float,held: Dictionary):
	if c.model.data.five_day.event!="D3-06": return
	var s=c.model.data.five_day.world.night
	lifting=false
	for id in held.keys():
		var who=held[id]
		match str(who.task):
			"dispose":
				# A dropped parcel cannot keep filling its previous carrier's
				# hold through the shared Rules tick. The real lid stays put.
				if int(s.carrier)!=int(who.id): held.erase(id); continue
				var chosen=receiver.choose(c,c.game.players[id])
				if chosen<0: held.erase(id); continue
				if int(s.get("bin",0))!=chosen: s.lid=0.
				s["bin"]=chosen
				lifting=true
			"glass","bolt":
				if not guard("D3-06",who.task,who).is_empty(): held.erase(id)

func tick(delta: float):
	var f=c.model.data.five_day; var s=f.world.get("night",{})
	if f.event!="D3-06" or s.is_empty(): return
	s.age=float(s.age)+delta
	approach_glass(f,s)
	catch_shutter(s)
	observe_inner()
	if s.started: s.scene=float(s.scene)+delta
	if s.started and not s.fallen and absf(c.door_pivot("hall_door").rotation.y)>1.5:
		# Physics may run several times before the next presentation pass.
		chicken.position=Vector3(s.chicken[0],s.chicken[1],s.chicken[2])
		var direction=END-chicken.position; direction.y=0
		var speed=WALK_SPEED*(.88+.12*cos(float(s.scene)*4.2))
		chicken.velocity=direction.normalized()*minf(speed,direction.length()/maxf(.001,delta))+Vector3.DOWN*(.5 if chicken.is_on_floor() else 6)
		step_threshold(delta,s); chicken.move_and_slide()
		if s.has("sill_at") and float(s.scene)-float(s.sill_at)>=SILL_TIME:
			s.erase("sill_at"); s.erase("rise")
		s.chicken=[chicken.position.x,chicken.position.y,chicken.position.z]
		if direction.length()<.045 and chicken.is_on_floor() and absf(chicken.position.y-END.y)<.18:
			s.fallen=true; s["fell_at"]=float(s.scene)
	finish_chicken()
	var carrier=c.game.players.get(int(s.carrier))
	if int(s.carrier)>0 and (not is_instance_valid(carrier) or carrier.downed):
		drop(s,carrier)
	if s.wrapped and not s.disposed and not int(s.carrier): settle(s)
	if is_instance_valid(carrier) and int(s.carrier)>0:
		var at=w.root.to_local(cradle(carrier).origin); s.parcel=[at.x,at.y,at.z]
	if s.disposed: s.lid=maxf(0,float(s.lid)-delta)
	else: s.lid=move_toward(float(s.lid),1. if lifting and int(s.carrier)>0 else 0.,delta*1.5)
	lifting=false
	watch_window(delta,s)
	if s.face_started and not s.face_finished:
		s.face_time=float(s.face_time)+delta
		if float(s.face_time)>=4.0:
			s.face_finished=true
			var id=int(s.observer)
			if not c.game.players.has(id): id=c.game.players.keys()[0] if not c.game.players.is_empty() else 0
			if id>0: w.finish_task("D3-06","face",{"id":id,"online":c.game.players.keys(),"station":"bedroom_window","all_here":true})

func carrying(id: int) -> bool:
	return w and w.enabled() and int(c.public.five_day.get("world",{}).get("night",{}).get("carrier",0))==id

static func door_view(view: Dictionary) -> bool:
	var f=view.get("five_day",{})
	if f.get("event","")!="D3-06": return false
	var s=f.get("world",{}).get("night",{})
	return s.get("started",false) and float(s.get("scene",4))<3

static func quiet_hud(view: Dictionary) -> bool:
	return door_view(view) or at_window(view)

func protected_scene() -> bool:
	return w and w.enabled() and door_view(c.model.data if c.game.authority else c.public)

func view_input(event: InputEvent) -> bool:
	if not is_instance_valid(skip_hold) or saved_cameras.is_empty(): return false
	return skip_hold.handle(event)

func skip_view():
	if c.paused or c.failure or c.game.ui_block or not door_view(c.public): return
	skip_camera=true
	for p in c.game.players.values(): release_camera(p)

func step_threshold(delta: float,s: Dictionary):
	if not chicken.is_on_floor(): return
	var motion=Vector3(chicken.velocity.x,0,chicken.velocity.z)*delta
	if motion.length()<.001 or not chicken.test_move(chicken.global_transform,motion): return
	var raised=chicken.global_transform
	if chicken.test_move(raised,Vector3.UP*.48): return
	raised.origin.y+=.48; motion=motion.normalized()*SILL_STRIDE
	if chicken.test_move(raised,motion): return
	raised.origin+=motion; var hit=KinematicCollision3D.new()
	if not chicken.test_move(raised,Vector3.DOWN*.53,hit) or hit.get_normal().y<.99: return
	var rise=.48+hit.get_travel().y
	if rise>.005 and rise<=.48:
		s["sill_at"]=float(s.scene); s["rise"]=rise
		chicken.global_position=raised.origin+hit.get_travel()+Vector3.UP*.002

func cargo(id: int,action: String):
	var s=c.model.data.five_day.world.get("night",{}); var p=c.game.players.get(id)
	if s.is_empty() or not is_instance_valid(p) or s.disposed or p.downed or p.hidden or p.traversing: return
	if action=="drop" and int(s.carrier)==id:
		drop(s,p)
	elif action=="pickup" and s.wrapped and int(s.carrier)==0 and c.Reach.accessible(p,c.targets.five_night_chicken):
		s.carrier=id
		# Pickup transfers the one physical parcel, including any partially
		# opened-bin work. Otherwise two residents can mutually block each
		# other: the holder cannot claim the old hold, and its old owner no
		# longer holds the parcel. No stock or packaging is created here.
		var hold=c.model.data.five_day.holds.get("dispose",{})
		if not hold.is_empty():
			var previous=int(hold.get("actor",0)); hold.actor=id
			w.inputs.erase(previous)
	w.commit()

func door_playback_seconds() -> float:
	# Read the live shot, not the initial snapshot or wall time multiplied
	# by the requested speed. A slow frame may advance fewer fixed ticks.
	var view=c.model.data if c.game.authority else c.public
	return float(view.get("five_day",{}).get("world",{}).get("night",{}).get("scene",0.))

func pose(p) -> bool:
	if not w or not w.enabled(): release_camera(p); return false
	var s=c.public.five_day.get("world",{}).get("night",{})
	if not s.get("started",false) or float(s.get("scene",4))>=3: release_camera(p); return false
	if p.local and not skip_camera and not saved_cameras.has(p.peer_id):
		saved_cameras[p.peer_id]=[p.camera.transform,p.lamp.transform]
		skip_hold=preload("res://scripts/media_skip.gd").mount(c.notice.get_parent(),c.game,skip_view)
		if Engine.time_scale!=1.: skip_hold.playback_seconds=door_playback_seconds
		c.panel.visibility_changed.connect(skip_hold.reset)
	p.velocity=Vector3.ZERO; p.avatar.moving=false; p.avatar.locomotion="idle"
	if p.local:
		# The short door view must retain the player's actual switched-on torch.
		# Concealing the held arms previously also blacked out the moving bird.
		p.arm_motion.conceal(); p.lamp.visible=p.effective_flashlight()
		if not skip_camera:
			# Let the existing beam find the movement below the broken catch.
			# Its power stays under player control; release both poses together.
			var t=smoothstep(.28,2.26,float(s.scene))
			var catch_at=props.to_global(START.lerp(END,.5)+Vector3.UP*.61)
			var crossing=chicken.global_position+Vector3.UP*.41
			var turn=catch_at.lerp(crossing,.34+t*.5)
			if turn.distance_squared_to(p.camera.global_position)>.09: p.camera.look_at(turn)
			if p.lamp.visible and crossing.distance_squared_to(p.lamp.global_position)>.09:
				p.lamp.look_at(crossing)
		else: p.camera.rotation=Vector3(p.pitch,p.yaw-p.rotation.y,0)
	return true

func release_camera(p):
	if saved_cameras.has(p.peer_id):
		if is_instance_valid(skip_hold):
			skip_hold.hide()
			skip_hold.queue_free()
			skip_hold=null
		p.camera.transform=saved_cameras[p.peer_id][0]
		p.lamp.transform=saved_cameras[p.peer_id][1]
		saved_cameras.erase(p.peer_id)

func visuals():
	if not is_instance_valid(props): return
	var s=c.public.five_day.get("world",{}).get("night",{}); var present=not s.is_empty()
	# The third-night observation shares this real pane with day-four boarding.
	# Keep its marks/glass/collisions, but retire the completed event's aim area.
	c.targets.five_night_window.collision_layer=4 if c.public.five_day.event=="D3-06" else 0
	props.visible=present
	var broken=s.get("broken",false)
	var age=float(s.get("age",0))-float(s.get("break_at",-2))
	var patched=s.get("glass_fixed",false)
	pane.visible=not broken or age<Fracture.SNAP
	glass_body.collision_layer=1 if pane.visible else 0
	fracture.present(broken,patched,broken and heard<3,age)
	seat_boards(1. if patched else progress("glass"))
	west.present(s,c.game.players)
	if not present: c.targets.five_night_chicken.collision_layer=0; return
	threshold.visible=s.broken and not s.shutter_fixed
	chicken.position=Vector3(s.chicken[0],s.chicken[1],s.chicken[2])
	# Project actual motion along the route, so stopped feet stay silent.
	var path=END-START; path.y=0.
	var along=path.normalized()
	chicken.rotation.y=atan2(-along.x,-along.z)
	# Physics clears the step in one sweep. Carry the breast over it on
	# the scene clock; the feet and their sounds use this same distance.
	var climb=clampf((float(s.scene)-float(s.get("sill_at",-1.)))/SILL_TIME,0.,1.)
	bird.position.z=SILL_STRIDE*(1.-smoothstep(.12,1.,climb))
	bird.position.y=.002-float(s.get("rise",0.))*(1.-smoothstep(0.,.75,climb))
	var spot=chicken.position+Vector3.UP*bird.position.y
	var work=c.public.five_day.holds.get("wrap",{})
	if settled(s) and not s.wrapped and not work.is_empty():
		if wrap_seconds<=0.: wrap_seconds=float(w.Rules.find_task(c.public,"wrap").seconds)
		cinch=clampf(float(work.progress)/wrap_seconds,0.,1.)
	else: cinch=0.
	var gathering=smoothstep(.272,.607,cinch)
	bird.visible=s.started and not s.wrapped and cinch<.651
	var travel=maxf(0.,(chicken.position-START).dot(along)-bird.position.z)
	if bird.visible:
		bird.present(float(s.scene),bool(s.fallen),travel,float(s.get("fell_at",-1.)))
		bird.scale=Vector3.ONE.lerp(Vector3(.51,.49,.34),gathering)
		bird.position.x=-.205*gathering
	var folded=settled(s)
	var fold=spot+chicken.basis*Vector3(-.382,.006,0)
	blood.position=fold; blood.visible=folded and not s.disposed and cinch<.05
	feathers.position=fold; feathers.visible=folded and not s.disposed
	if cinch>0.:
		package.visible=true
		package.transform=Transform3D(chicken.basis,fold)
		Cover.cinch_at(package,cinch)
	else:
		if package.get_node("FoldedShroud").material_override: Cover.cinch_at(package,1.)
		bind_bundle(s)
	receiver.follow(c,s,package)
	var target=c.targets.five_night_chicken
	target.position=(package.position if s.wrapped else fold)+Vector3.UP*.107
	# The bird always lies in the same place. A released bundle can be
	# beside a wall, where its original east-side approach would be inside it.
	var approach=target.position if s.wrapped else target.position+Vector3(.62,0,.53)
	var title="封好的污染包裹" if s.wrapped else UNWRAPPED_TITLE
	if target.get_meta("title")!=title: target.set_meta("title",title)
	# The aim surface is above the bird; walking guidance belongs at its feet.
	# Raising the approach with the target made a valid floor arrival fail.
	approach.y=package.position.y if s.wrapped else chicken.position.y
	target.set_meta("approach",approach)
	# A carried package has no pickup interaction until it is set down.
	# Otherwise its area sits in front of the camera and steals the bin's ray.
	# The visible parcel and physical world stay intact, matching D1 cargo.
	target.collision_layer=4 if folded and not s.disposed and int(s.carrier)==0 else 0
	cues.present(self,s,travel)
	heard=int(s.sound)
	if s.face_started and not heard_face:
		heard_face=true; c.game.sound.spatial("five_reverse_breath",c.ORIGIN+Space.point(c,"A02",Vector3(-18.9,5.4,-25.25)),-25)
	for p in c.game.players.values():
		if float(s.scene)>=3: release_camera(p)

func dialogue(task: String) -> String:
	match task:
		"breach": return "玻璃从锁扣旁边碎了。门框没动。车库那头……卷帘门怎么升起来了？"
		"chicken": return "它一路走到了饮水机前。可它进门的时候就没有头。"
		"wrap": return "用车库应急包装布包好污染物。抱到家门口，放进任一垃圾桶。抱着时按 G 放下，队友可按 E 接手。"
		"dispose": return "包裹掉进桶底了。回去把门关好。"
		"shutter": return "卷帘门已收到底，加上内侧止挡。外部释放机构明日仍需更换锁罩。"
		"glass": return "后门缺口已用应急木板封堵，门框加固保留。"
		"bolt": return "车库内门已合实，替换插销装好。"
		"rest": return "回到卧室，暂时安静下来。再次躺下后，枕边传来一阵气声。"
		"face": return "巨大的脸缩回窗沿下的黑暗，玻璃上留下擦痕。天亮后需要为窗户补上封板。"
	return ""

var ground=Vector3.INF
var contacts={}

func cradle(p) -> Transform3D:
	var facing=p.avatar.global_basis.orthonormalized()
	var height=1.03-(.33 if p.crouching else 0.)
	var point=p.global_position+facing*Vector3(0,height,.398)
	return Transform3D(facing,point)

func drop(s: Dictionary,p):
	var at=Vector3(s.parcel[0],s.parcel[1],s.parcel[2])
	if is_instance_valid(p):
		at=w.root.to_local(p.global_position+p.avatar.global_basis.orthonormalized()*Vector3(0,.6,.65))
	s.carrier=0
	s.parcel=[at.x,at.y,at.z]
	ground=Vector3.INF

func settle(s: Dictionary):
	# On the physics tick, not during input. This also supports saves left
	# by an older carrier with the parcel suspended at their former waist.
	var at=Vector3(s.parcel[0],s.parcel[1],s.parcel[2])
	if ground==at: return
	var space=c.game.get_world_3d().direct_space_state
	var world=w.root.to_global(at)
	var ray=PhysicsRayQueryParameters3D.create(world+Vector3.UP*.11,world-Vector3.UP*3.,9)
	var excluded: Array[RID]=[]
	for p in c.game.players.values():
		if is_instance_valid(p): excluded.append(p.get_rid())
	ray.exclude=excluded
	var hit=space.intersect_ray(ray)
	if hit.is_empty(): return
	ground=w.root.to_local(hit.position+Vector3.UP*.001)
	s.parcel=[ground.x,ground.y,ground.z]
	w.commit()

func clear_contacts():
	for pair in contacts.values():
		if is_instance_valid(pair): pair.queue_free()
	contacts.clear()

func bind_bundle(s: Dictionary):
	if s.disposed: return
	package.position=Vector3(s.parcel[0],s.parcel[1],s.parcel[2])
	var id=int(s.get("carrier",0))
	package.visible=s.wrapped
	if id==0:
		package.basis=Basis.IDENTITY
		return
	var carrier=c.game.players.get(id)
	package.visible=package.visible and is_instance_valid(carrier) and carrier.inventory.equipped=="contaminated_parcel"
	if not package.visible: return
	package.global_transform=cradle(carrier)
	if not is_instance_valid(carrier.equipment) or not is_instance_valid(carrier.equipment.rig): return
	var pair=contacts.get(id)
	if is_instance_valid(pair) and pair.equipment==carrier.equipment: return
	if is_instance_valid(pair): pair.queue_free()
	pair=preload("res://scripts/campaign/night_hands.gd").new()
	carrier.equipment.rig.add_child(pair)
	pair.build(self,carrier)
	contacts[id]=pair
