extends MultiMeshInstance3D
## A carried carton and its carrier cross the same threshold. Only a crossing
## or a new attachment changes a mesh's receiving layer. Never re-pair lights
## or replace the rig on an idle frame.
const Layers=preload("res://scripts/render_layers.gd")
const CONTACT=preload("res://shaders/ground_contact.gdshader")
const PROP=&"travelling_prop"
const GHOST=&"silent_walkers"
const RUNNERS=&"street_sprinters"
enum { BODY, PARCEL, SOLE, FALLBACK }
var game
var map: Node3D
var home: Node3D
var bounds: AABB
var garage: AABB
var sun: DirectionalLight3D
var interior: int
var marks: Array[Transform3D]=[]
var shapes: Array[int]=[]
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

# The head may be talking to a camera while the live ankles are a step apart.
# Store joint indices on the skeleton: swapping uniforms can swap the rig too.
static func pair(skin: Skeleton3D) -> Vector2i:
	if skin.has_meta("shoe_pair"): return skin.get_meta("shoe_pair")
	var index=Vector2i(-1,-1)
	for i in skin.get_bone_count():
		match preload("res://scripts/actor_motion.gd").tag(skin.get_bone_name(i)):
			"left_foot": index.x=i
			"right_foot": index.y=i
	skin.set_meta("shoe_pair",index)
	return index

# Skeleton3D restores its animation after submitting the modified pose.
# Reading the ankle at frame_pre_draw would leave two standing footprints
# behind the kneeling repairer. Retain the last *local* submitted joints;
# root movement and uniform changes remain independent of animation ticks.
class ContactPose extends RefCounted:
	var joints: Vector2i
	var rest: Array[Basis]=[]
	var feet: Array[Transform3D]=[]
	func _init(skin: Skeleton3D,indices: Vector2i):
		joints=indices
		for side in 2:
			rest.append(skin.get_bone_global_rest(joints[side]).basis.inverse())
			feet.append(Transform3D.IDENTITY)
		sample(skin)
		skin.skeleton_updated.connect(sample.bind(skin))

	func sample(skin: Skeleton3D):
		for side in 2:
			var foot=skin.get_bone_global_pose(joints[side])
			feet[side]=Transform3D(foot.basis*rest[side],foot.origin)

func feet(actor):
	var z=actor.global_basis.z
	var basis=Basis(Vector3.UP,atan2(z.x,z.z))
	var skin: Skeleton3D=actor.skeleton
	if not is_instance_valid(skin) or actor.animation_sleeping:
		patch(actor.global_position,basis,Vector3(1.1,.52,.78),FALLBACK)
		return
	var joints=pair(skin)
	if joints.x<0 or joints.y<0:
		patch(actor.global_position,basis,Vector3(1.1,.52,.78),FALLBACK)
		return
	if not skin.has_meta("contact_pose"):
		skin.set_meta("contact_pose",ContactPose.new(skin,joints))
	var planted: ContactPose=skin.get_meta("contact_pose")
	var frame=skin.global_transform
	var centre=frame*((planted.feet[0].origin+planted.feet[1].origin)*.5)
	centre.y=actor.global_position.y
	patch(centre,basis,Vector3(1.12,.53,.96),BODY)
	var rest_frame=frame.basis.orthonormalized()
	var local=rest_frame.transposed()*basis
	for side in 2:
		var foot=planted.feet[side]
		var ankle=frame*foot.origin
		var toe=rest_frame*foot.basis*local*Basis(Vector3.UP,.105 if side==0 else -.105)
		# When a heel rises the contact moves to the tip and shortens.
		# Project onto the floor; never incline the receiver into a step.
		var pitch=smoothstep(.33,.97,-toe.z.y)
		var at=ankle+toe.z*(.058+.077*pitch)-toe.y*.087
		var flat=Basis(Vector3.UP,atan2(-toe.x.z,toe.x.x))
		patch(at,flat,Vector3(.285,.425,.48-.26*pitch),SOLE)

# The escape takes retain a real flight phase. Their toe base, unlike a
# normal stride, can be level with the floor when the heel is 17 cm up.
# Follow that joint instead of leaving a shadow under the lifted ankle.
func sprint(actor):
	var skin: Skeleton3D=actor.skeleton
	var joints=pair(skin)
	var at=actor.global_position
	var frame=skin.global_transform
	var z=actor.global_basis.z
	patch(at,Basis(Vector3.UP,atan2(z.x,z.z)),Vector3(1.16,.54,1.54),BODY)
	for side in 2:
		var joint=joints[side]
		var ankle=frame*skin.get_bone_global_pose(joint).origin
		var tip=frame*skin.get_bone_global_pose(skin.get_bone_children(joint)[0]).origin
		var axis=tip-ankle
		var tilt=-axis.normalized().y
		var roll=smoothstep(.30,.79,tilt)
		# Clearances from the skinned heel and forefoot across the four
		# fitted takes. Leave the height in world space for the depth test.
		var heel=ankle.y-lerpf(.102,.089,smoothstep(.30,.46,tilt))
		var ball=tip.y-lerpf(.009,.027,smoothstep(.54,.95,tilt))
		var heading=Basis(Vector3.UP,atan2(axis.x,axis.z))
		var seat=ankle.lerp(tip,roll)+heading.z*lerpf(-.018,.045,roll)
		seat.y=minf(heel,ball)
		var length=.31+.135*sin(PI*roll)-.082*roll
		patch(seat,heading,Vector3(.306,.41,length),SOLE)

func patch(at: Vector3,basis: Basis,extent: Vector3,shape: int):
	# One depth-tested batch for both optical eyes and security cameras.
	# No physics queries, separate lights or ground planes per character.
	var patch=Transform3D(global_basis.inverse()*basis.scaled_local(extent),to_local(at))
	if used==marks.size():
		marks.append(patch)
		shapes.append(-1)
		multimesh.set_instance_transform(used,patch)
	elif not marks[used].is_equal_approx(patch):
		marks[used]=patch
		multimesh.set_instance_transform(used,patch)
	if shapes[used]!=shape:
		shapes[used]=shape
		multimesh.set_instance_custom_data(used,Color(float(shape)/3.,0,0))
	used+=1

func sync():
	if not is_visible_in_tree() or not is_instance_valid(sun): return
	var actors=get_tree().get_nodes_in_group("dialogue_actors")
	# An apparition leaves no dialogue target. It still meets the pavement.
	if get_tree().has_group(GHOST): actors.append_array(get_tree().get_nodes_in_group(GHOST))
	var props=get_tree().get_nodes_in_group(PROP)
	var runners=get_tree().get_nodes_in_group(RUNNERS) if get_tree().has_group(RUNNERS) else []
	var count=3*(actors.size()+runners.size())+props.size()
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
		if actor.global_basis.y.length()<1.5 and actor.locomotion!="seated": feet(actor)
	for actor in runners:
		if actor.is_visible_in_tree() and actor.get_viewport()==get_viewport() and map.is_ancestor_of(actor): sprint(actor)
	for prop in props:
		if not prop.is_visible_in_tree() or prop.get_viewport()!=get_viewport() or not map.is_ancestor_of(prop): continue
		route(prop)
		if prop.has_meta("contact_size"):
			var size=prop.get_meta("contact_size")
			var z=prop.global_basis.z
			patch(prop.global_position-Vector3.UP*size.y,Basis(Vector3.UP,atan2(z.x,z.z)),Vector3(size.x,.52,size.z),PARCEL)
	if multimesh.visible_instance_count!=used: multimesh.visible_instance_count=used
