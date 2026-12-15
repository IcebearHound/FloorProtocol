extends MultiMeshInstance3D
## A carried carton and its carrier cross the same threshold. Only a crossing
## or a new attachment changes a mesh's receiving layer. Never re-pair lights
## or replace the rig on an idle frame.
const Layers=preload("res://scripts/render_layers.gd")
const CONTACT=preload("res://shaders/ground_contact.gdshader")
const PROP=&"travelling_prop"
var game
var map: Node3D
var home: Node3D
var bounds: AABB
var garage: AABB
var sun: DirectionalLight3D
var interior: int
var marks: Array[Transform3D]=[]
var shapes: Array[bool]=[]
var used=0

func install(chapter,house: Node3D,mask: int,lower: AABB):
	name="MovableReceivers"
	game=chapter.game; map=chapter.map; home=house; interior=mask
	bounds=home.get_meta("home_bounds")
	garage=lower
	sun=map.get_node("Sun")
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data=true
	multimesh.mesh=BoxMesh.new()
	multimesh.instance_count=32
	multimesh.visible_instance_count=0
	material_override=ShaderMaterial.new()
	material_override.shader=CONTACT
	material_override.render_priority=preload("res://scripts/render_quality.gd").STREET_AIR_PRIORITY-2
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_meta("optical_only",true)
	map.add_child(self)

func _enter_tree():
	RenderingServer.frame_pre_draw.connect(sync)

func _exit_tree():
	RenderingServer.frame_pre_draw.disconnect(sync)
	if is_instance_valid(sun): sun.light_cull_mask|=4

func sheltered(point: Vector3) -> bool:
	var at=home.to_local(point)
	# The north bay projects beyond the front step and roller shutter.
	# Cut the porch out of the bound, not the occupied part of the bay.
	return garage.has_point(at) or bounds.has_point(at) and (at.y>3.76 or at.x>-.69 or at.z<garage.end.z)

static func receive(part: MeshInstance3D,inside: bool,mask: int):
	if inside and part.layers==1:
		part.set_meta("sheltered_mesh",true)
		Layers.set_mask(part,mask)
	elif not inside and part.has_meta("sheltered_mesh"):
		part.remove_meta("sheltered_mesh")
		if part.layers==mask: Layers.set_mask(part,1)

func route(body: Node3D):
	var inside=sheltered(body.global_position)
	if body.has_meta("sheltered_body")==inside: return
	if inside: body.set_meta("sheltered_body",true)
	else: body.remove_meta("sheltered_body")
	for part in body.find_children("*","MeshInstance3D",true,false):
		receive(part,inside,interior)

func contact(body: Node3D,footprint: Vector3,parcel:=false):
	# One depth-tested batch for both optical eyes and security cameras.
	# No physics queries, separate lights or ground planes per character.
	var at=body.global_position-Vector3.UP*footprint.y
	var z=body.global_basis.z
	var basis=Basis(Vector3.UP,atan2(z.x,z.z))
	var patch=Transform3D(basis.scaled_local(Vector3(footprint.x,.52,footprint.z)),to_local(at))
	if used==marks.size():
		marks.append(patch)
		shapes.append(parcel)
		multimesh.set_instance_transform(used,patch)
		multimesh.set_instance_custom_data(used,Color(float(parcel),0,0))
	elif marks[used]!=patch:
		marks[used]=patch
		multimesh.set_instance_transform(used,patch)
	if shapes[used]!=parcel:
		shapes[used]=parcel
		multimesh.set_instance_custom_data(used,Color(float(parcel),0,0))
	used+=1

func sync():
	if not is_visible_in_tree() or not is_instance_valid(sun): return
	var actors=get_tree().get_nodes_in_group("dialogue_actors")
	var props=get_tree().get_nodes_in_group(PROP)
	var count=actors.size()+props.size()
	if count>multimesh.instance_count:
		multimesh.instance_count=nearest_po2(count)
		marks.clear(); shapes.clear()
	used=0
	var player=game.get("local_player")
	if is_instance_valid(player):
		# Bit 4 keeps the local full body in mirrors/CCTV but out of its own
		# camera. Move the sunlight mask, never that visibility bit.
		var mask=(sun.light_cull_mask & ~4) if sheltered(player.global_position+Vector3.UP*.7) else (sun.light_cull_mask | 4)
		if mask!=sun.light_cull_mask: sun.light_cull_mask=mask
	for actor in actors:
		if not actor.is_visible_in_tree() or actor.get_viewport()!=get_viewport(): continue
		if not is_instance_valid(actor.model) or not actor.model.is_visible_in_tree(): continue
		if not map.is_ancestor_of(actor) and not actor.get_parent() in game.players.values(): continue
		if is_instance_valid(player) and player.avatar==actor: continue
		route(actor)
		if actor.global_basis.y.length()<1.5 and actor.locomotion!="seated": contact(actor,Vector3(1.10,0,.78))
	for prop in props:
		if not prop.is_visible_in_tree() or prop.get_viewport()!=get_viewport() or not map.is_ancestor_of(prop): continue
		route(prop)
		if prop.has_meta("contact_size"): contact(prop,prop.get_meta("contact_size"),true)
	if multimesh.visible_instance_count!=used: multimesh.visible_instance_count=used
