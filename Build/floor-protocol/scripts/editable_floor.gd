extends Node3D
## HY-07 · one survey, including the hidden slab. Bind the actual editable
## doors, contacts, sockets and signs. No flattening or stale position cache.
@export var forward_effects=true
@export_multiline var editor_notes="双击 Areas 下的分层场景；Index 为房间编号，Doors 的父节点为门槛中心，Mounts 为设备就位点。更动墙体、门洞或柜台时，同时更新 atrium/survey.json 与 egress 步行图。"

# Binding belongs to this hidden instance, not a particular loading ticket.
# A residential game may start after REGISTRY and suspend here indefinitely.
enum Binding { REGISTRY, LOCKERS, FITTINGS, PLANT, FINISH, SERVICE, SECTION, RECEPTION, THREATS, DONE }
var binding=Binding.REGISTRY
# A cancelled visit can resume in the middle of a sheet. Share its dies
# until all four levels are dressed, but keep none during a home start.
var fittings: Dictionary={}

func bind(world):
	while binding!=Binding.DONE: bind_step(world)

func bind_step(world,budget_usec: int=0) -> bool:
	var deadline=Time.get_ticks_usec()+budget_usec if budget_usec>0 else 0
	match binding:
		Binding.REGISTRY:
			bind_registry(world)
		Binding.LOCKERS:
			for sheet in world.layout.floors:
				if not sheet.finish_step(deadline,fittings): return false
			fittings.clear()
			world.dressing.fit_cabinets()
		Binding.FITTINGS:
			world.display.install(world)
			world.dressing.fit_stores()
			world.game.nav.begin(world.layout.floors)
		Binding.PLANT:
			if not world.game.nav.advance(deadline): return false
			world.layout.direct(world.game.nav)
		Binding.FINISH:
			world.terminals=load("res://scripts/campaign/wall_terminal.gd").install(world.targets,world.game)
			var folder=load("res://scripts/facility_dossier.gd").new()
			world.layout.frames.seal.add_child(folder)
			folder.name="Original"
			folder.build()
			folder.scale=Vector3.ONE*1.27
			folder.rotation=Vector3(-PI*.5,-.063,0.)
			world.labels.archive_box=folder
		Binding.SERVICE:
			load("res://scripts/ward_service.gd").fit(self,world)
			world.checkpoint=load("res://scripts/campaign/safe07_checkpoint.gd").new()
			world.checkpoint.fit(self,world)
			world.imprint=load("res://scripts/campaign/safe07_reprises.gd").new()
			world.imprint.fit(self,world)
		Binding.SECTION:
			world.depth=load("res://scripts/campaign/safe07_vertical.gd").new()
			world.depth.fit(self,world)
		Binding.RECEPTION:
			world.reception_npc=load("res://scripts/staff_avatar.gd").new()
			world.add_child(world.reception_npc)
			world.reception_npc.build(false,0)
			world.reception_npc.global_transform=world.layout.frames.clerk.global_transform
		Binding.THREATS:
			world.spawn_threat_views()
			for controller in $Controllers.get_children(): controller.set_process(true)
		Binding.DONE: return true
	binding+=1
	return binding==Binding.DONE

func bind_registry(world):
	world.layout=$Controllers/Layout
	world.architecture=$Controllers/Surfaces
	world.dressing=$Controllers/Supplies
	world.wing=$Controllers/Relays
	for part in $Controllers.get_children(): part.world=world
	world.dressing.library=world.library
	world.prepare_materials()
	for sheet in $Areas.get_children():
		world.layout.register(sheet)
		for area in sheet.get_node("Targets").get_children():
			var key=String(area.get_meta("interaction"))
			var record={"position":area.global_position,"title":area.get_meta("caption"),"area":area}
			if area.has_meta("reach"): record["reach"]=area.get_meta("reach")
			world.targets[key]=record
	for job in $FacilityTasks.get_children():
		job.global_transform=world.layout.frames[String(job.name)].global_transform
	world.wing.ROUTE_POINTS=world.layout.routes
	world.door_keys=world.doors.keys()
	world.door_keys.sort()

func _ready():
	for controller in $Controllers.get_children(): controller.set_process(false)
	if forward_effects and RenderingServer.get_current_rendering_method()=="forward_plus":
		var atmosphere=$Atmosphere.environment
		atmosphere.ssao_enabled=true
		atmosphere.volumetric_fog_enabled=true
		atmosphere.glow_enabled=true
	if get_parent().get_script()!=load("res://scripts/world.gd"):
		for sheet in $Areas.get_children(): sheet.finish_step()
