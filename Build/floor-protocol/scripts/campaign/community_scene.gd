extends RefCounted

# Roles remain consistent across world actors and the phone portraits.
const OUTFITS={
	"Buildings/Hospital/接诊护士":"cast/psx/Character_24_Female_Doctor",
	"Buildings/Hospital/药师陈姐":"cast/psx/Character_23_Female_Doctor",
	"Buildings/Diner/餐厅老板":"cast/psx/Character_13",
	"Buildings/Laundry/洗衣房店员":"cast/psx/Character_35_Female",
	"Buildings/GasStation/加油站值班员":"cast/psx/Character_09",
	"Buildings/SecurityBooth/门卫老许":"cast/psx/Character_17_Police",
	"Buildings/UtilityRoom/设备管理员":"cast/psx/Character_07",
	"Buildings/AbandonedHouse/旧屋看护人":"cast/psx/Character_31",
	"District/PocketPark/园艺管理员":"cast/psx/Character_10",
	"Buildings/ParcelStation/驿站小方":"cast/psx/Character_08",
}

static func box(parent: Node3D,title: String,at: Vector3,size: Vector3,color: Color) -> MeshInstance3D:
	var n=MeshInstance3D.new(); n.name=title; n.mesh=BoxMesh.new(); n.mesh.size=size
	var m=StandardMaterial3D.new(); m.albedo_color=color; m.roughness=.32; m.metallic=.35
	n.material_override=m; n.position=at; n.ignore_occlusion_culling=true; parent.add_child(n); return n
static func label(parent: Node3D,title: String,at: Vector3,size: int=28):
	var n=Label3D.new(); n.text=title; n.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); n.font_size=size; n.pixel_size=.008; n.position=at; n.modulate=Color("d4f2ee"); parent.add_child(n)
static func apply_geometry(map: Node3D):
	if map.has_meta("community_scene_revision"): return
	map.set_meta("community_scene_revision",1)
	var fence=map.get_node_or_null("Ground/Compound")
	if fence:
		for body in fence.find_children("*","StaticBody3D",true,false): body.set_meta("vault_fence",true)
	var booth=map.get_node_or_null("Buildings/SecurityBooth")
	if not booth: return
	var door=booth.get_node("ServiceDoor")
	# Restore the original front glazing as a fixed panel. The entrance belongs
	# in the side glazing beside the guard, facing the accessible courtyard.
	for child in door.get_children():
		if child is MeshInstance3D:
			child.reparent(booth,true)
			for body in child.find_children("*","StaticBody3D",true,false):
				body.remove_meta("door_key"); body.remove_meta("campaign_target")
	var opening=AABB(booth.to_global(Vector3(-3.56,.09,.15)),Vector3(.34,2.52,1.52))
	var cutter=preload("res://scripts/campaign/security_booth_door.gd").new()
	for mesh in map.get_node("Buildings/A09").get_children():
		if mesh is MeshInstance3D: preload("res://scripts/campaign/vent_geometry_cut.gd").cut(cutter,mesh,opening)
	door.position=Vector3(-3.412,.1,.20)
	door.set_meta("side_entry",true)
	for area in door.get_children():
		if area is Area3D:
			area.position=Vector3(0,1.25,.705)
			for collider in area.get_children():
				if collider is CollisionShape3D:
					collider.shape=collider.shape.duplicate(); collider.shape.size=Vector3(.12,2.5,1.41)
	var leaf=Node3D.new(); leaf.name="SideLeaf"; door.add_child(leaf); leaf.rotation.y=-PI*.5
	var glass=box(leaf,"SafetyGlass",Vector3(.705,1.25,0),Vector3(1.33,2.40,.045),Color(.48,.76,.83,.25))
	glass.material_override.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA; glass.material_override.cull_mode=BaseMaterial3D.CULL_DISABLED
	for x in [.035,1.375]: box(leaf,"Frame",Vector3(x,1.25,0),Vector3(.07,2.5,.08),Color("253b48"))
	for y in [.055,2.445]: box(leaf,"Rail",Vector3(.705,y,0),Vector3(1.41,.08,.08),Color("253b48"))
	for z in [-.10,.10]: box(leaf,"PullHandle",Vector3(1.20,1.28,z),Vector3(.035,.48,.045),Color("ccd9dd"))
	var body=StaticBody3D.new(); body.collision_layer=1; body.set_meta("door_key","service_SecurityBooth_entry"); leaf.add_child(body)
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(1.41,2.5,.08); shape.position=Vector3(.705,1.25,0); body.add_child(shape)
	label(leaf,"推门 · 门卫值守",Vector3(.72,1.7,.04),19)
	var sign=Node3D.new(); sign.name="SideEntrySign"; booth.add_child(sign); sign.position=Vector3(-3.80,2.86,1.48); sign.rotation.y=-PI*.5
	box(sign,"HelpSign",Vector3.ZERO,Vector3(2.7,.48,.14),Color("193e44"))
	label(sign,"保安值守  ·  遇险求助",Vector3(0,0,.085),26)
	var light=OmniLight3D.new(); light.position=Vector3(-4,2.5,1.4); light.light_color=Color("b9ece6"); light.light_energy=1.4; light.omni_range=5; booth.add_child(light)
	booth.get_node("EntryOutside").position=Vector3(-4.2,.16,.905)
	booth.get_node("EntryInside").position=Vector3(-2.55,.16,.905)
	if map.get_meta("layout_revision","")=="huaiyin-v6":
		preload("res://scripts/campaign/huaiyin_court_joins.gd").guard_room(map,booth)
	else:
		booth.get_node("DoorThreshold").position=Vector3(-3.4,.09,.905); booth.get_node("DoorThreshold").rotation.y=PI*.5
		var landing=box(booth,"EntryLanding",Vector3(-2.46,.08,1.65),Vector3(1.75,.12,2.3),Color("777f7d")); landing.create_trimesh_collision()
		box(booth,"SideEntryLanding",Vector3(-3.6,.08,.905),Vector3(1.9,.12,1.6),Color("777f7d")).create_trimesh_collision()
	var guard=booth.get_node("门卫老许"); guard.position=Vector3(-1.55,.16,1.25); guard.rotation.y=-PI*.5
	booth.get_node("Staff").position=guard.position
	for key in ["Interact_records","CivicContact"]:
		var target=booth.get_node(key); target.position=Vector3(-1.95,1.24,1.25); target.set_meta("approach",Vector3(-2.55,.16,1.35))

static func prepare_outfits(map: Node3D) -> Array:
	var steps=[]
	for path in OUTFITS:
		var root=map.get_node_or_null(path)
		if not root: continue
		for actor in root.get_children():
			if actor.has_method("change_appearance"): steps.append(actor.change_appearance.bind(OUTFITS[path],false))
	return steps

static func apply(map: Node3D):
	if map.has_meta("community_scene_revision"): return
	apply_geometry(map)
	for step in prepare_outfits(map): step.call()

static func apply_async(map: Node3D,loading,ticket: int) -> bool:
	if map.has_meta("community_scene_revision"): return true
	apply_geometry(map)
	for step in prepare_outfits(map):
		await loading.get_tree().process_frame
		if ticket!=loading.generation or not is_instance_valid(map) or map.is_queued_for_deletion(): return false
		step.call()
	return ticket==loading.generation
