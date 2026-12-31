extends Node3D
## Temporary E-01 dogleg. The first elbow and the bridge stay in place.
## Only the inner wall of the stair approach changes while the way is lost.
const Metro=preload("res://scripts/campaign/huaiyin_metro_layout.gd")
var original: MeshInstance3D
var was_visible: bool
var solids=[]
var images={}

# A follower still looking down the second leg must see the leader keep
# walking, not disappear six metres ahead. Only project the rendered rig;
# neither the authoritative capsule nor its network trail moves here.
func present_mate(r,p):
	var c=r.e.c
	var viewer=c.game.local_player
	var path=r.passage
	var image=path.repeat_frame*(p.avatar.global_position-c.ORIGIN)
	var ahead=is_instance_valid(viewer) and path.in_gallery(viewer.global_position-c.ORIGIN,r.half_width) and image.x>=path.seam-.5 and path.in_gallery(image,r.half_width)
	if ahead and not p.perch.active() and not p.downed:
		var entered=not images.has(p)
		if entered: images[p]=p.avatar.rotation.y
		p.avatar.rotation.y=images[p]+PI
		p.avatar.global_position=c.ORIGIN+image
		if entered: p.avatar.reset_physics_interpolation()
	elif images.has(p):
		p.avatar.rotation.y=images[p]
		images.erase(p)
		p.avatar.reset_physics_interpolation()

func open_side(approach: Node3D,turn: Vector3,w: float):
	# The compact map splits the inner face into intervals; the prepared
	# station has a single cut mesh. Select the face spanning this opening.
	for part in approach.get_children():
		if not part is MeshInstance3D or not part.mesh: continue
		var bounds=global_transform.affine_inverse()*part.global_transform*part.get_aabb()
		if bounds.size.x>.24 or bounds.size.y<2. or absf(bounds.position.x-turn.x-w)>.04: continue
		if bounds.position.z>turn.z-w or bounds.end.z<turn.z+w: continue
		original=part
		was_visible=part.visible
		part.hide()
		for body in part.find_children("*","StaticBody3D",true,false):
			solids.append([body,body.collision_layer,body.collision_mask])
			body.collision_layer=0
			body.collision_mask=0
		return

func _exit_tree():
	for p in images:
		if is_instance_valid(p) and is_instance_valid(p.avatar):
			p.avatar.position=Vector3.ZERO
			p.avatar.rotation.y=images[p]
	if is_instance_valid(original): original.visible=was_visible
	for row in solids:
		if not is_instance_valid(row[0]): continue
		row[0].collision_layer=row[1]
		row[0].collision_mask=row[2]

func matching_material(surface: MeshInstance3D,frame: Transform3D) -> Material:
	# These finishes project in station metres. Put each tile joint and
	# stain in the same place in the view on either side of the seam.
	var mat=surface.get_active_material(0)
	if mat is ShaderMaterial and mat.shader in [preload("res://shaders/station_enamel.gdshader"),preload("res://shaders/yellow_line.gdshader")]:
		mat=mat.duplicate()
		mat.set_shader_parameter("gallery_frame",Vector3(-1.,frame.origin.x,frame.origin.z))
	return mat

func build(r,first: Vector3,second: Vector3,frame: Transform3D):
	name="RepeatingServiceGallery"
	var compact=r.e.Space.active(r.e.c)
	var study=r.e.c.map.get_node("Underground/CompactV8Passages" if compact else "Underground/MetroLayoutStudy")
	var approach=study.get_node("metro-service_2" if compact else "StairApproach")
	var w=r.half_width
	open_side(approach,second,w)
	if not original:
		push_error("Missing inside wall at the second service bend")
		return
	var h=3. if compact else 3.1
	var shell=Metro.new()
	var wall=original.get_active_material(0)
	var mid=(first+second)*.5
	shell.box("InnerWall",mid+Vector3(w+.075,h*.5,0),Vector3(.15,h,first.z-second.z-2.*w),wall,true,self)
	# Keep the sightline after the second turn identical to the real
	# westbound gallery, including the open mouth of the following right.
	var image=Node3D.new()
	image.name="SameApproach"
	add_child(image)
	image.transform=frame
	var tile=matching_material(original,frame)
	var floor_mat=matching_material(approach.get_node("Floor"),frame)
	var roof=matching_material(approach.get_node("Roof"),frame)
	var length=r.end.x-first.x
	var run=first+Vector3.RIGHT*(length*.5-w)
	shell.box("Deck",run+Vector3.DOWN*.1,Vector3(length,.2,2.*w),floor_mat,true,image)
	shell.box("Soffit",run+Vector3.UP*(h+.1),Vector3(length,.2,2.*w+.3),roof,true,image)
	var centre=first+Vector3(length*.5,h*.5,0)
	shell.box("OuterWall",centre+Vector3.BACK*(w+.075),Vector3(length+2.*w,h,.15),tile,true,image)
	shell.box("InnerWall",centre+Vector3.FORWARD*(w+.075),Vector3(length-2.*w,h,.15),tile,true,image)
	var depth=2.8
	var mouth=first+Vector3.FORWARD*(w+depth*.5)
	shell.box("Return",first+Vector3(-w,h*.5,-depth*.5),Vector3(.15,h,2.*w+depth),tile,true,image)
	shell.box("Lintel",first+Vector3(0,h-.115,-w),Vector3(2.*w,.23,.15),tile,true,image)
	shell.box("Beyond",mouth+Vector3(w+.075,h*.5,0),Vector3(.15,h,depth),tile,true,image)
	shell.box("Back",mouth+Vector3(0,h*.5,-depth*.5),Vector3(2.*w,h,.15),tile,true,image)
	shell.box("Floor",mouth+Vector3.DOWN*.1,Vector3(2.*w,.2,depth),floor_mat,true,image)
	shell.box("Roof",mouth+Vector3.UP*(h+.1),Vector3(2.*w,.2,depth),roof,true,image)
	if compact: return
	# Reuse the actual reception sign, conduit, running lamps and lintel.
	# Duplicated meshes share the original animated lamp materials.
	for detail in r.e.transfer.gallery_details:
		image.add_child(detail.duplicate())
	for key in ["ServiceLight-27","ServiceLight-27Fixture"]:
		var light=study.get_node_or_null(key)
		if light: image.add_child(light.duplicate())
