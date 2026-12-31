extends RefCounted
## The drive is fixed to the near-side guide. Only the grille travels.
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Cast=preload("res://scripts/campaign/casting_surface.gd")
const Wheel=preload("res://scripts/campaign/well_drive.gd")
const BINDINGS={"gate_breaker":"five_gate_breaker","gate_crank":"five_gate_crank","gate_rubbing":"five_gate_rubbing"}
const ASCENT="access_A02_Bathroom_up"
const HEIGHTS={"breaker":1.55,"crank":1.09,"rubbing":.71}
const TITLES={"breaker":"闸门断路器","crank":"闸门手轮","rubbing":"闸门铭牌"}
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var guide: StaticBody3D
var lever: Node3D
var rotor: Node3D
var grip: Marker3D
var legend: Label3D
var lamp: OmniLight3D

func setup(world):
	_world=weakref(world); c=w.c
	var u=w.underground
	var compact=Space.active(c)
	var gate: Vector3=u.gates.metro.position
	guide=StaticBody3D.new(); guide.name="MetroGateDrive"; u.props.add_child(guide)
	# Clear both the moving bolts (+.202) and the fixed lintel (+.343).
	guide.position=Vector3(gate.x+(1.25 if compact else 2.18),u.well.BANK,gate.z+(.105 if compact else .36))
	var h=2.65 if compact else 3.38
	u.well.body_shape(guide,Vector3(0,h*.5,.045),Vector3(.22,h,.09))
	u.well.body_shape(guide,Vector3(0,1.2,.154),Vector3(.44,1.22,.215))
	var frame=Cast.new()
	frame.casting(Vector3(0,h*.5,.042),Vector3(.20,h,.084),.009,Cast.ZINC)
	for x in [-.082,.082]:
		frame.casting(Vector3(x,h*.5,.088),Vector3(.025,h,.026),.005,Cast.IRON)
	for y in [.07,h-.07]:
		frame.casting(Vector3(0,y,.058),Vector3(.34,.14,.116),.01,Cast.IRON)
		for x in [-.13,.13]: frame.stud(Vector3(x,y,.116),1.35)
	frame.casting(Vector3(0,1.195,.126),Vector3(.414,1.24,.11),.036,Cast.IRON)
	for x in [-.179,.179]:
		for y in [.608,1.782]: frame.stud(Vector3(x,y,.181))
	frame.casting(Vector3(0,1.55,.19),Vector3(.305,.34,.046),.027,Cast.ZINC)
	frame.casting(Vector3(0,1.55,.218),Vector3(.122,.28,.026),.012,Cast.RUBBER)
	frame.rod(Vector3(-.108,1.55,.238),Vector3(.108,1.55,.238),.028,Color.WHITE,Cast.COPPER,20)
	frame.attach(guide,"RackAndBearing")
	lever=Node3D.new(); lever.name="Breaker"; guide.add_child(lever); lever.position=Vector3(0,1.55,.238)
	var handle=Cast.new()
	for x in [-.077,.077]:
		handle.rod(Vector3(x,0,0),Vector3(x,0,.128),.013,Color.WHITE,Cast.ZINC,12)
	handle.rod(Vector3(-.115,0,.128),Vector3(.115,0,.128),.026,Color.WHITE,Cast.ORANGE,24)
	handle.attach(lever,"InsulatedHandle")
	var hub=Node3D.new(); guide.add_child(hub); hub.position=Vector3(0,1.09,.266)
	rotor=Node3D.new(); hub.add_child(rotor)
	grip=Wheel.build(hub,rotor,162.,Color("bf3927"))
	var plate=w.Assets.instantiate("maintenance_plate")
	guide.add_child(plate); plate.scale=Vector3.ONE*1.28; plate.position=Vector3(0,.614,.184)
	legend=plate.get_node("PlateLegend"); legend.font_size=46
	lamp=OmniLight3D.new(); guide.add_child(lamp); lamp.position=Vector3(-.18,1.68,.72)
	lamp.omni_range=2.2; lamp.light_color=Color("ffdc9c"); lamp.shadow_enabled=false
	for task in HEIGHTS:
		var key=BINDINGS["gate_"+task]
		var at=guide.position+Vector3(0,HEIGHTS[task],.204 if task=="rubbing" else .307)
		w.anchor(key,TITLES[task],at,guide.position+Vector3(0,.02,1.12))
		c.targets[key].get_child(0).shape.size=Vector3(.46,.24 if task=="rubbing" else .41,.206)
		c.targets[key].collision_layer=0

func initialize():
	var f=c.model.data.five_day
	# Old slots carried both a lift owner and the separate machine. Keep the
	# electrical/mechanical milestones, never a half-finished remote hold.
	if not f.world.has("well_lift") and not f.world.has("well_repair"): return
	if f.event=="D5-03":
		if f.done.has("module") or f.done.has("crank"): f.done.breaker=true
		for key in ["cage","plate","module","mark"]: f.done.erase(key)
		f.holds.clear()
		var u=f.world.underground
		u.metro_power=f.done.has("breaker"); u.metro_latched=f.done.has("crank")
		u.gates.metro=0. if u.metro_latched else .15
	f.erase("cage_claim")
	f.world.erase("well_lift"); f.world.erase("well_repair")

func all_up() -> bool:
	if c.access.shafts.has(c.five_day.underground.SHAFT): return false
	for p in c.game.players.values():
		if is_instance_valid(p) and (p.traversing or p.global_position.y<c.ORIGIN.y-2.): return false
	return true

func restore_position(pos: Vector3,fallback: Vector3) -> Vector3:
	# The old hoist and its extended west landing no longer have a floor.
	var at=pos-c.ORIGIN
	var on_route=Space.underground(c,pos) if Space.active(c) else AABB(Vector3(-14,-11,-32),Vector3(18,3,9)).has_point(at)
	if on_route and c.residential_space.supported(c,pos) and c.game.get_world_3d().direct_space_state.intersect_shape(c.residential_space.query(pos),1).is_empty(): return pos
	var entry=c.map.get_node("Entrances/"+w.underground.SHAFT)
	var top=c.map.to_global(entry.get_meta("surface_position"))
	return c.residential_space.restore_position(c,top,fallback)

func next_step(f,p) -> Dictionary:
	if not is_instance_valid(p): return {}
	var back=f.done.has("rubbing")
	if p.traversing: return {"key":"","title":"按 W 爬回卫生间" if back else "按 S 沿梯子下去"}
	if p.global_position.y>c.ORIGIN.y-2.:
		if back: return {"key":"five_hatch","title":"扣好卫生间活板门" if all_up() else "在卫生间梯口接应，等同伴上来"}
		return {"key":"five_hatch","title":"从一楼卫生间活板门下去，沿检修道走到岔口"}
	if back: return {"key":ASCENT,"title":"沿原路回梯口，爬回卫生间"}
	if not f.done.has("breaker"):
		var direction="向西走，岔口右转" if Space.active(c) else "向东走，岔口左转"
		return {"key":BINDINGS.gate_breaker,"title":direction+"，合上闸门右侧的断路器"}
	if not f.done.has("crank"): return {"key":BINDINGS.gate_crank,"title":"转动红色手轮，把闸门落到底"}
	return {"key":BINDINGS.gate_rubbing,"title":"拓下手轮下方的路段编号"}

func guard(task: String,id: int) -> String:
	var p=c.game.players.get(id)
	if not is_instance_valid(p) or p.traversing: return "先站稳。"
	if task=="return":
		if not all_up(): return "还有人在下面，先别扣门。"
		if not c.Layout.in_bathroom(c,p.global_position): return "回到卫生间的活板门旁。"
		return ""
	if task not in HEIGHTS or p.global_position.y>=c.ORIGIN.y-2. or p.global_position.z<=guide.global_position.z: return "到车站闸门前操作。"
	return ""

func effect(task: String,_id: int):
	var u=w.underground.state()
	if task=="breaker": u.metro_power=true
	if task=="crank":
		u.metro_latched=true; u.gates.metro=0.
		c.game.sound.spatial("door",w.underground.gates.metro.global_position,-18)
	if task=="return": w.underground.aid.state().alarm_on=false

func progress(data: Dictionary,key: String) -> float:
	var f=data.five_day
	if f.done.has(key): return 1.
	if not f.holds.has(key): return 0.
	return clampf(float(f.holds[key].progress)/float(w.Rules.find_task(data,key).seconds),0.,1.)

func tick(_delta: float):
	var f=c.model.data.five_day
	if f.event=="D5-03" and not f.done.has("crank"):
		f.world.underground.gates.metro=.15*(1.-progress(c.model.data,"crank"))

func local_grip(p) -> Marker3D:
	if w==null or w.hold_event!="D5-03" or w.local_hold!="crank": return null
	if int(c.public.five_day.holds.get("crank",{}).get("actor",0))!=p.peer_id: return null
	return grip

func visuals():
	var f=c.public.five_day
	var fixing=f.event=="D5-03"
	var u=f.world.get("underground",{})
	var current=""
	if fixing and not f.done.has("rubbing"):
		current="breaker" if not f.done.has("breaker") else "crank" if not f.done.has("crank") else "rubbing"
	for task in HEIGHTS:
		var target=c.targets[BINDINGS["gate_"+task]]
		var layer=4 if task==current else 0
		if target.collision_layer!=layer: target.collision_layer=layer
	if legend.text!=f.codes.section: legend.text=f.codes.section
	lamp.light_energy=1.15 if fixing else .18
	lamp.light_color=Color("ffdfae") if not u.get("metro_power",false) else Color("d3eaff")
	var power=progress(c.public,"breaker") if fixing else float(u.get("metro_power",false))
	lever.rotation.x=lerpf(.93,-.93,power)
	rotor.rotation.z=-TAU*2.*progress(c.public,"crank") if fixing else 0.

func restore():
	guide=null; lever=null; rotor=null; grip=null; legend=null; lamp=null
