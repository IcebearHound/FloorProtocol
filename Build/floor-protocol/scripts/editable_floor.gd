extends Node3D

@export var registry: Dictionary={}
@export var forward_effects: bool=true
@export_multiline var editor_notes="本层须知 / 实际运行地图。Areas 内可编辑墙壁、碰撞、家具、灯光和交互区域。运行 main.tscn 进入游戏。门整体移动请编辑 Door_*；物资箱整体移动请编辑 Supply_*。不要删除交互节点的 interaction 元数据。"

func decode(value):
	if value is NodePath: return get_node(value)
	if value is Dictionary:
		var result={}
		for key in value: result[key]=decode(value[key])
		return result
	if value is Array:
		var result=[]
		for item in value: result.append(decode(item))
		return result
	return value

# Progress belongs to the hidden floor, not the current loading ticket.
# Backing out can suspend binding; a synchronous round packet may finish it.
enum Binding { REGISTRY, LOCKERS, FITTINGS, ANNEXES, FINISH, SERVICE, PLANT, SIGNS, SECTION, RECEPTION, THREATS, DONE }
var binding=Binding.REGISTRY
var _frames: Array=[]
var _joinery: Array=[]
var _reception_spawn: Node3D

func bind(world):
	while binding!=Binding.DONE: bind_step(world)

func bind_step(world,budget_usec: int=0) -> bool:
	match binding:
		Binding.REGISTRY: _bind_registry(world)
		Binding.LOCKERS: world.dressing.upgrade_baked_lockers()
		Binding.FITTINGS: load("res://scripts/campaign/shift_fittings.gd").facility(self)
		Binding.ANNEXES:
			var links=preload("res://scripts/campaign/safe07_annexes.gd").new()
			links.fit(self,world)
			_frames=links.frames
			_bind_fixtures(world)
		Binding.FINISH: load("res://scripts/ward_finish.gd").fit(self,world)
		Binding.SERVICE: load("res://scripts/ward_service.gd").fit(self,world)
		Binding.PLANT:
			# Keep the cursor on this staged floor. After a Back/Start, or
			# if a round packet finishes binding, never replay a built room.
			var until=Time.get_ticks_usec()+budget_usec
			if _joinery.is_empty():
				_joinery=preload("res://scripts/campaign/safe07_plant.gd").install_steps(self,_frames)
			while not _joinery.is_empty():
				_joinery.pop_front().call()
				if budget_usec>0 and not _joinery.is_empty() and Time.get_ticks_usec()>=until:
					return false
			_frames=[]
		Binding.SIGNS: load("res://scripts/campaign/safe07_floor_print.gd").fit(self,world.dressing,world.labels)
		Binding.SECTION:
			world.depth=preload("res://scripts/campaign/safe07_vertical.gd").new()
			world.depth.fit(self,world)
			world.terminals=preload("res://scripts/campaign/wall_terminal.gd").install(world.targets,world.game)
		Binding.RECEPTION:
			world.reception_npc=load("res://scripts/staff_avatar.gd").new()
			world.add_child(world.reception_npc)
			world.reception_npc.build(false,0)
			world.reception_npc.global_transform=_reception_spawn.global_transform
			_reception_spawn=null
		Binding.THREATS: world.spawn_threat_views()
		Binding.DONE: return true
	binding+=1
	return binding==Binding.DONE

func _bind_registry(world):
	var data=decode(registry)
	for key in ["mats","targets","doors","fixtures","labels","layout","architecture","dressing","wing"]: world.set(key,data[key])
	world.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	world.library.instances=registry.asset_counts
	for part in [world.layout,world.architecture,world.dressing,world.wing]: part.world=world
	world.dressing.library=world.library
	world.architecture.surfaces=data.surfaces
	for key in data.layout_data:
		if world.layout.get(key) is Array: world.layout.get(key).assign(data.layout_data[key])
		else: world.layout.set(key,data.layout_data[key])
	world.wing.ROUTE_POINTS=world.layout.routes
	world.order_labels=data.get("order_labels",{})
	for key in data.dressing_data: world.dressing.set(key,data.dressing_data[key])
	world.dressing.upgrade_recordings()
	for key in world.targets:
		var target=world.targets[key]
		var delta=target.area.global_position-target.position
		target.position=target.area.global_position
		if target.has("inside"): target.inside+=delta
	_reception_spawn=data.reception_spawn

func _bind_fixtures(world):
	for portal in world.layout.portals:
		var door=world.doors[portal.key]
		portal.pos=door.root.global_position
		portal.angle=door.root.global_rotation.y
		portal.normal=Vector2(cos(portal.angle),-sin(portal.angle))
	# Designer-adjusted fixture energy/color/position are the runtime defaults.
	var compatibility=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	for i in range(world.fixtures.size()):
		var fixture=world.fixtures[i]; var light=fixture.light
		fixture.pos=light.global_position+Vector3(0,.27,0)
		fixture.base=light.light_energy; fixture.color=light.light_color
		light.shadow_enabled=i in ([0,6] if compatibility else [0,3,6,12,20,26])
		light.omni_shadow_mode=OmniLight3D.SHADOW_CUBE if compatibility else OmniLight3D.SHADOW_DUAL_PARABOLOID

func _ready():
	if registry.is_empty(): return
	# Load sign fonts on the main thread, not inside the threaded scene parse.
	load("res://scripts/horror_typography.gd").apply_scene_signs(self,"floor")
	# Store renderer-neutral resources; enable advanced effects only after load.
	# Otherwise loading the scene itself warns before Compatibility can disable them.
	if has_node("Atmosphere") and forward_effects and RenderingServer.get_current_rendering_method()=="forward_plus":
		var environment=get_node("Atmosphere").environment
		environment.ssao_enabled=true
		environment.volumetric_fog_enabled=true
		environment.glow_enabled=true
	# Opening this scene alone is also safe; the main game binds the controllers.
	for path in ["layout","architecture","dressing","wing"]:
		if registry.has(path): get_node(registry[path]).set_process(false)
	if get_parent().get_script()==load("res://scripts/world.gd"):
		for path in ["layout","architecture","dressing","wing"]: get_node(registry[path]).set_process(true)
	else:
		var preview=decode(registry.dressing_data)
		preview.stock_plates={}
		load("res://scripts/campaign/safe07_floor_print.gd").fit(self,preview,decode(registry.labels))
		preload("res://scripts/campaign/wall_returns.gd").fit(get_node("Areas/corridor/Walls"))
		var targets=decode(registry.targets)
		if has_node("FacilityTasks"):
			for job in get_node("FacilityTasks").get_children():
				targets[str(job.name)]={"area":job.get_node("Interaction")}
		preload("res://scripts/campaign/wall_terminal.gd").install(targets)
