extends RefCounted
## GodotGrass / BinbunGrass on the authored soil only; one draw per spatial tile.
const MATERIAL="res://assets/BinbunGrass/src/materials/grass_01/grass_01.tres"
static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_node("GodotGrass"): return
	var root=Node3D.new(); root.name="GodotGrass"; map.add_child(root)
	var material=load(MATERIAL).duplicate(true)
	material.set_shader_parameter("billboard",false); material.set_shader_parameter("alpha_mode",2)
	material.set_shader_parameter("wind_velocity",Vector2(.5,.25))
	var gradient=Gradient.new(); gradient.colors=PackedColorArray([Color("34442a"),Color("6d7540")]); var palette=GradientTexture1D.new(); palette.gradient=gradient
	material.set_shader_parameter("color_gradient",palette)
	var blade=QuadMesh.new(); blade.size=Vector2(.34,.30); blade.center_offset=Vector3(0,.15,0); blade.material=material
	var chunks={}; var rng=RandomNumberGenerator.new(); rng.seed=250925
	for house in ["A02","A03"]:
		var source=map.get_node("Buildings/"+house+"/grass_soil")
		var pose=map.global_transform.affine_inverse()*source.global_transform
		var top=(pose*source.mesh.get_aabb()).end.y
		var faces=source.mesh.get_faces()
		for i in range(0,faces.size(),3):
			var a=pose*faces[i]; var b=pose*faces[i+1]; var c=pose*faces[i+2]
			var cross=(b-a).cross(c-a)
			if cross.length()<.001 or absf(cross.normalized().y)<.96: continue
			# Soil has underside/edges too. Only the top exposed lawn is planted.
			if (a.y+b.y+c.y)/3.0<top-.06: continue
			var count=mini(1800,roundi(cross.length()*.5*13))
			for j in count:
				var u=sqrt(rng.randf()); var v=rng.randf(); var at=a*(1-u)+b*u*(1-v)+c*u*v
				plant(chunks,at,rng)
		for n in map.get_node("Buildings/"+house).get_children():
			if str(n.name).to_lower().begins_with("grass") and n!=source: n.hide()
	var old=map.get_node("Ground/OriginalLawnPatches")
	for source in old.get_children():
		if not source is MeshInstance3D: continue
		var b=map.global_transform.affine_inverse()*source.global_transform*source.mesh.get_aabb()
		for j in mini(1200,roundi(b.size.x*b.size.z*12)):
			plant(chunks,Vector3(rng.randf_range(b.position.x+.16,b.end.x-.16),maxf(.012,b.position.y+.17),rng.randf_range(b.position.z+.16,b.end.z-.16)),rng)
	old.hide()
	var total=0
	for key in chunks:
		var mm=MultiMesh.new(); mm.transform_format=MultiMesh.TRANSFORM_3D; mm.mesh=blade; mm.instance_count=chunks[key].size()
		var origin=Vector3(key.x*6,0,key.y*6)
		for i in mm.instance_count:
			var pose: Transform3D=chunks[key][i]; pose.origin-=origin; mm.set_instance_transform(i,pose)
		var node=MultiMeshInstance3D.new(); node.name="Patch_%s_%s"%[key.x,key.y]; node.multimesh=mm; node.position=origin
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; node.visibility_range_end=38; node.visibility_range_end_margin=5
		root.add_child(node); total+=mm.instance_count
	root.set_meta("source","Library/AssetPack/Scene/assets/BinbunGrass"); root.set_meta("blades",total)
static func plant(chunks: Dictionary,at: Vector3,rng: RandomNumberGenerator):
	var key=Vector2i(floori(at.x/6),floori(at.z/6))
	if not chunks.has(key): chunks[key]=[]
	var scale=Vector3(rng.randf_range(.7,1.2),rng.randf_range(.6,1.25),1)
	chunks[key].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(scale),at))
