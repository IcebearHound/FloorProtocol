extends RefCounted
## Shared close-up/world meshes for every selectable inventory stack.
# Marker coordinates are in the normalized 20 cm factory-holder frame.
# Grip is an underside surface contact (not a wrist or mesh center); Lens -Z
# is the measured reflector axis. These invisible nodes add no geometry.
const FLASHLIGHT_LENS=Vector3(0,0,-0.099999994)
const FLASHLIGHT_GRIP=Vector3(0,-0.017794117,0.0125)
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const MODELS={"flashlight":"exploration/Flashlight","fuse":"scifi/Prop_HealthPack_Tube","tapes":"exploration/Voice_Recorder","spiderbot":"neighborhood/spiderbot","water":"survival/WaterBottle","camera":"exploration/Photo_Camera","radio":"devices/radio",
	"aid":"scifi/Prop_HealthPack","bandage":"survival/Bandage","medicine":"scifi/Prop_HealthPack_Tube","defibrillator":"scifi/Prop_HealthPack",
	"battery":"survival/Battery","parcel":"district/FileBox","water_cargo":"office/water_cooler_bottle"}
static func create(key: String,library) -> Node3D:
	if preload("res://scripts/story_document_model.gd").supports(key): return preload("res://scripts/story_document_model.gd").create(key,library)
	if key=="powerbank": return preload("res://scripts/powerbank_model.gd").create()
	var holder=Node3D.new(); holder.name="Held_"+key
	if key=="repair_pliers":
		var model=preload("res://scripts/campaign/five_day_assets.gd").instantiate("pliers"); holder.add_child(model)
		var bounds=library.bounds(model); model.position=-bounds.get_center()
		return holder
	var physical=preload("res://scripts/campaign/physical_items.gd")
	if key=="parts":
		# Repair stock is the same hardware used by the world task, not a battery.
		var model=preload("res://scripts/campaign/five_day_assets.gd").instantiate("frame_bolt"); holder.add_child(model)
		var bounds=library.bounds(model); var factor=.20/maxf(.001,bounds.size.length())
		model.scale*=factor; model.position=-bounds.get_center()*factor; return holder
	if key=="pizza":
		var source=preload("res://scripts/campaign/five_day_assets.gd").instantiate("pizza")
		var model=preload("res://scripts/campaign/five_day_pizza_slice.gd").build(source,0); source.free(); close_pizza_cuts(model); model.scale.y*=.4; holder.add_child(model)
		var bounds=library.bounds(model); var factor=.20/maxf(.001,maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z)))
		model.scale*=factor; model.position=-bounds.get_center()*factor; return holder
	if Catalog.Food.DEFINITIONS.get(key,{}).has("sprite"):
		# Share the exact food artwork with the inventory and consumption view.
		var dish=Sprite3D.new(); dish.name="Food_"+key; dish.texture=Catalog.icon(key)
		dish.pixel_size=.0022; dish.billboard=BaseMaterial3D.BILLBOARD_ENABLED; dish.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
		holder.add_child(dish); return holder
	if key.ends_with("_key"):
		var model=library.instantiate("scifi/Prop_KeyCard"); holder.add_child(model)
		var bounds=library.bounds(model); var factor=.23/maxf(.001,maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z)))
		model.scale*=factor; model.position=-bounds.get_center()*factor; return holder
	if key=="care_water": holder.free(); return create("water",library)
	if physical.ASSETS.has(key):
		var model=preload("res://scripts/campaign/five_day_assets.gd").instantiate(physical.ASSETS[key]); holder.add_child(model)
		if key=="replacement_glass":
			# Exact imported side-window geometry and the actual world glass shader.
			var glass=ShaderMaterial.new(); glass.shader=preload("res://shaders/house_window.gdshader")
			model.get_node("OriginalSideWindowPane").material_override=glass
		var bounds=library.bounds(model); var factor=(.24 if key=="strap" else .32)/maxf(.001,maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z)))
		model.scale*=factor; model.position=-bounds.get_center()*factor; return holder
	if key=="phone":
		var body=Node3D.new(); body.scale=Vector3.ONE*.028; holder.add_child(body)
		preload("res://scripts/campaign/phone_device.gd").build_handset(body)
		var screen=MeshInstance3D.new(); screen.name="PhoneItemScreen"; var quad=QuadMesh.new(); quad.size=Vector2(.118,.118); screen.mesh=quad; screen.position=Vector3(0,.025,.0085)
		var mat=StandardMaterial3D.new(); mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; mat.albedo_color=Color("191c22"); mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST; screen.material_override=mat; holder.add_child(screen)
		return holder
	if MODELS.has(key):
		var model=library.instantiate(MODELS[key]); holder.add_child(model)
		var bounds=library.bounds(model); var factor=.20/maxf(.001,maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z)))
		model.scale*=factor; model.position=-bounds.get_center()*factor
		if key=="flashlight":
			holder.set_meta("asset_key",MODELS[key])
			for spec in [["Lens",FLASHLIGHT_LENS],["Grip",FLASHLIGHT_GRIP]]:
				var marker=Marker3D.new(); marker.name=spec[0]; marker.position=spec[1]; holder.add_child(marker)
		return holder
	var solid=MeshInstance3D.new(); var block=BoxMesh.new(); block.size=Vector3(.18,.13,.065); solid.mesh=block
	var body=StandardMaterial3D.new(); body.albedo_color=Color("d2b185") if key in ["dirty_laundry","clean_laundry","parcel"] else Color("e0e1df"); body.roughness=.8; solid.material_override=body; holder.add_child(solid)
	var label=MeshInstance3D.new(); var face=QuadMesh.new(); face.size=Vector2(.13,.10); label.mesh=face; label.position.z=.034
	var print_material=StandardMaterial3D.new(); print_material.albedo_texture=Catalog.icon(key); print_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA; print_material.cull_mode=BaseMaterial3D.CULL_DISABLED; label.material_override=print_material; holder.add_child(label)
	return holder

static func marker_transform(holder: Node3D,marker_name: String) -> Transform3D:
	# Preserve every nested affine transform, including model scale. This also
	# works before entering a World3D and never subtracts global coordinates.
	var marker=holder.find_child(marker_name,true,false) as Marker3D
	assert(marker!=null,"Missing held-prop marker: "+marker_name)
	var result=marker.transform; var parent=marker.get_parent()
	while parent!=holder:
		assert(parent is Node3D,"Marker must descend from holder")
		result=parent.transform*result; parent=parent.get_parent()
	return result

static func at_grip(holder: Node3D,item_basis: Basis,contact: Vector3) -> Transform3D:
	var grip=marker_transform(holder,"Grip")
	# All three coordinates of the complete holder-to-Grip transform matter.
	return Transform3D(item_basis,contact-item_basis*grip.origin)

static func close_pizza_cuts(model: Node3D):
	# Finish the two cuts through the original pizza mesh. Original exterior
	# vertices, UVs and material remain; no proxy primitive is substituted.
	for node in model.find_children("*","MeshInstance3D",true,false):
		var mesh=ArrayMesh.new()
		for surface in node.mesh.get_surface_count():
			var arrays=node.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
			var uvs: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
			for plane in [Vector3(-.414214,0,1),Vector3(-.414214,0,-1)]:
				var normal=plane.normalized(); var tangent=Vector3(-normal.z,0,normal.x)
				var section=PackedVector2Array()
				for point in points:
					if absf(plane.dot(point))<.00001: section.append(Vector2(tangent.dot(point),point.y))
				if section.size()<3: continue
				var hull=Geometry2D.convex_hull(section)
				if hull.size()<4: continue
				hull.resize(hull.size()-1)
				var indices=Geometry2D.triangulate_polygon(hull)
				for triangle in int(indices.size()/3):
					var face=[]
					for corner in 3:
						var at=hull[indices[triangle*3+corner]]; face.append(tangent*at.x+Vector3.UP*at.y)
					if (face[1]-face[0]).cross(face[2]-face[0]).dot(normal)>0: var swap=face[1]; face[1]=face[2]; face[2]=swap
					for point in face:
						points.append(point); normals.append(normal); uvs.append(Vector2(.02+clampf(absf(tangent.dot(point))/.25,0,1)*.035,.1+clampf((point.y+.04)/.08,0,1)*.8))
			var output=[]; output.resize(Mesh.ARRAY_MAX)
			output[Mesh.ARRAY_VERTEX]=points; output[Mesh.ARRAY_NORMAL]=normals; output[Mesh.ARRAY_TEX_UV]=uvs
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,output)
			mesh.surface_set_material(mesh.get_surface_count()-1,node.get_active_material(surface))
		node.mesh=mesh
