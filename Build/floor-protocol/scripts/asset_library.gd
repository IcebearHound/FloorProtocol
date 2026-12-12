extends RefCounted

var manifest: Dictionary
static var cache: Dictionary = {}
var instances: Dictionary = {}
# Avatar helpers are short-lived; keep shared source scenes and derived
# materials alive across same-frame despawn/respawn and renderer updates.
static var material_cache: Dictionary = {}
static var manifest_cache: Dictionary = {}

func _init():
	if manifest_cache.is_empty():
		manifest_cache=JSON.parse_string(FileAccess.get_file_as_string("res://assets/library/manifest.json"))
		for part in ["radio","key","lock","knife"]:
			manifest_cache.models["horror/"+part]=manifest_cache.models["horror/HorrorKit-2.0"]
	manifest=manifest_cache

func bounds(node: Node3D, transform_in: Transform3D=Transform3D.IDENTITY) -> AABB:
	var xform=transform_in*node.transform
	var result=AABB()
	if node is MeshInstance3D and node.mesh:
		result=xform*node.mesh.get_aabb()
	for child in node.get_children():
		if child is Node3D:
			var child_box=bounds(child,xform)
			if child_box.size.length_squared()>0:
				result=child_box if result.size.length_squared()==0 else result.merge(child_box)
	return result

func instantiate(key: String,authored_source: bool=false) -> Node3D:
	if not manifest.models.has(key):
		push_error("Missing asset key: "+key)
		return Node3D.new()
	var source_key=key if authored_source else manifest.get("map_replacements",{}).get(key,key)
	# Aliases and map replacements resolve to the same immutable source scene.
	# Filtering and material overrides still happen independently per instance.
	var cache_key=str(manifest.models[source_key])
	if not cache.has(cache_key): cache[cache_key]=load(manifest.models[source_key])
	var res=cache[cache_key]
	var model: Node3D
	if res is PackedScene: model=res.instantiate()
	elif res is Mesh:
		model=MeshInstance3D.new()
		model.mesh=res
	else: return Node3D.new()
	if key.begins_with("metro/"):
		var selected=manifest.metro_nodes[key.get_slice("/",1)]
		for child in model.get_children():
			if not selected.any(func(n): return str(n).replace(".","_")==str(child.name).replace(".","_")):
				model.remove_child(child); child.free()
	if key.begins_with("cast/frankie/"):
		var selected="Armature_001" if "lost arm" in key else "Armature_002" if "part 1" in key else "Armature"
		for child in model.get_children():
			if str(child.name).begins_with("Armature") and str(child.name).replace(".","_")!=selected:
				model.remove_child(child)
				child.queue_free()
			elif child is MeshInstance3D:
				model.remove_child(child)
				child.queue_free()
	if key.begins_with("horror/") and key!="horror/HorrorKit-2.0" and source_key.begins_with("horror/"):
		var prefix=key.split("/")[-1].to_lower()
		for child in model.get_children():
			if not str(child.name).to_lower().begins_with(prefix):
				model.remove_child(child)
				child.free()
		# A filtered kit is a new hierarchy, not an instance of the complete
		# source scene. Otherwise PackedScene restores the removed siblings.
		model.scene_file_path=""
	# Imported source scenes can contain their own cameras and lights.
	clean(model,key)
	return model

# In 4.9-dev, an imported Skin can keep all its weights but lose the
# implicit ".." path. Only restore a direct parent rig; never guess among
# siblings or replace an authored path.
static func bind_parent_skin(mesh: MeshInstance3D):
	if mesh.skin and mesh.skeleton.is_empty() and mesh.get_parent() is Skeleton3D:
		mesh.skeleton=NodePath("..")

func clean(node: Node,key: String):
	for child in node.get_children():
		if key=="neighborhood/jacob" and str(child.name) in ["Rocks","Ground","Grass","JacobOutline"]:
			node.remove_child(child); child.queue_free(); continue
		if child is Camera3D or child is Light3D:
			child.queue_free()
		else: clean(child,key)
	if node is MeshInstance3D and node.mesh:
		bind_parent_skin(node)
		if DisplayServer.get_name()=="headless": return
		if key=="district/CopyPaperBox":
			var material_key="fitting/CopyPaperBox"
			if not material_cache.has(material_key):
				var mat=StandardMaterial3D.new(); var path="res://assets/library/district/fittings/CopyPaperBox/CopyPaperBox"
				mat.albedo_texture=load(path+"_Base_Color.png"); mat.normal_enabled=true; mat.normal_texture=load(path+"_Normal_OpenGL.png")
				mat.roughness_texture=load(path+"_Roughness.png"); mat.roughness=1
				mat.ao_enabled=true; mat.ao_texture=load(path+"_Mixed_AO.png")
				mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				material_cache[material_key]=mat
			node.material_override=material_cache[material_key]
		node.gi_mode=GeometryInstance3D.GI_MODE_STATIC
		for i in range(node.mesh.get_surface_count()):
			var source=node.get_active_material(i)
			if source is StandardMaterial3D:
				var material_key=str(source.get_instance_id())+":"+key
				if material_cache.has(material_key):
					node.set_surface_override_material(i,material_cache[material_key])
					continue
				if key=="neighborhood/jacob":
					var fixed=source.duplicate()
					if source.resource_name=="Jacob_Body": fixed.albedo_texture=load("res://assets/library/neighborhood/jacob/textures/T_JacobColor.png"); fixed.albedo_color=Color.WHITE
					elif source.resource_name=="Jacob_PropsAtlas": fixed.albedo_texture=load("res://assets/library/neighborhood/jacob/textures/T_PropsAtlas.png"); fixed.albedo_color=Color.WHITE
					elif source.resource_name=="Outline": fixed.albedo_color=Color("171c1f"); fixed.cull_mode=BaseMaterial3D.CULL_FRONT
					fixed.metallic=0; fixed.roughness=.85; node.set_surface_override_material(i,fixed)
					material_cache[material_key]=fixed; continue
				var m=source.duplicate()
				m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				m.roughness=maxf(m.roughness,.64)
				if key.begins_with("cast/"):
					m.emission_enabled=false
					m.shading_mode=BaseMaterial3D.SHADING_MODE_PER_PIXEL
					var mappings=manifest.get("surface_overrides",{}).get(key,{})
					if mappings.has(source.resource_name): m.albedo_texture=load(mappings[source.resource_name])
				if key.begins_with("scifi/"): m.albedo_color=Color(.7,.72,.67)
				if key.begins_with("haunted/") or manifest.get("map_replacements",{}).has(key):
					m.emission_enabled=false
					m.albedo_color=Color(.78,.74,.67)
					m.cull_mode=BaseMaterial3D.CULL_DISABLED

				if key.begins_with("characters/") or key.begins_with("cast/") or key.begins_with("exploration/"):
					if not m.albedo_texture:
						var texture_path=manifest.get("material_overrides",{}).get(key,"")
						if texture_path!="": m.albedo_texture=load(texture_path)
				node.set_surface_override_material(i,m)
				material_cache[material_key]=m

func place(parent: Node3D,key: String,pos: Vector3,dimension: float=1.0,axis: int=1,rot: float=0.0,solid: bool=false) -> Node3D:
	var root=Node3D.new()
	root.name=key.replace("/","_")
	parent.add_child(root)
	var model=instantiate(key)
	root.add_child(model)
	var b=bounds(model)
	var extent=b.size[axis] if axis>=0 else maxf(b.size.x,maxf(b.size.y,b.size.z))
	var factor=dimension/maxf(extent,.001)
	model.scale*=factor
	model.position-=Vector3(b.get_center().x,b.position.y,b.get_center().z)*factor
	root.position=pos
	root.rotation.y=rot
	root.set_meta("asset_key",manifest.get("map_replacements",{}).get(key,key))
	root.set_meta("normalized_size",b.size*factor)
	instances[key]=int(instances.get(key,0))+1
	if solid:
		var body=StaticBody3D.new()
		body.collision_layer=1
		body.collision_mask=2
		var collider=CollisionShape3D.new()
		var shape=BoxShape3D.new()
		shape.size=b.size*factor
		shape.size.x=maxf(.05,shape.size.x)
		shape.size.z=maxf(.05,shape.size.z)
		collider.shape=shape
		collider.position.y=shape.size.y*.5
		body.add_child(collider)
		root.add_child(body)
	return root
