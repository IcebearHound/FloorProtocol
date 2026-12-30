extends "./qa_residential_finish.gd"
## --script res://dev/qa_apartment_finish.gd, same disposable profile and
## game options as qa_residential_finish. Headless skips only the captures.
const Glaze=preload("res://shaders/apartment_glaze.gdshader")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const VIEWS=[
	["sill-return",Vector3(-3.91,1.64,14.92),Vector3(-2.52,1.59,13.31),59],
	["south-wash",Vector3(-8.24,1.66,29.6),Vector3(.59,11.8,13.48),68],
	["a01-rain-corner",Vector3(15.6,1.67,24.2),Vector3(3.27,12.,13.5),69],
	["a01-drying",Vector3(-4.,1.69,21.76),Vector3(-6.08,9.5,14.41),59],
	["a01-inside-slider",Vector3(-7.87,5.64,11.74),Vector3(-8.97,5.71,14.85),68],
	["east-stair",Vector3(19.82,2.83,4.22),Vector3(10.48,7.6,-2.974),63],
	["overrun",Vector3(55.,15.,52.),Vector3(0.,18.9,1.2),39],
	["apartment-horizon",Vector3(108.,23.,35.),Vector3(2.9,15.,3.7),28],
	["front",Vector3(6.18,1.74,19.15),Vector3(6.095,2.12,13.3),55],
	["street",Vector3(2.61,1.64,17.61),Vector3(5.82,1.82,13.6),64],
	["lobby",Vector3(6.22,1.66,10.05),Vector3(4.83,1.33,13.2),69],
	["post",Vector3(3.416,1.57,11.373),Vector3(3.,1.22,13.15),52],
	["board",Vector3(5.31,1.65,11.68),Vector3(5.829,1.74,9.05),62],
	["inside",Vector3(6.1,1.67,13.85),Vector3(3.45,1.39,9.11),63],
	["water",Vector3(5.49,1.7,12.3),Vector3(9.3,1.32,10.96),62],
	["corridor",Vector3(-.183,1.655,11.367),Vector3(-.26,1.351,5.1),60],
	["101",Vector3(.68,1.65,.83),Vector3(-2,1.43,.17),63],
	["match",Vector3(-.34,1.5,3.46),Vector3(-1.88,.88,.77),64],
	["102",Vector3(.917,1.66,7.79),Vector3(-2,1.39,7.03),65],
	["103",Vector3(-1.57,1.65,5.78),Vector3(1.16,1.33,6.71),65],
	["104",Vector3(5.38,1.66,-3.3),Vector3(4.8,1.43,-7.04),59],
	["lock",Vector3(-1.1,1.46,-.27),Vector3(-2,1.25,-.53),52],
	["reverse",Vector3(-4.32,1.65,.27),Vector3(-2,1.26,-.041),69],
	["lift",Vector3(2.05,1.65,1.68),Vector3(1.16,1.43,-3.09),55],
	["stairs",Vector3(5.61,1.67,2.36),Vector3(7.03,1.56,-2.74),63],
	["turn",Vector3(7.51,2.74,-2.07),Vector3(8.52,3.02,-5.82),66],
	["up",Vector3(8.31,3.61,-5.06),Vector3(9.27,4.32,-.368),65],
	["window",Vector3(7.62,3.19,-3.89),Vector3(10.27,3.23,-2.612),61],
	["201",Vector3(.82,5.67,-.78),Vector3(-2,5.36,.12),62],
	["202",Vector3(.72,5.66,7.45),Vector3(-2,5.36,7.13),65],
	["hall2",Vector3(-.68,5.66,3.26),Vector3(-.7,5.32,7.78),68],
	["reserve",Vector3(-4.62,9.65,1.28),Vector3(1.88,9.3,-3.46),66],
	["top",Vector3(5.62,25.74,2.13),Vector3(8.64,25.1,-2.8),64],
	["room",Vector3(-2.87,1.65,2.29),Vector3(-9,1.32,-1),63],
	["wash",Vector3(-4.25,1.67,-1.175),Vector3(-3.37,1.34,-4),68],
	["kitchen",Vector3(-5.54,1.64,-.38),Vector3(-5.16,1.12,3.21),59],
]
var lift: Node3D

func check_elevations():
	var kit=apartments.get_node("Casements")
	var frames=kit.get_node("Reveals").multimesh
	var distance=kit.get_node("Distance")
	var originals={}
	for pane in apartments.find_children("*","MeshInstance3D",true,false):
		if not pane.has_meta("apartment_window"): continue
		var at=apartments.to_local(pane.global_position)
		var safe=pane.find_children("*","CollisionShape3D",true,false).any(func(s): return not s.disabled)
		if not pane.visible and safe: originals[Vector3i((at*1000.).round())]=pane
	var count=0
	var planes=kit.find_children("Glass*","MultiMeshInstance3D",false,false)
	var coplanar=true
	for group in planes:
		var first=group.multimesh.get_instance_transform(0)
		for i in group.multimesh.instance_count:
			var xf=group.multimesh.get_instance_transform(i)
			if first.basis.z.dot(xf.basis.z)<.999 or absf(first.basis.z.dot(xf.origin-first.origin))>.001:
				coplanar=false
			var key=Vector3i((xf.origin*1000.).round())
			if not originals.has(key): continue
			var inward=originals[key].global_basis.z
			if inward.dot(apartments.global_basis*xf.basis.z)<-.999:
				count+=1
				originals.erase(key)
	check(planes.size()==12 and count==223 and originals.is_empty(),"12 coplanar batches match the 223 protected openings")
	check(coplanar,"all panes within each batch share one oriented wall plane to 1 mm")
	var joined=frames.instance_count==223 and distance.multimesh.instance_count==223
	if joined:
		for i in frames.instance_count:
			var seat=frames.get_instance_transform(i)
			var insert=distance.multimesh.get_instance_transform(i)
			if (seat.origin-insert.origin).distance_to(seat.basis.z*.256)>.001: joined=false
	var surface=frames.mesh.get("_surfaces")[0]
	check(joined and surface.has("lods") and surface.lods[1].size()<surface.index_data.size()/2,"full-depth frame with lighter projection and aligned far insert")
	check(kit.get_children().all(func(g):return g.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and g.get_child_count()==0)
		and distance.visibility_range_begin<30. and distance.visibility_range_end>=350. and apartments.get_node("LiftOverrun").visibility_range_end>=350.,
		"glass and frames add no lights, blockers or shadow pass; skyline persists")
	check_verandas(frames)

func check_verandas(frames: MultiMesh):
	var bays=apartments.get_node("Verandas")
	var slabs=bays.get_node("Landings")
	var panes=bays.get_node("BalconyGlass").multimesh
	var bars=bays.get_node("Sliders").multimesh
	var rails=bays.get_node("Rails").multimesh
	var level_pairs=0
	for i in slabs.multimesh.instance_count:
		var seat=slabs.multimesh.get_instance_transform(i)
		var left=false; var right=false
		if seat.origin.y<3.99: continue
		for j in frames.instance_count:
			var local=seat.affine_inverse()*frames.get_instance_transform(j)
			if local.basis.z.z<.999 or absf(local.origin.y-2.23)>.05 or absf(local.origin.z)>.02: continue
			if absf(local.origin.x+1.5)<.02: left=true
			if absf(local.origin.x-1.5)<.02: right=true
		if left and right: level_pairs+=1
	check(level_pairs==42 and panes.buffer==bars.buffer and panes.instance_count+rails.instance_count==level_pairs,
		"all 42 casts serve real pairs on 2F–7F; open rails and sliders are complementary")
	var fittings=bays.find_children("*","MultiMeshInstance3D",true,false)
	var batched=fittings.all(func(n):return n.get_meta("optical_only",false) and n.multimesh.mesh.get_surface_count()==1 and n.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	check(batched and fittings.size()<=14 and bays.find_children("*","CollisionObject3D",true,false).is_empty()
		and bays.find_children("*","Light3D",true,false).is_empty(),"shared optical fittings without obstructions or extra lights")
	check(slabs.visibility_range_end>=350. and slabs.multimesh.mesh.get("_surfaces")[0].lods.size()==4,
		"gallery silhouette keeps two progressively lighter index lists")
	var rack=bays.get_node("Racks")
	check(rack.multimesh.mesh.get("_surfaces")[0].lods.size()==4,"the projecting arms and tube survive both rack LODs")
	for item in ["Quilts","Washing"]:
		check(outlasts(rack,bays.get_node(item)),"rack stays behind "+item)
	for frame in ["Sliders","Rails"]:
		check(outlasts(bays.get_node(frame),rack),frame+" support the racks through their full range")
	check(outlasts(bays.get_node("Sliders"),bays.get_node("BalconyGlass")),"no glass left without stiles")

func outlasts(support: MultiMeshInstance3D,item: MultiMeshInstance3D) -> bool:
	# Compare the two distance spheres in world space, including the
	# opposite extremes of hysteresis as the camera reverses direction.
	var a=support.to_global(support.get_aabb().get_center())
	var b=item.to_global(item.get_aabb().get_center())
	var outer=item.visibility_range_end+item.visibility_range_end_margin
	return support.visibility_range_end-support.visibility_range_end_margin>=outer+a.distance_to(b)

func has_emblem(parent: Node3D,ink: String,kind: String) -> bool:
	for plate in parent.get_children():
		if not plate.has_meta("architectural_sign"): continue
		var label=plate.get_node("Lettering")
		if not label.text.begins_with(ink): continue
		var icon=label.get_node_or_null("WayfindingIcon")
		return icon!=null and icon.is_visible_in_tree() and icon.texture==Signs.icon(kind) and label.offset==Vector2.ZERO and is_zero_approx(icon.position.y+label.position.y)
	return false

func inspect_level(i: int):
	var floor_node=apartments.get_node("Floor"+str(i+1))
	check(has_emblem(floor_node,"楼　梯","stairs") and has_emblem(lift.get_node("Landing%d"%i),"电　梯","lift"),"stairs & elevator plates "+str(i+1))
	var skirt=floor_node.get_node("Porcelain")
	var faces=TriangleMesh.new()
	var material=skirt.mesh.surface_get_material(0)
	check(skirt.is_visible_in_tree() and material.shader==Glaze and is_equal_approx(skirt.position.y,i*Layout.STOREY)
		and faces.create_from_faces(skirt.mesh.get_faces()),"floor %d visible ceramic mesh"%(i+1))
	# Test the mesh, not the original collision boxes hidden beneath it.
	for row in [[-10.,1.],[10.,-1.]]:
		var x=Vector3(row[0],.51,1.26)
		check(not faces.intersect_segment(x,x-Vector3.RIGHT*.5*row[1]).is_empty(),"side wall "+str(row[0]))
	var landing=Vector3(1.3,.61,-3.)
	check(faces.intersect_segment(landing+Vector3.BACK,landing+Vector3.FORWARD).is_empty(),"lift portal "+str(i+1))
	if i<Layout.FLOORS-1:
		check(not faces.intersect_segment(Vector3(7.,1.48,-1.9),Vector3(6.54,1.48,-1.9)).is_empty()
			and not faces.intersect_segment(Vector3(8.56,2.61,-5.46),Vector3(8.56,2.61,-6.02)).is_empty(),"flight and half landing "+str(i+1))
		check(faces.intersect_segment(Vector3(10.,3.05,-2.77),Vector3(10.4,3.05,-2.77)).is_empty()
			and not faces.intersect_segment(Vector3(10.,3.486,-2.77),Vector3(10.4,3.486,-2.77)).is_empty(),"clear glass, tiled lintel "+str(i+1))
	if i==0:
		check(has_emblem(apartments,"饮水点","water"),"water point plate")
		for x in [4.81,6.095,7.37]:
			check(faces.intersect_segment(Vector3(x,.72,12.9),Vector3(x,.72,14.)).is_empty(),"clear entry at "+str(x))
		for s in [-1,1]:
			var leaf=apartments.get_node("WestGrille" if s<0 else "EastGrille")
			var box=leaf.transform*leaf.get_aabb()
			check((box.end.x<=4.705 if s<0 else box.position.x>=7.485) and leaf.find_children("*","CollisionObject3D",true,false).is_empty(),"grille pinned back "+str(s))
	if i>=2: return
	for index in 4:
		var number=(i+1)*100+index+1
		var unit=floor_node.get_node("Unit"+str(number))
		var frame=unit.get_node("DoorFrame")
		var across=frame.basis.z*.36
		var at=Layout.entry(index,0)+Vector3.UP*.6
		var tag=unit.get_node("EnamelSign/Lettering")
		var icon=tag.get_node_or_null("WayfindingIcon")
		check(tag.shaded and tag.offset==Vector2.ZERO and (not icon or not icon.is_visible_in_tree()),"centred number "+str(number))
		var post=apartments.get_node("PostBoxes/Room"+str(number))
		check(tag.text==str(number) and tag.is_visible_in_tree() and post.text==tag.text
			and faces.intersect_segment(at-across,at+across).is_empty(),"room & post "+str(number))
		check(unit.has_node("PorcelainApron")==Layout.occupied(i,index),"kitchen occupancy "+str(number))

func doors():
	var rest=c.public.flags.duplicate(true)
	var units=apartments.find_children("Unit*","Node3D",true,false).filter(func(unit): return unit.has_meta("room_number"))
	var stops={}
	for unit in units:
		var frame=unit.get_node("DoorFrame")
		var pivot=frame.get_node("Door")
		var key=pivot.get_meta("door_key")
		p.global_position=frame.to_global(Vector3(.75,.05,1.15)); p.target_pos=p.position
		check(c.door_pivot(key)==pivot and c.targets.has(key) and c.Reach.accessible(p,c.targets[key]),"door reach "+key)
		stops[key]=frame.get_node("ThresholdTrim").global_transform
		c.public.flags[key+"_open"]=true
	c.update_doors(1.)
	await frames()
	for unit in units:
		var frame=unit.get_node("DoorFrame")
		var pivot=frame.get_node("Door")
		var key=pivot.get_meta("door_key")
		check(absf(pivot.rotation.y)>1.4 and pivot.get_node("Panels").global_transform.is_equal_approx(pivot.global_transform)
			and pivot.has_node("Fittings") and pivot.has_node("Spindle") and frame.get_node("ThresholdTrim").global_transform.is_equal_approx(stops[key]),"working leaf, fixed trim "+key)
	if DisplayServer.get_name()!="headless":
		await photo(apartments,"swing",Vector3(.291,1.652,1.246),Vector3(-2.16,1.246,.012),68.)
	c.public.flags=rest
	c.update_doors(1.)
	await frames()
	check(units.size()==8 and units.all(func(unit): return absf(unit.get_node("DoorFrame/Door").rotation.y)<.01),"eight doors shut again")

func elevator_trip():
	c.paused=false; game.ui_block=false
	p.position=c.ORIGIN+c.elevator.center()+Vector3.UP*float(c.public.elevator.y); p.target_pos=p.position
	for stop in [6,1,0]:
		c.elevator.request(1,str(stop),"lift_control")
		for step in 240:
			c.elevator.tick(.1)
			if c.public.elevator.phase=="idle" and c.public.elevator.floor==stop: break
		var state=c.public.elevator
		check(state.floor==stop and state.door==1. and not p.lift_riding and absf(p.position.y-c.ORIGIN.y-c.elevator.heights()[stop])<.025
			and lift.get_node("Landing%d/Display"%stop).text.begins_with(str(stop+1)+"F"),"passenger and gates stop at "+str(stop+1))

func circuit():
	var lights=apartments.find_children("*","SpotLight3D",true,false).filter(func(l): return l.name in ["LandingLight","FasciaLight"])
	check(lights.size()>=4 and lights.all(func(l): return l in c.household_view.lamps and l in c.household_view.apartment_lamps and l.get_meta("circuit","")=="hallway"),"porch, notice board and door lamps use the hallway circuit")
	var prior=c.public.five_day.event
	c.public.five_day.event="D1-05"
	check(Rules.minute(c.public)>=1080 and c.household_view.Tasks.evening(c.public),"stage evening blackout")
	c.household_view.update()
	var dark=lights.all(func(l): return not l.visible and is_zero_approx(l.light_energy) and (l.name!="LandingLight" or is_zero_approx(l.shade.emission_energy_multiplier)))
	if not dark:
		for l in lights: print(l.get_path()," visible=",l.visible," power=",l.light_energy," shade=",l.shade.emission_energy_multiplier if l.name=="LandingLight" else "-")
	check(dark,"evening outage also extinguishes the glass")
	c.public.five_day.event=prior
	c.household_view.update()
	await process_frame
	await process_frame
	check(lights.all(func(l): return l.visible and l.light_energy>.5 and (l.name!="LandingLight" or l.shade.emission_energy_multiplier>0.)),"hallway lighting restored")

func run():
	if not await prepare_residence(): return
	lift=c.map.get_node("ResidentialElevator")
	check(Finish.apartment_steps(apartments,lift).is_empty(),"no duplicate apartment fitting")
	check_elevations()
	check_apartments()
	for level in Layout.FLOORS: inspect_level(level)
	p.inventory.equipped="none"
	if DisplayServer.get_name()!="headless":
		for shot in VIEWS: await photo(apartments,shot[0],shot[1],shot[2],shot[3])
	await doors()
	await circuit()
	elevator_trip()
	print("APARTMENT_FINISH ",checks," checks, failures=",failures)
	if failures.is_empty(): game.request_quit()
	else: quit(1)
