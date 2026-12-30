extends RefCounted
## Backdrop city only. Resolve its distance layer at the depth of the
## frontmost surface in StreetAir, instead of drawing every facade twice.
## Never modify imported resources or an unbatched / inactive scene.
const EDGE=2048
const HALF=Vector2(EDGE/2.,EDGE/2.)
const HAZE=preload("res://huaiyin_v6/map/backdrop_haze.gdshader")
const Quality=preload("res://scripts/render_quality.gd")
const Brick=preload("res://scripts/campaign/walkup_brick.gd")

static func install(map: Node3D,air: ShaderMaterial):
	if DisplayServer.get_name()=="headless" or not map.global_basis.is_equal_approx(Basis.IDENTITY): return
	var mask=map.get_meta("city_air_mask",null) if map.has_meta("city_air_mask") else null
	if not mask:
		var groups=map.get_meta("city_air_groups",[])
		if groups.is_empty(): return
		mask=make_mask(map,groups)
		if not mask: return
		preload("res://scripts/campaign/horizon_cells.gd").install(map,groups)
		map.set_meta("city_air_mask",mask)
		map.remove_meta("city_air_groups")
	air.set_shader_parameter("urban_roofs",mask)
	air.set_shader_parameter("urban_veil",true)

static func make_mask(map: Node3D,groups: Array) -> Texture2D:
	# One byte per square metre: top of the building in eighths of a
	# metre. Rounding out includes trim but not roads or a taller tower.
	var image=Image.create(EDGE,EDGE,false,Image.FORMAT_R8)
	var facades=[]
	var changes=[]
	var local=map.global_transform.affine_inverse()
	for group in groups:
		var n: MultiMeshInstance3D=group[0]
		if not is_instance_valid(n) or not n.multimesh: return null
		# Material names can repeat across the three different footprints.
		var replace={}
		var from_block=local*n.global_transform
		var batch=n.multimesh
		for i in batch.instance_count:
			var bounds: AABB=(from_block*batch.get_instance_transform(i))*group[2]
			var a=(Vector2(bounds.position.x,bounds.position.z)+HALF).floor()
			var b=(Vector2(bounds.end.x,bounds.end.z)+HALF).ceil()
			var height=ceilf(bounds.end.y*8.)+1.
			if a.x<0 or a.y<0 or b.x>EDGE or b.y>EDGE or height>255 or height<2: return null
			image.fill_rect(Rect2i(Vector2i(a),Vector2i(b-a)),Color(height/255.,0,0))
		for mesh in group[1]:
			for s in mesh.get_surface_count():
				var m=mesh.surface_get_material(s)
				if not replace.has(m):
					if not m is StandardMaterial3D or not m.next_pass is ShaderMaterial or m.next_pass.shader!=HAZE: return null
					# Atlas windows use this pass to turn on after dark. They
					# are a different family, never part of this optimization.
					var atlas=m.next_pass.get_shader_parameter("alpha_texture")
					if atlas and atlas.resource_path.ends_with("_houses.png"): return null
					var face: Material=Brick.clad(n,m)
					if face:
						facades.append(face)
					else:
						face=m.duplicate()
						face.next_pass=null
					if m.resource_name=="MI_Glass": face.render_priority=Quality.STREET_AIR_PRIORITY-1
					replace[m]=face
				changes.append([mesh,s,replace[m]])
	var texture=ImageTexture.create_from_image(image)
	if not texture: return null
	for row in changes: row[0].surface_set_material(row[1],row[2])
	map.set_meta("brick_facades",facades)
	return texture
