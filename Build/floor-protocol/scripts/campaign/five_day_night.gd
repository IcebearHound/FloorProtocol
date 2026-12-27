extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const BINDINGS={"chicken":"five_night_chicken","contaminated_bin":"five_night_bin","bedroom_window":"five_night_window"}
var BIN:
	get: return Space.point(c,"A02",Vector3(-10.6,.1,-33.5))
var START:
	get: return Space.point(c,"A02",Vector3(-14.35,.2,-25.65))
var END:
	get: return Space.point(c,"A02",Vector3(-11.85,.57,-25.55))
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
var pedal_down=false
var seated=false
var lid: Node3D
var original: MeshInstance3D
var original_layer=1
var original_visibility=true
var pane: MeshInstance3D
var glass_root: Node3D
var glass_body: StaticBody3D
var boards: Node3D
var fragments: Node3D
var face: Node3D
var face_height=0.0
var saved_cameras={}
var skip_camera=false
var heard=0
var bin_body: StaticBody3D
var trace: Node3D
var heard_face=false
var mist: MeshInstance3D
var street_glow: SpotLight3D
var threshold: SpotLight3D
var beam_time={}

var blood: Node3D
var feathers: Node3D

func setup(world):
	w=world; c=w.c; props=Node3D.new(); props.name="ThirdNight"; w.root.add_child(props)
	w.anchor("five_night_chicken","地面污染物 · 包裹并移走",END+Vector3(0,.65,0),Space.point(c,"A02",Vector3(-11.1,.57,-25.55)))
	c.targets.five_night_chicken.collision_layer=0
	w.anchor("five_night_bin","院内带盖容器",BIN+Vector3(0,1,0),BIN+Vector3(0,0,1.1))
	w.anchor("five_night_window","卧室西窗 · 气声",Space.point(c,"A02",Vector3(-18.5,5.4,-25.25)),Space.point(c,"A02",Vector3(-17.6,3.85,-25.25)))
	chicken=CharacterBody3D.new(); chicken.name="ChickenBody"; chicken.collision_layer=0; chicken.collision_mask=1; chicken.floor_snap_length=.25; props.add_child(chicken)
	var shape=CollisionShape3D.new(); shape.shape=CapsuleShape3D.new(); shape.shape.radius=.13; shape.shape.height=.32; shape.position.y=.18; chicken.add_child(shape)
	bird=w.Assets.instantiate("blood_chicken_animation"); chicken.add_child(bird)
	blood=preload("res://scripts/campaign/flight_feathers.gd").transfer(); props.add_child(blood)
	feathers=preload("res://scripts/campaign/flight_feathers.gd").new().scatter(); props.add_child(feathers)
	bird.position.y=shape.position.y-shape.shape.height*.5
	package=Cover.new().assemble()
	package.add_to_group("travelling_prop")
	props.add_child(package); package.hide()
	var bin=preload("res://assets/five-day/metaltrashcan_open.scn").instantiate(); props.add_child(bin)
	var lib=preload("res://scripts/asset_library.gd").new(); var b=lib.bounds(bin); bin.position=BIN-Vector3(b.get_center().x,b.position.y,b.get_center().z)
	bin_body=StaticBody3D.new(); props.add_child(bin_body); bin_body.position=BIN+Vector3(0,.43,0)
	var bin_shape=CollisionShape3D.new(); bin_shape.shape=BoxShape3D.new(); bin_shape.shape.size=Vector3(.73,.87,.84); bin_body.add_child(bin_shape)
	lid=preload("res://assets/five-day/metaltrashcan_lid.scn").instantiate(); props.add_child(lid); var lb=lib.bounds(lid)
	lid.position=BIN+Vector3(0,.88,0)-Vector3(lb.get_center().x,lb.position.y,lb.get_center().z)
	receiver=preload("res://scripts/campaign/yard_receiver.gd").new()
	receiver.fit(props,BIN,lid,bin)
	bin.reparent(receiver.parent,false); bin.position-=BIN
	bin_body.reparent(receiver.parent,false); bin_body.position-=BIN
	build_glass(lib)
	face=load("res://scripts/staff_avatar.gd").new(); props.add_child(face); face.build(false,3,"cast/psx/Character_07"); face.scale=Vector3(7,5.5,6); face.rotation.y=PI/2; face.set_process(false); face.animation.stop()
	# Imported skinned meshes have a sideways bind AABB. Anchor the visible
	# forehead to the window using evaluated skin bounds in avatar space.
	var fb=preload("res://scripts/cast.gd").posed_bounds(face.model,face); face_height=(fb.end.y-.13)*5.5
	mist=MeshInstance3D.new(); mist.name="Condensation"; props.add_child(mist)
	var sheet=QuadMesh.new(); sheet.size=Vector2(1.55,1.25); mist.mesh=sheet
	var vapor=ShaderMaterial.new(); vapor.shader=preload("res://shaders/window_breath.gdshader")
	vapor.render_priority=5; mist.material_override=vapor; mist.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.position=Space.point(c,"A02",Vector3(-18.74,5.18,-25.25)); mist.rotation.y=PI/2
	mist.hide(); beam_time.clear()
	# Graze one side of the face from the street, even if the observer
	# left the torch downstairs. A narrow cone stays outside the bedroom.
	# Cold reflected light under the open garage shutter stays on the
	# threshold even with the torch switched off. It cannot follow the bird.
	threshold=SpotLight3D.new(); props.add_child(threshold)
	threshold.position=START+Vector3(-.63,.81,-.66)
	threshold.look_at(props.to_global(START.lerp(END,.58)+Vector3.UP*.14))
	threshold.spot_range=3.55; threshold.spot_angle=23.
	threshold.spot_angle_attenuation=1.
	threshold.light_color=Color("cadffc"); threshold.light_energy=.87
	threshold.hide()
	street_glow=SpotLight3D.new(); street_glow.name="StreetReflection"; props.add_child(street_glow)
	street_glow.position=Space.point(c,"A02",Vector3(-18.94,5.92,-26.62))
	street_glow.look_at(props.to_global(Space.point(c,"A02",Vector3(-19.22,5.49,-25.28))))
	street_glow.light_color=Color("a5cffa"); street_glow.spot_range=2.85
	street_glow.spot_angle=24; street_glow.spot_angle_attenuation=1.7; street_glow.hide()
	trace=Node3D.new(); props.add_child(trace)
	var smudge=StandardMaterial3D.new(); smudge.albedo_color=Color(.37,.39,.35,.7); smudge.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA; smudge.cull_mode=BaseMaterial3D.CULL_DISABLED
	for i in 4:
		var scratch=MeshInstance3D.new(); scratch.mesh=BoxMesh.new(); scratch.mesh.size=Vector3(.003,.19+i*.025,.009); scratch.material_override=smudge; trace.add_child(scratch); scratch.position=Space.point(c,"A02",Vector3(-18.802,5.35,-25.6+i*.055)); scratch.rotation.x=.13
	heard=int(c.public.five_day.get("world",{}).get("night",{}).get("sound",0))
	heard_face=bool(c.public.five_day.get("world",{}).get("night",{}).get("face_started",false))
	if DisplayServer.get_name()!="headless": c.game.sound.samples["five_reverse_breath"]=load("res://assets/five-day/reversed_breath.wav")

func build_glass(lib):
	var pivot=c.door_pivot("garden_door_left"); original=pivot.get_node("garden_gate"); original_visibility=original.visible
	var old_body=original.get_node("AssetCollision"); original_layer=old_body.collision_layer; old_body.collision_layer=0; original.hide()
	glass_root=Node3D.new(); glass_root.name="NightPaneAndFrame"; pivot.add_child(glass_root); glass_root.transform=original.transform
	var source: ArrayMesh=original.get_meta("home_portal_source",original.mesh)
	for part in [0,1]:
		var node=MeshInstance3D.new(); node.name="PatioFrame" if part==0 else "PatioPane"
		node.mesh=ArrayMesh.new(); node.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source.surface_get_arrays(part)); node.material_override=original.get_active_material(part); glass_root.add_child(node); node.create_trimesh_collision()
		if part==1: pane=node; glass_body=node.get_child(0)
		preload("res://scripts/campaign/home_patio_receivers.gd").split(node,c.map.get_node("Buildings/HouseA"),c.home_lighting.LAYER)
	boards=Node3D.new(); glass_root.add_child(boards)
	var bounds=pane.mesh.get_aabb()
	# Build original indexed timber in map coordinates; board pivots follow the
	# sliding leaf so repairing glass cannot detach the patch from its door.
	var global_box=c.map.global_transform.affine_inverse()*pane.global_transform*bounds
	for i in 7:
		var holder=Node3D.new(); boards.add_child(holder)
		holder.global_position=c.ORIGIN+Vector3(global_box.get_center().x,global_box.position.y+.18+i*.34,global_box.get_center().z+.07)
		holder.global_basis=Basis.IDENTITY
		var plank=w.Assets.instantiate("window_board"); holder.add_child(plank); var pb=lib.bounds(plank)
		plank.scale=Vector3((global_box.size.x+.12)/pb.size.x,.26/pb.size.y,.07/pb.size.z); plank.position=-pb.get_center()*plank.scale
		var body=StaticBody3D.new(); holder.add_child(body); var collider=CollisionShape3D.new(); collider.shape=BoxShape3D.new(); collider.shape.size=Vector3(global_box.size.x+.12,.26,.07); body.add_child(collider)
	for mesh in boards.find_children("*","MeshInstance3D",true,false): c.home_lighting.prepare_receiver(mesh,{})
	fragments=Node3D.new(); props.add_child(fragments)
	for i in 8:
		var node=MeshInstance3D.new(); node.mesh=PrismMesh.new(); node.mesh.size=Vector3(.12,.015,.16); node.material_override=original.get_active_material(1); fragments.add_child(node); node.position=Space.point(c,"A02",Vector3(-9.15+(i%3)*.26,.58,-30.45+floorf(i/3.0)*.17)); node.rotation.y=i*2.1

func restore():
	clear_contacts()
	cinch=0.; wrap_seconds=0.
	ground=Vector3.INF; receiver=null; pedal_down=false; seated=false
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

func sleep_scene(id: int):
	c.model.data["sleep_scene"]={"serial":float(c.model.data.total_time),"started":float(c.model.data.total_time),"duration":7.2,"nightmare":false,"station":"bed","owner":id}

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

# A closed leaf in an older checkpoint must still be openable.
func crossing(view: Dictionary,key: String) -> bool:
	if key!="hall_door" or view.five_day.event!="D3-06" or not view.flags.get("hall_door_open",false): return false
	var s=view.five_day.world.get("night",{})
	return s.get("started",false) and not s.get("fallen",false)

func door_intercept(_id: int,key: String) -> bool:
	# The shared door route has already checked the real leaf/handle reach.
	# Release the accident's fixed position, then let its original E toggle run.
	if c.model.data.five_day.event!="D3-06": return false
	var s=c.model.data.five_day.world.get("night",{})
	if key=="hall_door": return crossing(c.model.data,key)
	if key!="garage_front": return false
	if s.get("broken",false): s["shutter_manual"]=true
	return false

func observe_inner():
	var f=c.model.data.five_day; var s=f.world.night
	if s.started or not f.done.has("breach") or not safe_group(): return
	var target=w.station_target("garage_inner")
	for id in c.game.players:
		if not w.interaction.looking(c.game.players[id],target): continue
		s.started=true; s.scene=0.0; s["scene_observer"]=int(id)
		f.doors.inner.damage="bolt"; w.set_door("hall_door",true)
		s.sound=4
		return

func finish_chicken():
	var f=c.model.data.five_day; var s=f.world.night
	if f.done.has("chicken") or not s.started or not s.fallen or float(s.scene)<3 or not safe_group(): return
	var id=int(s.get("scene_observer",0))
	if not c.game.players.has(id): id=int(c.game.players.keys()[0])
	w.finish_task("D3-06","chicken",{"id":id,"online":c.game.players.keys(),"station":"garage_inner","all_here":true,"token":c.member_tokens.get(id,"")})

func guard(event: String,task: String,who: Dictionary) -> String:
	if event!="D3-06": return ""
	var s=c.model.data.five_day.world.night
	if task=="breach" and not s.broken: return "刚躺下，先听听屋外的动静。"
	if task=="chicken" and (not safe_group() or not s.started or not s.fallen or float(s.scene)<3): return "先都回到客厅，看看车库里有什么。"
	if task=="wrap" and not s.fallen: return "鸡正在摇晃着走出门缝，等它倒下后再处理。"
	if task=="dispose" and (not s.wrapped or int(s.carrier)!=int(who.id)): return "需要实际把污染包裹抱到院内带盖容器，掉落后可接手。"
	if task=="dispose" and float(s.lid)<.98: return "抬起桶盖，将包裹放入容器。"
	if task=="shutter" and float(c.door_pivot("garage_front").get_meta("opening",0))>.02: return "保持收卷帘门，等门扇合实后加止挡。"
	if task=="glass" and float(c.door_pivot("garden_door_left").get_meta("opening",0))>.02: return "先让后门合实，再将应急板固定在玻璃缺口上。"
	if task=="bolt" and absf(c.door_pivot("hall_door").rotation.y)>.03: return "先关闭车库内门，再安装替换插销。"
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
		if not p.effective_flashlight() or not w.interaction.looking(p,target): continue
		if not preload("res://scripts/campaign/physical_items.gd").aimed(p,target,4.6): continue
		var who=w.request_context(p.peer_id,"bedroom_window")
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
	if event=="D3-05" and task=="rest": sleep_scene(int(who.id)); return
	if event!="D3-06": return
	var s=c.model.data.five_day.world.night
	match task:
		"wrap": s.wrapped=true; s.carrier=int(who.id)
		"dispose": s.disposed=true; s.carrier=0; s.lid=1.0
		"shutter": s.shutter_fixed=true; s["shutter_manual"]=true; w.set_door("garage_front",false)
		"glass": s.glass_fixed=true
		"bolt": s.bolt_fixed=true
		"rest": s.resting=true; s.wake_at=float(c.model.data.total_time)+7.2; sleep_scene(int(who.id))
		"face": s.trace=true

func inputs(_delta: float,held: Dictionary):
	if c.model.data.five_day.event!="D3-06": return
	var s=c.model.data.five_day.world.night
	pedal_down=false
	for id in held.keys():
		var who=held[id]
		match str(who.task):
			"dispose":
				# A dropped parcel cannot keep filling its previous carrier's
				# hold through the shared Rules tick. The real lid stays put.
				if int(s.carrier)!=int(who.id): held.erase(id); continue
				pedal_down=true
			"shutter": s["shutter_manual"]=true; w.set_door("garage_front",false)
			"glass": w.set_door("garden_door_left",false)
			"bolt": w.set_door("hall_door",false)

func tick(delta: float):
	var f=c.model.data.five_day; var s=f.world.get("night",{})
	if f.event!="D3-06" or s.is_empty(): return
	s.age=float(s.age)+delta
	if float(s.age)>7.3 and int(s.sound)<1: s.sound=1
	if float(s.age)>8.1 and int(s.sound)<2: s.sound=2
	if float(s.age)>9.2 and not s.broken:
		s.broken=true; s.sound=3; w.set_door("garden_door_left",true); w.set_door("garage_front",true)
		f.doors.back.damage="glass"; f.doors.shutter.damage="release"
	observe_inner()
	if s.started: s.scene=float(s.scene)+delta
	if s.started and not s.fallen:
		if absf(c.door_pivot("hall_door").rotation.y)>1.5:
			var direction=c.ORIGIN+END-chicken.global_position; direction.y=0
			chicken.velocity=direction.normalized()*minf(.85,direction.length()/maxf(.001,delta))+Vector3.DOWN*(.5 if chicken.is_on_floor() else 6); step_threshold(delta); chicken.move_and_slide()
			s.chicken=[chicken.position.x,chicken.position.y,chicken.position.z]
			if direction.length()<.12: s.fallen=true
	finish_chicken()
	var carrier=c.game.players.get(int(s.carrier))
	if int(s.carrier)>0 and (not is_instance_valid(carrier) or carrier.downed):
		drop(s,carrier)
	if s.wrapped and not s.disposed and not int(s.carrier): settle(s)
	if is_instance_valid(carrier) and int(s.carrier)>0:
		var at=w.root.to_local(cradle(carrier).origin); s.parcel=[at.x,at.y,at.z]
	if s.disposed: s.lid=maxf(0,float(s.lid)-delta)
	else: s.lid=move_toward(float(s.lid),1. if pedal_down and int(s.carrier)>0 else 0.,delta*1.5)
	pedal_down=false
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

func skip_view():
	skip_camera=true
	for p in c.game.players.values(): release_camera(p)

func step_threshold(delta: float):
	if not chicken.is_on_floor(): return
	var motion=Vector3(chicken.velocity.x,0,chicken.velocity.z)*delta
	if motion.length()<.001 or not chicken.test_move(chicken.global_transform,motion): return
	var raised=chicken.global_transform
	if chicken.test_move(raised,Vector3.UP*.48): return
	raised.origin.y+=.48; motion=motion.normalized()*.2
	if chicken.test_move(raised,motion): return
	raised.origin+=motion; var hit=KinematicCollision3D.new()
	if not chicken.test_move(raised,Vector3.DOWN*.53,hit) or hit.get_normal().y<.99: return
	var rise=.48+hit.get_travel().y
	if rise>.005 and rise<=.48: chicken.global_position=raised.origin+hit.get_travel()+Vector3.UP*.002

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

func pose(p) -> bool:
	if not w or not w.enabled(): release_camera(p); return false
	var s=c.public.five_day.get("world",{}).get("night",{})
	if not s.get("started",false) or float(s.get("scene",4))>=3: release_camera(p); return false
	if p.local and not skip_camera and not saved_cameras.has(p.peer_id):
		saved_cameras[p.peer_id]=[p.camera.transform,p.lamp.transform]
	p.velocity=Vector3.ZERO; p.avatar.moving=false; p.avatar.locomotion="idle"
	if p.local:
		# The short door view must retain the player's actual switched-on torch.
		# Concealing the held arms previously also blacked out the moving bird.
		p.arm_motion.conceal(); p.lamp.visible=p.effective_flashlight()
		if not skip_camera:
			# Let the existing beam find the movement below the broken catch.
			# Its power stays under player control and C releases both poses.
			var t=smoothstep(.28,2.26,float(s.scene))
			var catch_at=props.to_global(START.lerp(END,.5)+Vector3.UP*.61)
			var crossing=chicken.global_position+Vector3.UP*.23
			var turn=catch_at.lerp(crossing,.34+t*.5)
			if turn.distance_squared_to(p.camera.global_position)>.09: p.camera.look_at(turn)
			if p.lamp.visible and crossing.distance_squared_to(p.lamp.global_position)>.09:
				p.lamp.look_at(crossing)
		else: p.camera.rotation=Vector3(p.pitch,p.yaw-p.rotation.y,0)
	return true

func release_camera(p):
	if saved_cameras.has(p.peer_id):
		p.camera.transform=saved_cameras[p.peer_id][0]
		p.lamp.transform=saved_cameras[p.peer_id][1]
		saved_cameras.erase(p.peer_id)

func stand_on_deck():
	# The survey uses the yard datum. This bay is on the raised veranda,
	# not the grass. Fit the static collision, prop and target together.
	var spot=props.to_global(BIN)
	var test=PhysicsRayQueryParameters3D.create(spot+Vector3.UP*1.15,spot-Vector3.UP*.7,1)
	test.exclude=[bin_body.get_rid()]
	var result=props.get_world_3d().direct_space_state.intersect_ray(test)
	if result.is_empty(): return
	var at=props.to_local(result.position)
	receiver.parent.position=at
	var target=c.targets.five_night_bin
	target.position=at+Vector3.UP*.866
	target.set_meta("approach",at+Vector3.BACK*1.1)
	seated=true

func visuals():
	if not is_instance_valid(props): return
	var s=c.public.five_day.get("world",{}).get("night",{}); var present=not s.is_empty()
	# The third-night observation shares this real pane with day-four boarding.
	# Keep its marks/glass/collisions, but retire the completed event's aim area.
	c.targets.five_night_window.collision_layer=4 if c.public.five_day.event=="D3-06" else 0
	props.visible=present
	bin_body.collision_layer=1 if present else 0
	pane.visible=not s.get("broken",false); glass_body.collision_layer=1 if pane.visible else 0
	boards.visible=s.get("glass_fixed",false)
	for body in boards.find_children("*","StaticBody3D",true,false): body.collision_layer=1 if boards.visible else 0
	if not present: c.targets.five_night_chicken.collision_layer=0; return
	if not seated: stand_on_deck()
	trace.visible=s.trace
	threshold.visible=s.broken and not s.shutter_fixed
	fragments.visible=s.broken and not s.glass_fixed
	chicken.position=Vector3(s.chicken[0],s.chicken[1],s.chicken[2])
	# This hen's bill points along local -Z. Use measured horizontal
	# motion so its feet stop if the inner door holds it on the sill.
	var path=END-START; path.y=0.
	var along=path.normalized()
	chicken.rotation.y=atan2(-along.x,-along.z)
	var spot=chicken.position+Vector3.UP*bird.position.y
	var work=c.public.five_day.holds.get("wrap",{})
	if s.fallen and not s.wrapped and not work.is_empty():
		if wrap_seconds<=0.: wrap_seconds=float(w.Rules.find_task(c.public,"wrap").seconds)
		cinch=clampf(float(work.progress)/wrap_seconds,0.,1.)
	else: cinch=0.
	var gathering=smoothstep(.272,.607,cinch)
	bird.visible=s.started and not s.wrapped and cinch<.651
	if bird.visible:
		bird.present(float(s.scene),bool(s.fallen),maxf(0.,(chicken.position-START).dot(along)))
		bird.scale=Vector3(1.-.16*gathering,1.-.13*gathering,1.-.63*gathering)
		bird.position.x=-.035*gathering
	blood.position=spot; blood.visible=s.fallen and not s.disposed and cinch<.05
	feathers.position=spot; feathers.visible=s.fallen and not s.disposed
	var fold=spot+chicken.basis*Vector3(-.185,.006,0)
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
	var approach=target.position+Vector3(.7,0,0)
	# The aim surface is above the bird; walking guidance belongs at its feet.
	# Raising the approach with the target made a valid floor arrival fail.
	approach.y=package.position.y if s.wrapped else chicken.position.y
	target.set_meta("approach",approach)
	# A carried package has no pickup interaction until it is set down.
	# Otherwise its area sits in front of the camera and steals the bin's ray.
	# The visible parcel and physical world stay intact, matching D1 cargo.
	target.collision_layer=4 if s.fallen and not s.disposed and int(s.carrier)==0 else 0
	var t=float(s.face_time); face.visible=s.face_started and not s.face_finished
	mist.visible=face.visible
	street_glow.visible=face.visible
	if face.visible:
		street_glow.light_energy=.54*smoothstep(.74,1.39,t)*(1-smoothstep(2.93,3.58,t))
		mist.material_override.set_shader_parameter("elapsed",t)
		var rise=smoothstep(.23,1.2,t)*(1-smoothstep(3.06,3.92,t))
		var lean=smoothstep(1.63,2.45,t)
		var twist=Basis(Vector3.RIGHT,-.18*lean)
		var pivot=Space.point(c,"A02",Vector3(-19.8+.11*lean,5.5-2.2*(1-rise),-25.25+.08*lean))
		face.basis=twist*Basis(Vector3.UP,PI/2)*Basis.from_scale(Vector3(7,5.5,6))
		face.position=pivot-twist*Vector3.UP*face_height
	if int(s.sound)>heard:
		heard=int(s.sound)
		if heard==4:
			c.game.sound.spatial("work",c.targets.five_frame_inner.global_position,-14)
		else:
			c.game.sound.spatial("five_glass" if heard==3 else "door_knock",c.ORIGIN+Space.point(c,"A02",Vector3(-9,1.5,-31)),-19)
	if s.face_started and not heard_face:
		heard_face=true; c.game.sound.spatial("five_reverse_breath",c.ORIGIN+Space.point(c,"A02",Vector3(-18.9,5.4,-25.25)),-25)
	for p in c.game.players.values():
		if float(s.scene)>=3: release_camera(p)

func dialogue(task: String) -> String:
	match task:
		"breach": return "后门玻璃破裂，锁扣被从缺口够到。加固的门框还在。车库外部释放机构的锁罩被撬坏，卷帘门停在半开处。"
		"chicken": return "车库内门的插销崩裂。门缝里只有一只鸡摇晃着走出来，倒在灯下，没看到把它送来的人。"
		"wrap": return "用车库应急包装布包好污染物。双手搬运到院内带盖容器，不能放入食物背包；J可放下，队友可接手。"
		"dispose": return "污染包裹已放入院内容器，盖子合上。共享食物未受影响。"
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
