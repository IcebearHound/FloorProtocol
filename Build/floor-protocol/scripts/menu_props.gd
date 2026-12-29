extends Node
## Menu-only physical picking. Real mesh surfaces determine pointer selection;
## the seven main actions also have projected, keyboard-accessible labels.
const LAYER=1 << 19
const SPECS=[
	["new","residential_paper_stack","值班簿","开始调查"],
	["continue","Baked_Node3D_7","封存档案","继续上次调查"],
	["network","residential_desk_phone_with_cable","值班电话","联机值守"],
	["identity","IdentityFrame","身份档案","身份与外观"],
	["modes","TimetableBacking","值班安排表","特别值班"],
	["settings","exploration_Voice_Recorder","收音机","游戏设置"],
	["exit","CorridorEnd","楼层出口","退出游戏"],
	["lamp","residential_circular_desklamp","台灯","关灯"],
	["mug","office_mug","搪瓷杯","拿起杯子"],
	["pen","office_pen","钢笔","签交班表"],
	["clock","office_wall_clock","挂钟","听报时"],
	["tv","TRAPPEDDressing/Static_TRAPPED_CRT_WornCase","旧电视","监控与广播"],
	["chair","office_office_chair_black_alt","值班椅","入座开始调查"],
	["cabinet","office_file_cabinet_large","文件柜","拉开抽屉"],
	["desk","office_desk1_weathered","值班桌","轻敲桌面"],
	["notice","NoticeBoard","本层须知","取下告示"],
	["sign","Baked_Label3D_2","出口灯","检查指示灯"]
]
var stage
var items={}
var selected=""
var lamp_on=true
var busy_until={}
var highlights: ShaderMaterial
var tweens={}
var interactions={}
var colliders=[]
var enabled=true
var lamp_materials=[]
var drawer_open=false
var drawer_tween: Tween
var drawer_parts=[]

func build(owner):
	stage=owner
	highlights=ShaderMaterial.new()
	highlights.shader=preload("res://shaders/menu_highlight.gdshader")
	for spec in SPECS:
		var node=stage.scene.get_node(spec[1])
		var meshes=[]
		_collect(node,meshes)
		if spec[0]=="tv": meshes.append(stage.scene.get_node("TRAPPEDDressing/Static_"))
		if spec[0]=="identity" and stage.scene.has_node("IdentityPaper"): meshes.append(stage.scene.get_node("IdentityPaper"))
		if spec[0]=="notice" and stage.scene.has_node("NoticePaper"): meshes.append(stage.scene.get_node("NoticePaper"))
		var bounds=AABB(); var first=true
		for mesh in meshes:
			if spec[0]=="lamp" and mesh.material_override is StandardMaterial3D and mesh.material_override.emission_enabled:
				mesh.material_override=mesh.material_override.duplicate()
				lamp_materials.append({"material":mesh.material_override,"energy":mesh.material_override.emission_energy_multiplier})
			var world_bounds=mesh.global_transform*mesh.get_aabb()
			bounds=world_bounds if first else bounds.merge(world_bounds); first=false
			var body=StaticBody3D.new(); body.collision_layer=LAYER; body.collision_mask=0
			body.set_meta("menu_prop",spec[0]); mesh.add_child(body); colliders.append(body)
			var shape=CollisionShape3D.new(); shape.shape=preload("res://scripts/prepared_interactions.gd").collision(stage.scene,mesh); body.add_child(shape)
		# Label3D uses a compact box collider for the luminous exit sign.
		if meshes.is_empty():
			var body=StaticBody3D.new(); body.collision_layer=LAYER; body.collision_mask=0
			body.set_meta("menu_prop",spec[0]); node.add_child(body); colliders.append(body)
			var shape=CollisionShape3D.new(); var box=BoxShape3D.new(); box.size=Vector3(1.35,.3,.06); shape.shape=box; body.add_child(shape)
			bounds=AABB(node.global_position-Vector3(.675,.15,.03),box.size)
		items[spec[0]]={"node":node,"meshes":meshes,"title":spec[2],"hint":spec[3],"origin":node.transform,"center":node.to_local(bounds.get_center()),"label_bounds":node.global_transform.affine_inverse()*bounds}
	for name in ["FirstDrawerFront","FirstDrawerHandle","FirstDrawerTray"]:
		var part=items.cabinet.node.find_child(name,true,false)
		drawer_parts.append({"node":part,"closed":part.position,"travel":.36/part.get_parent().global_transform.basis.z.length()})
	set_drawer_open(false,false)
	# Architecture blocks picking objects through solid walls.
	for key in ["BackWall","LeftWall","LowerWall","CorridorRight","CorridorLeft","CorridorEnd"]:
		if key=="CorridorEnd": continue # Already registered as the exit action.
		var mesh=stage.scene.get_node(key)
		var body=StaticBody3D.new(); body.collision_layer=LAYER; body.collision_mask=0; mesh.add_child(body); colliders.append(body)
		var shape=CollisionShape3D.new(); shape.shape=preload("res://scripts/prepared_interactions.gd").collision(stage.scene,mesh); body.add_child(shape)

# The moving hardware is made in the room, not baked into the old shell.
# A slim pick box can cover a key ring or the door as well as its frame.
func add_fixture(key: String,root: Node3D,face: MeshInstance3D,bounds: AABB,title: String,hint: String):
	add_pick_box(key,root,bounds)
	items[key]={"node":root,"meshes":[face],"title":title,"hint":hint,"origin":root.transform,"center":bounds.get_center(),"label_bounds":bounds}

func add_pick_box(key: String,root: Node3D,bounds: AABB):
	var body=StaticBody3D.new(); body.collision_layer=LAYER; body.collision_mask=0
	body.set_meta("menu_prop",key); root.add_child(body); colliders.append(body)
	var shape=CollisionShape3D.new(); var box=BoxShape3D.new()
	box.size=bounds.size; shape.shape=box; shape.position=bounds.get_center()
	body.add_child(shape)

func _collect(node: Node,out: Array):
	if node is MeshInstance3D and node.mesh: out.append(node)
	for child in node.get_children(): _collect(child,out)

func center(key: String) -> Vector3:
	return items[key].node.to_global(items[key].center)

func pick(screen: Vector2) -> String:
	var hit=pick_surface(screen)
	return str(hit.collider.get_meta("menu_prop","")) if not hit.is_empty() else ""

func pick_surface(screen: Vector2) -> Dictionary:
	var start=stage.camera.project_ray_origin(screen)
	var ray=PhysicsRayQueryParameters3D.create(start,start+stage.camera.project_ray_normal(screen)*30.0,LAYER)
	ray.hit_back_faces=true
	return stage.get_world_3d().direct_space_state.intersect_ray(ray)

func drawer_contains(screen: Vector2) -> bool:
	var start=stage.camera.project_ray_origin(screen)
	var ray=PhysicsRayQueryParameters3D.create(start,start+stage.camera.project_ray_normal(screen)*30.0,LAYER)
	ray.hit_back_faces=true
	var hit=stage.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty(): return false
	if hit.collider.get_meta("menu_prop","") in ["identity","modes"]: return true
	for part in drawer_parts:
		if part.node==hit.collider.get_parent() or part.node.is_ancestor_of(hit.collider): return true
	return false

func highlight(key: String):
	if selected==key: return
	if items.has(selected):
		_overlay(items[selected],null)
	selected=key
	# On the glass the highlight is a moving clearing in the condensation.
	if items.has(selected) and selected!="glass":
		_overlay(items[selected],highlights)

func _overlay(item: Dictionary,material: Material):
	for mesh in item.meshes: mesh.material_overlay=material
	if item.has("fittings"): item.fittings.material_overlay=material

func animate(key: String):
	if not items.has(key): return
	# Fixed furniture and wired appliances respond with sound, light or
	# their own moving parts. Never run the loose-object lift on the desk.
	if key in ["desk","lamp","network","tape"]: return
	var data=items[key]; var node=data.node
	if tweens.has(key) and tweens[key].is_valid(): tweens[key].kill()
	var rest=data.origin
	if drawer_open and key in ["identity","modes"]: rest.origin.z+=.36
	node.transform=rest
	var tween=create_tween(); tweens[key]=tween
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var duration=.26
	match key:
		"chair":
			tween.tween_property(node,"position",node.position+Vector3(0,0,.16),.3)
		"pen":
			tween.tween_property(node,"position",node.position+Vector3(.13,.012,0),duration)
		"mug":
			tween.tween_property(node,"position",node.position+Vector3(0,.22,.03),.35)
			tween.tween_interval(.3)
		"new","continue","settings":
			tween.tween_property(node,"position",node.position+Vector3(0,.10,.04),duration)
		"exit","keys":
			tween.tween_interval(.35) # The rack and the far wall stay fixed.
		"cabinet":
			tween.tween_interval(.35) # Drawer movement has its own cancellable tween.
		"tv":
			tween.tween_interval(.35) # Baked casing and screen stay aligned.
		"clock":
			tween.tween_property(node,"rotation:z",node.rotation.z+.025,.12)
			tween.tween_property(node,"rotation:z",node.rotation.z-.018,.14)
		_:
			tween.tween_property(node,"position",node.position+Vector3(0,.007,.007),.12)
	tween.tween_property(node,"transform",rest,.35)

func activate(key: String) -> bool:
	if not items.has(key): return false
	var now=Time.get_ticks_msec()
	if now<int(busy_until.get(key,0)): return false
	busy_until[key]=now+650
	interactions[key]=int(interactions.get(key,0))+1
	if key=="keys": return true
	animate(key)
	var cue="click"
	match key:
		"new","continue","notice","identity","modes": cue="desk_paper"
		"lamp","sign": cue="switch"
		"settings","tape": cue="recorder_arm"
		"network": cue="handset"
		"clock": cue="bell"
		"chair","mug","pen": cue="desk_"+key
		"desk": cue="desk_knock"
		"exit": cue="door"
		"cabinet": return true # The drawer sounds when it really moves.
	stage.game.sound.effect(cue,-19.0)
	if key=="lamp":
		lamp_on=not lamp_on
		items.lamp.hint="关灯" if lamp_on else "开灯"
		for entry in lamp_materials: entry.material.emission_energy_multiplier=entry.energy if lamp_on else 0.0
	return true

# A deliberate return from the curtain ends the launch debounce. animate()
# already cancels the previous tween if the ledger is picked up again.
func rearm_entry():
	for key in ["new","continue","chair"]: busy_until.erase(key)

func reset_motion():
	highlight("")
	for key in tweens:
		if tweens[key].is_valid(): tweens[key].kill()
	for key in items: items[key].node.transform=items[key].origin
	tweens.clear()

func set_active(value: bool):
	if value==enabled: return
	enabled=value
	for body in colliders: body.collision_layer=LAYER if enabled else 0
	if not enabled: reset_motion()
	_sync_document_collision()

func _sync_document_collision():
	for key in ["identity","modes"]:
		for mesh in items[key].meshes:
			for body in mesh.get_children():
				if body is StaticBody3D: body.collision_layer=LAYER if enabled and drawer_open else 0

func set_drawer_open(value: bool,animated: bool=true):
	if animated and value!=drawer_open:
		stage.game.sound.effect("drawer_open" if value else "drawer_close",-19.0)
	drawer_open=value
	if is_instance_valid(drawer_tween): drawer_tween.kill()
	if animated:
		drawer_tween=create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	for part in drawer_parts:
		var target=part.closed+Vector3(0,0,part.travel if value else 0.0)
		if animated: drawer_tween.tween_property(part.node,"position",target,.55)
		else: part.node.position=target
	for key in ["identity","modes"]:
		var node=items[key].node
		var target=items[key].origin.origin+Vector3(0,0,.36 if value else 0.0)
		node.visible=value
		if animated: drawer_tween.tween_property(node,"position",target,.55)
		else: node.position=target
	_sync_document_collision()
