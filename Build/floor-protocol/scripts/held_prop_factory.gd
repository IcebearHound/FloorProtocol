extends RefCounted
## Shared close-up/world meshes for every selectable inventory stack.
# Marker coordinates are in the normalized 20 cm factory-holder frame.
# Grip is an underside surface contact (not a wrist or mesh center); Lens -Z
# is the measured reflector axis. These invisible nodes add no geometry.
const FLASHLIGHT_LENS=Vector3(0,0,-0.099999994)
const FLASHLIGHT_GRIP=Vector3(0,-0.017794117,0.0125)
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Meals=preload("res://scripts/campaign/counter_meals.gd")
const SUPPLIES=preload("res://scripts/storage.gd").ITEMS
const ON_PALM=Meals.MENU+SUPPLIES+["strap","sealed_file","clinic_crate","revival","defibrillator","parts","repair_pliers","tester","wedge","camera","fixed_alarm","radio","spiderbot"]
const Can=preload("res://scripts/campaign/drink_can.gd")
const BOTTLE_GRIP=Catalog.Food.DRINKS+["rattle"]
const SLEEVED=ON_PALM+BOTTLE_GRIP+["flashlight","phone","powerbank","repair_stock","dirty_sheet","returned_coat","cloth","dirty_laundry","clean_laundry","portable_power"]
const MODELS={"flashlight":"exploration/Flashlight","radio":"devices/radio"}
const Gear=preload("res://scripts/campaign/issued_gear.gd")
const Docs=preload("res://scripts/story_document_model.gd")
const Laundry=preload("res://scripts/campaign/household_laundry.gd")
const Coat=preload("res://scripts/laundry_coat.gd")

# Enumerate the actual sources of inventory, not a second lens whitelist.
static func inventory_keys() -> Array:
	var keys={}
	for key in Catalog.DEFINITIONS.keys()+Catalog.Physical.TITLES.keys()+preload("res://scripts/inventory.gd").ORDER+["resident_key","revival"]:
		keys[key]=true
	return keys.keys()

# Width in metres outside the tote. Resize the fabric and its sewn-on
# tag together, never the wrist, the shared mesh or the washer insert.
const BUNDLES={"dirty_laundry":.56,"clean_laundry":.52,"dirty_sheet":.44,"returned_coat":.44,"cloth":.48}

static func carried(key: String,library,bearer=null) -> Node3D:
	var prop=create(key,library)
	if key=="returned_coat": Coat.wear(prop,bearer)
	if BUNDLES.has(key):
		var fit=Vector3.ONE*(BUNDLES[key]/library.bounds(prop).size.x)
		for part in prop.get_children(): part.transform=part.transform.scaled(fit)
	return prop

static func create(key: String,library,number:=0,board_length:=1.58) -> Node3D:
	if Docs.supports(key): return Docs.create(key,library)
	if Gear.supports(key):
		return Gear.create(Gear.kind(key),Catalog.unit(key) if key.ends_with("_key") else "")
	if key in ["dirty_laundry","clean_laundry"]: return Laundry.create(key)
	if key=="case":
		var folder=preload("res://scripts/facility_dossier.gd").new()
		folder.name="Held_case"; folder.build()
		return folder
	# These are inert copies. During the task the original timber and
	# module stay with the scene and its hand controller.
	if key=="window_boards":
		return preload("res://scripts/campaign/five_day_emergency_boards.gd").inspection(library,board_length)
	if key=="well_bypass":
		var unit=preload("res://scripts/campaign/five_day_assets.gd").instantiate("bypass_module")
		unit.get_node("ModuleID").text=("BP-%d"%number if number in [1,2,3] else "")+"\n24V"
		preload("res://scripts/campaign/five_day_bp_face.gd").install(unit)
		return unit
	if key in SUPPLIES:
		var supply=preload("res://scripts/campaign/custody_tray.gd").new()
		supply.name="Held_"+key
		supply.fit(key,library)
		return supply
	if key=="contaminated_parcel": return preload("res://scripts/campaign/quarantine_bundle.gd").new().assemble()
	if key=="dirty_canvas": return preload("res://scripts/campaign/quarantine_bundle.gd").used_sheet()
	if key=="bandage": return preload("res://scripts/campaign/field_clinic.gd").bandage()
	if key=="medicine": return preload("res://scripts/campaign/field_clinic.gd").medicine()
	if key=="water_cargo": return preload("res://scripts/campaign/spring_trio.gd").new().fill()
	if key=="brass_seal": return preload("res://scripts/campaign/brass_seal.gd").make(1,true)
	if key=="sealed_file": return preload("res://scripts/campaign/sealed_file.gd").make()
	if key=="rattle": return preload("res://scripts/campaign/rattle_bottle.gd").make()
	if key in Catalog.Food.CANS: return Can.make(key)
	if key=="water": return preload("res://scripts/campaign/spring_bottle.gd").make()
	if key=="revival": return preload("res://scripts/campaign/echo_charm.gd").make()
	if key=="defibrillator": return preload("res://scripts/campaign/relay_monitor.gd").make()
	if key=="cloth": return preload("res://scripts/linen_bundle.gd").create()
	if key in ["dirty_sheet","returned_coat"]: return Coat.create(key=="returned_coat")
	if key=="powerbank": return preload("res://scripts/powerbank_model.gd").create()
	if key=="drone": return preload("res://scripts/campaign/airlift_rig.gd").airframe()
	if key=="drone_cell": return preload("res://scripts/campaign/airlift_rig.gd").cell()
	var holder=Node3D.new(); holder.name="Held_"+key
	if key=="parcel":
		holder.add_child(preload("res://scripts/campaign/post_carton.gd").aunt(.32))
		return holder
	if key=="spiderbot":
		var model=preload("res://scripts/campaign/service_walker.gd").portable(library)
		holder.add_child(model)
		model.scale=Vector3.ONE*.72
		model.position.y=-.112
		return holder
	if key=="camera":
		preload("res://scripts/campaign/patrol_lens.gd").carry(holder,library)
		return holder
	if key=="repair_pliers":
		var model=preload("res://scripts/campaign/five_day_assets.gd").instantiate("pliers"); holder.add_child(model)
		var bounds=library.bounds(model); model.position=-bounds.get_center()
		return holder
	var physical=preload("res://scripts/campaign/physical_items.gd")
	if key=="repair_stock":
		preload("res://scripts/campaign/workshop_metal.gd").kit(holder); return holder
	if key=="parts":
		preload("res://scripts/campaign/service_fittings.gd").dress("parts",holder)
		return holder
	if key=="pizza":
		var source=preload("res://scripts/campaign/five_day_assets.gd").instantiate("pizza")
		var model=preload("res://scripts/campaign/five_day_pizza_slice.gd").build(source,0); source.free(); close_pizza_cuts(model); model.scale.y*=.4; holder.add_child(model)
		var bounds=library.bounds(model); var factor=.20/maxf(.001,maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z)))
		model.scale*=factor; model.position=-bounds.get_center()*factor; return holder
	if key in Meals.MENU:
		holder.add_child(Meals.serve(key))
		return holder
	if key=="care_water": holder.free(); return create("water",library)
	if physical.ASSETS.has(key):
		var model=preload("res://scripts/campaign/five_day_assets.gd").instantiate(physical.ASSETS[key]); holder.add_child(model)
		if key=="clinic_crate": preload("res://scripts/campaign/post_carton.gd").sterile(model)
		if key in ["well_toolbox","evac_toolbox"]:
			const Chest=preload("res://scripts/campaign/guide_chest.gd")
			var original=library.bounds(model)
			var top=Vector3(original.get_center().x,original.end.y,original.get_center().z)
			var extra=Chest.fit(model,top,original.size,true)
			var grip=MeshInstance3D.new()
			extra.add_child(grip); grip.position=Vector3.UP*.07; grip.mesh=Chest.bar_mesh()
		if key=="fixed_alarm":
			# The wall plate stays with the battery stand, not on the palm.
			model.get_node("WallMount").free()
			model.position=-library.bounds(model).get_center()
			return holder
		if key in ["hatch_bar","hatch_brace"]:
			var spare=key=="hatch_brace"
			var box=library.bounds(model)
			var dims=Vector3(.075,1.25,.075) if spare else Vector3(.065,1.1,.065)
			var fit=dims/box.size
			model.scale*=fit; model.position=-box.get_center()*fit
			preload("res://scripts/campaign/hatch_sleeve.gd").new().fit(holder,spare)
			return holder
		if key=="alley_module":
			# Reuse the actual alley runner. BP-3 belongs to the well.
			preload("res://scripts/campaign/alley_switchgear.gd").new().cartridge(model,false)
			model.position.y=-.047
			return holder
		if key=="replacement_glass":
			# Exact imported side-window geometry and the actual world glass shader.
			var glass=ShaderMaterial.new(); glass.shader=preload("res://shaders/house_window.gdshader")
			model.get_node("OriginalSideWindowPane").material_override=glass
		var bounds=library.bounds(model); var factor=(.24 if key=="strap" else .15 if key=="care_dressing" else .26 if key=="portable_power" else .32)/maxf(.001,maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z)))
		model.scale*=factor; model.position=-bounds.get_center()*factor
		if key=="replacement_glass": preload("res://scripts/campaign/transit_glass.gd").new().pack(holder,library.bounds(model))
		return holder
	if key=="phone":
		preload("res://scripts/campaign/phone_device.gd").build_portable(holder,"PhoneItemScreen")
		return holder
	if MODELS.has(key):
		var model=library.instantiate(MODELS[key]); holder.add_child(model)
		if key=="radio":
			var controls=preload("res://scripts/campaign/radio_controls.gd")
			controls.fit(model); controls.fold(model)
		var bounds=library.bounds(model); var factor=.20/maxf(.001,maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z)))
		model.scale*=factor; model.position=-bounds.get_center()*factor
		if key=="flashlight":
			holder.set_meta("asset_key",MODELS[key])
			preload("res://scripts/campaign/inspection_light.gd").fit(holder,model)
			for spec in [["Lens",FLASHLIGHT_LENS],["Grip",FLASHLIGHT_GRIP]]:
				var marker=Marker3D.new(); marker.name=spec[0]; marker.position=spec[1]; holder.add_child(marker)
		return holder
	# Foreign save IDs must remain recoverable. No shipped item uses this
	# path: the model audit rejects every catalog entry marked unregistered.
	push_warning("Unregistered inventory item: "+key)
	holder.set_meta("unregistered",key)
	var bag=preload("res://scripts/tailor_folds.gd").new()
	var canvas=Color("507275"); var hem=Color("9cb6ac")
	bag.roll(canvas,Vector3.ZERO,Vector3(.218,.048,.162),0.,1.1,hem)
	bag.panel(canvas.lightened(.1),[Vector3(-.096,.02,-.073),Vector3(.096,.02,-.073),Vector3(.071,.027,-.019),Vector3(-.071,.027,-.019)],.006,hem)
	for x in [-.064,.064]: bag.stud(Vector3(x,.028,-.031),.007)
	bag.panel(Color("f0e1bf"),[Vector3(-.068,.026,-.01),Vector3(.068,.026,-.01),Vector3(.068,.023,.051),Vector3(-.068,.023,.051)],.0014,canvas)
	bag.finish(holder,"PropertyPouch")
	Gear.printed(holder,"Property","物 品 暂 存",Vector3(0,29,10),12,Color("2d4448"))
	holder.get_node("Property").rotation.x=-PI*.5
	return holder

# Loose, non-colliding copies on the equipment desks use exactly the
# same grip, case and attachments as the issued item.
static func rest_on(parent: Node3D,library,key: String,at: Vector3,length: float):
	var body=create(key,library)
	var bounds=library.bounds(body)
	var scale_by=length/bounds.size.z
	body.scale*=scale_by
	body.position=at-Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*scale_by
	var asset="exploration/EMF_Detector" if key=="detector" else MODELS[key]
	body.name=asset.replace("/","_")
	body.set_meta("asset_key",asset)
	body.set_meta("normalized_size",bounds.size*scale_by)
	parent.add_child(body)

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

static func close_pizza_cuts(model: Node3D,bitten: float=0.):
	# Finish the two cuts through the original pizza mesh. Original exterior
	# vertices, UVs and material remain; no proxy primitive is substituted.
	for node in model.find_children("*","MeshInstance3D",true,false):
		if node.mesh.has_meta("sealed_cuts"): continue
		var mesh=ArrayMesh.new()
		for surface in node.mesh.get_surface_count():
			var arrays=node.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
			var uvs: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
			var planes=[Vector3(-.414214,0,1),Vector3(-.414214,0,-1)]
			if bitten>0: planes.append(Vector3.LEFT)
			for plane in planes:
				var offset=Vector3.RIGHT*bitten if plane==Vector3.LEFT else Vector3.ZERO
				var normal=plane.normalized(); var tangent=Vector3(-normal.z,0,normal.x)
				var section=PackedVector2Array()
				for point in points:
					if absf(plane.dot(point-offset))<.00001: section.append(Vector2(tangent.dot(point),point.y))
				if section.size()<3: continue
				var hull=Geometry2D.convex_hull(section)
				if hull.size()<4: continue
				hull.resize(hull.size()-1)
				var indices=Geometry2D.triangulate_polygon(hull)
				for triangle in int(indices.size()/3):
					var face=[]
					for corner in 3:
						var at=hull[indices[triangle*3+corner]]; face.append(offset+tangent*at.x+Vector3.UP*at.y)
					if (face[1]-face[0]).cross(face[2]-face[0]).dot(normal)>0: var swap=face[1]; face[1]=face[2]; face[2]=swap
					for point in face:
						points.append(point); normals.append(normal); uvs.append(Vector2(.02+clampf(absf(tangent.dot(point))/.25,0,1)*.035,.1+clampf((point.y+.04)/.08,0,1)*.8))
			var output=[]; output.resize(Mesh.ARRAY_MAX)
			output[Mesh.ARRAY_VERTEX]=points; output[Mesh.ARRAY_NORMAL]=normals; output[Mesh.ARRAY_TEX_UV]=uvs
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,output)
			mesh.surface_set_material(mesh.get_surface_count()-1,node.get_active_material(surface))
		node.mesh=mesh
