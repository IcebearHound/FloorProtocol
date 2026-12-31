extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
## Pre-staged side-yard toolkit travels on an exterior guide, never through House walls.
var START:
	get: return Space.point(c,"A02",Vector3(-20.4,1.6,-18.2))
var END:
	get: return Space.point(c,"A02",Vector3(-20.4,1.05,-26.5))
const KEY="five_well_toolbox"
var STORED:
	get: return Space.point(c,"A02",w.preparation.reserve.CASE_FLOOR+Vector3(.77,.15,.20))
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var body: AnimatableBody3D
var shape: BoxShape3D
var guide: Node3D
const Gantry=preload("res://scripts/campaign/yard_tackle.gd")
var trolley: Node3D
var sling: MeshInstance3D
var badge: StandardMaterial3D
var idle=false
var last_jam=null
func setup(world):
	idle=false; last_jam=null
	_world=weakref(world); c=w.c
	body=AnimatableBody3D.new(); body.name="GuidedToolbox"; body.sync_to_physics=false; body.collision_layer=1; body.collision_mask=0; w.root.add_child(body)
	body.set_meta("campaign_target",KEY)
	var mesh=load("res://assets/five-day/house-toolbox-0.glb").instantiate(); w.root.add_child(mesh)
	w.underground.well.fitted(mesh,body,Vector3(.32,.28,.57),Vector3(-.16,-.14,-.285)); mesh.free()
	preload("res://scripts/campaign/guide_chest.gd").fit(body,Vector3.UP*.14,Vector3(.32,.28,.57),false)
	var collision=CollisionShape3D.new(); shape=BoxShape3D.new(); shape.size=Vector3(.34,.30,.59); collision.shape=shape; body.add_child(collision)
	w.anchor(KEY,"检修工具箱 · 井口导索",START,START+Vector3(.65,-1.42,0))
	c.targets[KEY].reparent(body,false); c.targets[KEY].position=Vector3.ZERO; c.targets[KEY].set_meta("approach",Vector3(.65,-1.42,0)); c.targets[KEY].get_child(0).shape.size=shape.size
	guide=Node3D.new(); guide.name="ExteriorToolGuide"; w.root.add_child(guide); guide.position=START+Vector3.UP*Gantry.DROP
	guide.basis=Basis.looking_at(-(END-START).normalized(),Vector3.UP)
	var cable=preload("res://scripts/asset_library.gd").new().instantiate("wing/Prop_Cable_3"); w.root.add_child(cable)
	w.underground.well.fitted(cable,guide,Vector3(.025,.025,START.distance_to(END)),Vector3(-.0125,-.0665,0)); cable.free()
	# Anchor the static rail separately. Keep the authored pulley above the
	# lid and leave the empty block on the line after the case is carried off.
	var supports=Gantry.new()
	supports.girder(START.distance_to(END))
	supports.attach(guide,"WallBrackets")
	trolley=Node3D.new(); trolley.name="RollerBlock"; guide.add_child(trolley)
	var carrier=w.Assets.instantiate("guide_carriage"); trolley.add_child(carrier)
	carrier.position=Vector3.DOWN*.085
	var runner=Gantry.new()
	runner.carriage()
	runner.attach(trolley,"CheekPlates")
	var hooks=Gantry.new()
	hooks.straps()
	sling=hooks.attach(body,"Bridle")
	# Mark the two actual ends of the moving case. The interaction legend
	# belongs at the reticle, not on a billboard visible from the house.
	var hardware=preload("res://scripts/campaign/field_hardware.gd").new()
	body.add_child(hardware)
	for yaw in [0.,PI]:
		var end=hardware.mount(hardware,Vector3.ZERO,yaw)
		var plate=hardware.plate(end,Vector3(0,.005,.286),Vector3(.227,.079,.005),hardware.GOLD)
		if badge==null: badge=hardware.lit(plate,hardware.GOLD)
		else: plate.material_override=badge
		hardware.print_on(end,Vector3(0,.005,.29),"检 修",.041,hardware.INK)
func state() -> Dictionary: return c.model.data.five_day.world.get("well_tools",{})
func initialize():
	var f=c.model.data.five_day
	if f.event in ["D4-02","D5-01","D5-02","D5-03"] and state().is_empty(): f.world.well_tools={"progress":0.0,"mode":"ready","holder":0,"token":"","blocked":false}
func request(id: int,action: String):
	var p=c.game.players.get(id); var f=c.model.data.five_day; var s=state()
	if f.event not in ["D5-03","D5-04"] or s.is_empty() or not can_receive(p): return
	if action=="take":
		if s.mode not in ["ready","outbound","returning","at_well"] or not c.Reach.accessible(p,c.targets[KEY],2.2): return
		if not preload("res://scripts/campaign/physical_items.gd").aimed(p,c.targets[KEY],2.2): return
		stow(id,s)
	elif action in ["send","recall"]:
		if not w.underground.watch.permitted(c.model.data,p) or s.mode in ["taken","stored"]: return
		s.mode="outbound" if action=="send" else "returning"; s.blocked=false
	else: return
	w.commit()

func can_receive(p) -> bool:
	return is_instance_valid(p) and not (p.downed or p.hidden or p.traversing or p.captured or p.lift_riding or p.restrained()) and not str(c.member_tokens.get(p.peer_id,"")).is_empty()

func stow(id: int,s: Dictionary):
	s.mode="taken"; s.holder=id; s.token=c.member_tokens[id]; s.blocked=false
	c.model.data.five_day.items.well_tools=true

# The case used to block the one-person lane. Catch it at arm's length
# on the way to the cage, including if the runner overtakes the carriage.
# A person behind the garage wall or below the cover can't take delivery.
func pass_to_runner(s: Dictionary) -> bool:
	var at=c.ORIGIN+START.lerp(END,float(s.progress))
	# On restore, wait for the matching physical sensor before testing LOS.
	if body.global_position.distance_squared_to(at)>.0025: return false
	var nearest=1.04*1.04
	var receiver=0
	for p in c.game.players.values():
		var gap=p.global_position-at
		var distance=gap.x*gap.x+gap.z*gap.z
		if distance>nearest or absf(gap.y)>1.8 or not can_receive(p): continue
		if distance==nearest and receiver!=0 and p.peer_id>receiver: continue
		if not c.Reach.accessible(p,c.targets[KEY],1.25): continue
		receiver=p.peer_id; nearest=distance
	if receiver==0: return false
	stow(receiver,s)
	c.send_message(receiver,"接住了检修工具箱，已收入背包。","activity")
	w.commit()
	return true

func reset_attempt():
	var s=state()
	if s.is_empty(): return
	s.mode="returning"; s.holder=0; s.token=""; s.blocked=false; c.model.data.five_day.items.erase("well_tools")
func tick(delta: float):
	var s=state()
	if s.is_empty() or c.model.data.five_day.event not in ["D5-03","D5-04"]: return
	if s.mode=="taken":
		if not c.game.players.has(int(s.holder)) or s.token!=c.member_tokens.get(int(s.holder),"!") or c.game.players[int(s.holder)].downed: reset_attempt()
		return
	if c.model.data.five_day.event=="D5-03" and s.mode in ["ready","outbound","at_well"]:
		if pass_to_runner(s): return
	if s.mode not in ["outbound","returning"]: return
	var next=move_toward(float(s.progress),1.0 if s.mode=="outbound" else 0.0,clampf(delta,0,.1)*.9/START.distance_to(END))
	var from=START.lerp(END,float(s.progress)); var to=START.lerp(END,next)
	var query=PhysicsShapeQueryParameters3D.new(); query.shape=shape; query.collision_mask=11; query.exclude=[body.get_rid()]; query.transform.origin=c.ORIGIN+from; query.motion=to-from
	var space=c.map.get_world_3d().direct_space_state
	var clear=space.intersect_shape(query,1).is_empty() and space.cast_motion(query)[0]>.999
	s.blocked=not clear
	if clear:
		s.progress=next
		if next==0: s.mode="ready"
		elif next==1: s.mode="at_well"
	var at=to if clear else from
	if body.position!=at: body.position=at
func visuals():
	if not is_instance_valid(body): return
	var f=c.public.five_day; var s=f.world.get("well_tools",{})
	# No guide yet. Apply the hidden, non-solid state once, including
	# when a checkpoint moves the case back out of the world.
	if idle and s.is_empty(): return
	idle=s.is_empty()
	var installed=not s.is_empty() and (f.event.begins_with("D5-") or f.items.get("fixed_alarm",false))
	var evacuated=f.world.get("evacuation",{}).get("route",{}).get("source","")=="well_tools"
	body.visible=installed and s.get("mode","")!="taken" and not evacuated; guide.visible=installed
	var start: Vector3=START; var end: Vector3=END
	var progress=float(s.get("progress",0)); var stored=s.get("mode","")=="stored"
	var along=Vector3.BACK*start.distance_to(end)*progress
	if trolley.position!=along: trolley.position=along
	sling.visible=body.visible and not stored
	var solid=1 if body.visible else 0
	var layer=4 if body.visible and not stored and f.event in ["D5-03","D5-04"] else 0
	if body.collision_layer!=solid: body.collision_layer=solid
	var target: Area3D=c.targets[KEY]
	if target.collision_layer!=layer: target.collision_layer=layer
	# Keep the physical case solid, but relinquish the direct ray to the
	# stock interaction once the tool line no longer owns this object.
	var desired="five_lower_stock" if stored else KEY
	if body.get_meta("campaign_target")!=desired: body.set_meta("campaign_target",desired)
	var at: Vector3=STORED if stored else start.lerp(end,progress)
	if body.position!=at: body.position=at
	if body.visible:
		# Approach from the wide end of the lane, on the paving rather than
		# at a constant offset below a descending carrier.
		var approach=Vector3(0,w.underground.well.CENTER.y-body.position.y,.82)
		if target.get_meta("approach")!=approach: target.set_meta("approach",approach)
		var jam=s.get("blocked",false)
		if jam!=last_jam:
			last_jam=jam
			badge.albedo_color=Color("ff875f") if jam else Color("ffbd41")
			badge.emission=badge.albedo_color
			badge.emission_energy_multiplier=.6 if jam else .26
func restore(): body=null; shape=null; guide=null; badge=null; trolley=null; sling=null
static func valid(s: Variant) -> bool:
	if not s is Dictionary or s.get("mode") not in ["ready","outbound","at_well","taken","returning","stored","evacuated"] or not s.get("blocked") is bool or not s.get("token") is String: return false
	for field in ["progress","holder"]:
		if not (s.get(field) is int or s.get(field) is float) or not is_finite(float(s[field])): return false
	if s.progress<0 or s.progress>1 or s.holder<0 or s.holder!=floor(s.holder) or s.token.length()>64: return false
	if s.mode=="ready" and s.progress!=0 or s.mode=="at_well" and s.progress!=1: return false
	return s.mode=="taken" and s.holder>0 and not s.token.is_empty() or s.mode!="taken" and s.holder==0 and s.token.is_empty()
