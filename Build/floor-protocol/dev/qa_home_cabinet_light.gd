extends "./qa_home_light_motion.gd"
## Inspect the final interactive cabinet hierarchy, including detached fronts.
var cabinet_metrics=[]
func home_cabinet(rig: Node) -> bool:
	var key=str(rig.get_meta("cabinet_key",""))
	return key.begins_with("cabinet_housea_") or key in ["wardrobe","bath_storage"]
func cabinet_meshes(rig: Node) -> Array:
	var meshes=rig.find_children("*","MeshInstance3D",true,false)
	var source=c.map.get_node_or_null(str(rig.get_meta("source_path","")))
	if source is MeshInstance3D: meshes.append(source)
	return meshes
func render_image():
	for i in 3: await process_frame; RenderingServer.force_draw(false)
	return view.get_texture().get_image()
func cabinet_mask(meshes: Array) -> Array:
	var mat=StandardMaterial3D.new(); mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; mat.albedo_color=Color(1,0,1)
	var overlays=[]
	for mesh in meshes: overlays.append(mesh.material_overlay); mesh.material_overlay=mat
	var img=await render_image(); var pixels=[]
	for y in range(100,800,4):
		for x in range(120,1320,4):
			var color=img.get_pixel(x,y)
			if color.r>.9 and color.b>.9 and color.g<.1: pixels.append(Vector2i(x,y))
	for i in meshes.size(): meshes[i].material_overlay=overlays[i]
	return pixels
func luminance(img: Image,pixels: Array) -> float:
	var value=0.0
	for at in pixels:
		var color=img.get_pixelv(at); value+=color.r*.2126+color.g*.7152+color.b*.0722
	return value/maxi(1,pixels.size())
func capture_cabinet(rig,opened: bool,lighting) -> Dictionary:
	var meshes=cabinet_meshes(rig)
	for i in 60: rig.advance(1.0 if opened else 0.0,1.0/60)
	p.camera.global_position=rig.to_global(Vector3(0,rig.size.y*.72,1.65))
	p.camera.look_at(rig.to_global(Vector3(0,rig.size.y*.55,-rig.size.z*.15))); p.camera.current=true
	var pixels=await cabinet_mask(meshes)
	var result={"key":rig.key,"opened":opened,"samples":pixels.size()}
	for mode in ["night-off","night-on","day-off","day-on"]:
		var night=mode.begins_with("night")
		c.environment.ambient_light_energy=.006 if night else .055
		c.environment.sky.sky_material=c.neighborhood_environment.night_sky if night else c.neighborhood_environment.day_sky
		var sun=c.map.get_node("Sun")
		sun.light_energy=.05 if night else float(c.map.get_meta("day_sun_energy",.46))
		sun.rotation_degrees.x=32 if night else float(c.map.get_meta("day_sun_elevation",-32))
		for window in lighting.windows: window.visible=mode.begins_with("day"); window.light_energy=.42 if window.visible else 0.0
		for row in lighting.fixtures.values(): lighting.present(row,mode.ends_with("on"))
		var img=await render_image(); result[mode]=luminance(img,pixels)
		img.save_webp(output.path_join(rig.key+("-open-" if opened else "-closed-")+mode+".webp"))
	return result
func cabinet_controls():
	var ctl=c.wardrobe.cabinets; var storage=ctl.rig("bath_storage")
	p.position=storage.exit_position(); p.target_pos=p.position; await frames()
	ctl.transact(p.peer_id,"storage_open",storage.key)
	for i in 70: ctl.tick(1.0/60); await physics_frame
	check(ctl.storage_users.get(p.peer_id,"")==storage.key and storage.opening>.98,"actual bathroom storage action still opens the original cabinet")
	ctl.transact(p.peer_id,"storage_close",storage.key)
	for i in 70: ctl.tick(1.0/60); await physics_frame
	check(not ctl.storage_users.has(p.peer_id) and storage.opening<.01,"closing storage still closes its lit doors and drawers")
	var foyer=ctl.rig("cabinet_housea_foyer")
	p.position=foyer.exit_position(); p.target_pos=p.position; p.camera.global_position=p.position+Vector3.UP*1.5; await frames()
	ctl.transact(p.peer_id,"hide",foyer.key)
	for i in 230: ctl.tick(1.0/60); await physics_frame
	check(p.hidden and p.hide_cabinet.get("phase","")=="inside","actual cabinet entry still opens, enters and closes the lit original leaves")
	ctl.transact(p.peer_id,"leave",foyer.key)
	for i in 230: ctl.tick(1.0/60); await physics_frame
	check(not p.hidden and p.collision_mask==9 and p.position.distance_to(foyer.exit_position())<.03,"leaving the cabinet restores control and collision")
func rendering_checks(lighting):
	var probe=OS.get_environment("FLOOR_PROTOCOL_CABINET_PROBE")=="1"
	if not probe: await super.rendering_checks(lighting)
	var rigs=c.map.get_node("Cabinets").get_children().filter(home_cabinet)
	var total=0; var wrong=[]; var emissive=[]; var unshaded=[]; var report=[]
	for rig in rigs:
		var meshes=rig.find_children("*","MeshInstance3D",true,false)
		var box: AABB=lighting.c.map.get_node("Buildings/HouseA").global_transform.affine_inverse()*rig.global_transform*AABB(Vector3(-rig.size.x/2,0,-rig.size.z),rig.size)
		var row={"key":rig.key,"home_bounds":str(box),"meshes":meshes.size(),"drawers":rig.drawers.size(),"leaves":rig.leaves.size(),"layers":[]}
		for mesh in meshes:
			total+=1; row.layers.append(mesh.layers)
			if mesh.layers & 1 or not mesh.layers & lighting.LAYER: wrong.append(str(mesh.get_path()))
			if not mesh.mesh: continue
			for s in mesh.mesh.get_surface_count():
				var mat=mesh.get_active_material(s)
				if mat is BaseMaterial3D:
					if mat.emission_enabled and not (str(mesh.get_parent().name)=="RouterInsideCabinet" and str(mesh.name).begins_with("Status")): emissive.append(str(mesh.get_path()))
					if mat.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED: unshaded.append(str(mesh.get_path()))
				else: unshaded.append(str(mesh.get_path())+":custom")
		report.append(row)
	print("HOME_CABINET_RECEIVERS ",JSON.stringify({"rigs":report,"total":total,"wrong":wrong,"emissive":emissive,"unshaded":unshaded}))
	check(rigs.size()>15 and total>150,"all home cabinet rigs and their generated interiors are inspected after gameplay setup")
	check(wrong.is_empty(),"detached cabinet doors, drawer fronts and interiors receive indoor light without exterior sunlight")
	check(emissive.is_empty() and unshaded.is_empty(),"cabinet surfaces retain lit, non-emissive authored materials")
	var detached=[]
	for rig in rigs: detached.append_array(rig.find_children("*","MeshInstance3D",true,false))
	check(detached.all(func(mesh):return mesh.ignore_occlusion_culling and mesh.visibility_range_begin==0 and mesh.visibility_range_end==0),"moving cabinet parts retain the home's stable visibility settings")
	var outside=c.map.get_node("Cabinets").get_children().filter(func(rig):return not home_cabinet(rig))
	check(outside.size()>20 and outside.all(func(rig):return rig.find_children("*","MeshInstance3D",true,false).all(func(mesh):return not mesh.layers & lighting.LAYER)),"other buildings' cabinets keep their original receiving layers")
	var router=c.wardrobe.cabinets.rig("cabinet_housea_side").get_node("RouterInsideCabinet")
	check(router.get_children().filter(func(node):return str(node.name).begins_with("Status")).all(func(mesh):return mesh.get_active_material(0).emission_enabled),"intentional router status LEDs retain their authored emission")
	var late=MeshInstance3D.new(); late.mesh=BoxMesh.new(); late.name="QA_LateCabinetContent"; router.add_child(late); await frames()
	check(not late.layers & 1 and late.layers & lighting.LAYER and late.ignore_occlusion_culling,"a later cabinet content addition receives indoor light without a scene-wide frame scan")
	late.free()
	var samples=rigs.filter(func(rig):return "chest_drawers" in rig.key)
	var chosen=samples
	chosen.append(c.wardrobe.cabinets.rig("cabinet_housea_kitchen_upper"))
	for rig in chosen:
		for opened in [false,true]:
			var result=await capture_cabinet(rig,opened,lighting); cabinet_metrics.append(result)
			check(result.samples>50,"visible cabinet surface mask: "+rig.key+" open="+str(opened))
			check(result["night-on"]>result["night-off"]*1.5 and result["night-on"]-result["night-off"]>.01,"night lamp visibly lights authored fronts and interiors: "+rig.key+" open="+str(opened))
			check(result["day-on"]>result["day-off"]+.005,"day lamp visibly changes cabinet surfaces: "+rig.key+" open="+str(opened))
			check(result["night-off"]<result["day-off"]*.65,"unlit cabinet is naturally darker at night: "+rig.key+" open="+str(opened))
		for i in 60: rig.advance(0.0,1.0/60)
		check(rig.opening<.01 and rig.drawers.all(func(drawer):return drawer.node.position.is_equal_approx(drawer.rest)),"drawer closing restores authored rest positions: "+rig.key)
		var differences=0
		for step in 4:
			p.camera.global_position=rig.to_global(Vector3(lerpf(-.3,.3,step/3.0),rig.size.y*.72,1.5+step*.25))
			p.camera.look_at(rig.to_global(Vector3(0,rig.size.y*.55,-rig.size.z*.15)))
			view.use_occlusion_culling=true; var actual=await render_image()
			view.use_occlusion_culling=false; var reference=await render_image()
			for y in range(180,820,8):
				for x in range(120,1320,8):
					var delta=actual.get_pixel(x,y)-reference.get_pixel(x,y)
					if maxf(absf(delta.r),maxf(absf(delta.g),absf(delta.b)))>.25: differences+=1
		view.use_occlusion_culling=true
		check(differences<100,"moving cabinet views match geometry with occlusion disabled: "+rig.key)
	if not probe: await cabinet_controls()
	c.environment.ambient_light_energy=.006
	c.neighborhood_environment.update(c)
	for row in lighting.fixtures.values(): row.on=null
	lighting.environment_signature=[]; lighting.shadow_signature=[]; lighting.tick()
	FileAccess.open(output.path_join("cabinet-report.json"),FileAccess.WRITE).store_string(JSON.stringify({"rigs":report,"total":total,"wrong":wrong,"emissive":emissive,"unshaded":unshaded,"luminance":cabinet_metrics},"\t"))
