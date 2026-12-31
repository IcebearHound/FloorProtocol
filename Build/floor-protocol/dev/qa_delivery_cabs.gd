extends "./qa_forecourt_yard.gd"
## D2-03 at rest. The actors, load, real tyre meshes and shop remain live;
## no automatic driving, dialling, pushing or completion of the shift.
const Delivery=preload("res://scripts/campaign/delivery_bodies.gd")
const Contact=preload("res://scripts/campaign/forecourt_contact.gd")
const Glass=preload("res://shaders/delivery_glass.gdshader")
const Shade=preload("res://shaders/forecourt_contact.gdshader")
var excluded: Array[RID]=[]

func inspect_truck(truck: Node3D,plate: int):
	var body=truck.get_node("Body")
	var detail=truck.get_node("Hardware")
	var opaque=PackedVector3Array()
	var panes=0
	for i in body.mesh.get_surface_count():
		var mat=body.get_active_material(i)
		var arrays=body.mesh.surface_get_arrays(i)
		if mat is ShaderMaterial and mat.shader==Glass:
			panes+=arrays[Mesh.ARRAY_INDEX].size()
			continue
		var xyz=arrays[Mesh.ARRAY_VERTEX]
		for index in arrays[Mesh.ARRAY_INDEX]: opaque.append(xyz[index])
	var solids=TriangleMesh.new()
	solids.create_from_faces(opaque)
	var front=solids.intersect_segment(Vector3(.36,1.29,2.31),Vector3(.36,1.29,.23))
	var across=solids.intersect_segment(Vector3(1.14,1.11,.82),Vector3(-1.14,1.11,.82))
	check(panes>700 and across.is_empty(),"side windows open through cab "+str(truck.name))
	check(not front.is_empty() and front.position.z<.54 and front.position.z>.31,"windscreen sees actual head restraint "+str(truck.name))
	# Probe the opaque geometry below the waist as well as the windows.
	# A solid scuttle or inherited bonnet would stop all these rays early.
	for s in [-1,1]:
		var seat=solids.intersect_segment(Vector3(s*.36,1.14,.69),Vector3(s*.36,.6,.69))
		var mat_hit=solids.intersect_segment(Vector3(s*.36,.954,1.038),Vector3(s*.36,.26,1.038))
		check(not seat.is_empty() and absf(seat.position.y-.7445)<.002
			and not mat_hit.is_empty() and absf(mat_hit.position.y-.359)<.002,
			"upholstered cushion above recessed footwell "+str(truck.name)+"/"+str(s))
	if plate==7:
		var eye=body.to_local(c.ORIGIN+Vector3(-124.86,1.64,28.19))
		var sight=solids.intersect_segment(eye,Vector3(.36,.737,.69))
		check(not sight.is_empty() and absf(sight.position.y-.7445)<.002,"islands-milk oblique view reaches seat through side window")
	else:
		var bead=solids.intersect_segment(Vector3(0,1.83,.34),Vector3(0,1.83,.03))
		var sheet=solids.intersect_segment(Vector3(.075,1.83,.34),Vector3(.075,1.83,.03))
		check(not bead.is_empty() and not sheet.is_empty() and absf(bead.position.z-sheet.position.z-.0135)<.001,
			"sealed and ribbed postal box front "+str(truck.name))
	check(body.is_visible_in_tree() and truck.get_node("FrontPlate").get_meta(&"print")==plate
		and truck.get_node("RearPlate").get_meta(&"print")==plate,"original registration "+str(truck.name))
	var fitted=not Delivery.Stock.Cars.path_for("bwchoogland").is_empty()
	if fitted:
		var rack=truck.get_node_or_null("Steering")
		check(rack!=null and rack.mesh!=null and rack.position.distance_to(Delivery.RACK)<.005
			and rack.visibility_range_end<=18.,"installed utility steering and near limit "+str(truck.name))
	var bounds=body.get_aabb()
	var faces=roundi((opaque.size()+panes)/3.)
	var trim_faces=roundi(detail.mesh.get_faces().size()/3.)
	print("DELIVERY ",truck.name," bounds=",bounds," body=",faces," trim=",trim_faces," glass_indices=",panes)
	# Original tail protrusions: dairy latch, shutter pull, open rear sill.
	var back={7:-2.2015,10:-2.161,11:-2.156}
	check(faces<26000 and trim_faces<(4400 if fitted else 16200) and detail.visibility_range_end<=29.
		and bounds.size.x<2.093 and absf(bounds.end.z-2.156)<.002 and absf(bounds.position.z-back[plate])<.002
		and absf(bounds.end.y-(2.208 if plate==7 else 2.1105))<.002,"body envelope and trim budget "+str(truck.name))

func shade(part: MeshInstance3D,reach: float) -> Vector3:
	var i=part.mesh.get_surface_count()-1
	var coat=part.get_active_material(i)
	check(part.is_visible_in_tree() and part.visibility_range_end>0. and part.visibility_range_end<=reach
		and part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"ranged contact "+str(part.get_parent().name))
	if not coat is ShaderMaterial or coat.shader!=Shade:
		check(false,"missing tyre shade "+str(part.name))
		return Vector3.ZERO
	var grade=part.to_global(Vector3.UP*Contact.FILM).y-c.ORIGIN.y
	check(coat.render_priority>0 and absf(grade-Contact.FILM)<.0005
		and part.mesh.surface_get_array_index_len(i)==6,"one pair of triangles just above runoff "+str(part.get_parent().name))
	return coat.get_shader_parameter("feet")

func floor_hit(toe: Vector3,centre: Vector3,tag: String):
	var space=game.local_player.get_world_3d().direct_space_state
	var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(toe+Vector3.UP*.145,toe-Vector3.UP*.22,1,excluded))
	var delta=(toe.y-hit.position.y)*1000. if not hit.is_empty() else INF
	var drift=Vector2(toe.x-centre.x,toe.z-centre.z).length()
	var ok=absf(delta)<2. and drift<.01
	if not ok: print("DELIVERY_MISS ",tag," toe=",toe-c.ORIGIN," gap_mm=",delta," drift=",drift," hit=",hit)
	check(ok,tag+" tyre within 2 mm of grade and centred on its shadow")

func wheel(part: MeshInstance3D,patch: Node3D,feet: Vector3,tag: String):
	var toe=part.get_aabb().get_center()
	toe.y=part.get_aabb().position.y
	toe=part.to_global(toe)
	var spot=patch.to_local(toe)
	var centre=Vector3(signf(spot.x)*feet.x,0.,feet.z if spot.z>0. else feet.y)
	floor_hit(toe,patch.to_global(centre),tag)

func cast_tyres(body: MeshInstance3D,feet: Vector3,tag: String):
	# The small milk crate cart and local fallback put their
	# wheels in one mesh. Read the lowest vertices, not a nominal radius.
	var points=PackedVector3Array()
	for i in body.mesh.get_surface_count():
		points.append_array(body.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	for x in [-feet.x,feet.x]:
		for z in [feet.y,feet.z]:
			var low=INF
			var toe=Vector3.ZERO
			var n=0
			for point in points:
				if absf(point.x-x)>.11 or absf(point.z-z)>.11: continue
				if point.y<low-.0001:
					low=point.y
					toe=Vector3.ZERO
					n=0
				if absf(point.y-low)<.0001:
					toe+=point
					n+=1
			if not n:
				check(false,"missing tread "+tag)
				continue
			floor_hit(body.to_global(toe/n),body.to_global(Vector3(x,low,z)),tag)

func inspect_wheels():
	var fuel=c.five_day.fuel
	var stage=fuel.stage
	var pool=stage.life.fleet.customers
	excluded=[game.local_player.get_rid(),fuel.cart.get_rid()]
	for body in pool.get_children():
		if body is StaticBody3D: excluded.append(body.get_rid())
	for pair in [["PackedForTheRoad",Sheet.FAMILY],["Filling",Sheet.FILL],["MilkRound",Sheet.MILK]]:
		var frame=pool.get_node(pair[0])
		var detail=frame.get_node("Hardware")
		check(frame.position.distance_to(pair[1])<.0001 and frame.collision_layer==1,"unchanged stop "+pair[0])
		var feet=shade(detail,29.)
		var hubs=frame.get_node("Saloon") if frame.has_node("Saloon") else frame
		if hubs.has_node("FL"):
			for key in Delivery.Stock.WHEELS: wheel(hubs.get_node(key),detail,feet,pair[0]+"/"+key)
		else:
			cast_tyres(frame.get_node("Body"),feet,pair[0])
	var battery=stage.caster_shade
	var pins=shade(battery,12.)
	check(stage.bogie.axles.size()==4 and fuel.cart.position.distance_to(fuel.CART_START)<.001,"battery cart at original mark")
	for axle in stage.bogie.axles: wheel(axle.tyre,battery,pins,"battery")
	var crates=stage.life.regulars.get_node("BottleReturns")
	cast_tyres(crates,shade(crates.get_node("CasterShade"),12.),"milk cart")

func inspect_apron():
	inspect_wheels()
	inspect_truck(c.five_day.fuel.stage.life.fleet.customers.get_node("MilkRound"),7)
	var post=c.map.get_node("Buildings/B07")
	for i in 2:
		var truck=post.get_node("OpenPostalVan" if i else "PostalVan")
		var original=post.get_node("openMailTruck" if i else "mailTruck")
		var origin=original.get_aabb().get_center()
		origin.y=original.get_aabb().position.y
		check(not original.visible and truck.global_position.distance_to(original.to_global(origin))<.002,"same loading position "+str(i))
		inspect_truck(truck,10+i)

func photograph(at: Vector3,toward: Vector3,label: String):
	# Extra low lenses are reference cuts only. Keep the three AB player
	# photographs and all surveyed standing checks at their original marks.
	if label=="cab-level": at.y=toward.y
	if label=="caster": at.y=.43
	await super.photograph(at,toward,label)

func views() -> Array:
	return [
		["islands-milk",Vector3(-124.86,0,28.19),Vector3(-120.82,.71,30.88)],
		["cab-face",Vector3(-122.96,0,26.37),Vector3(-122.96,.968,29.27)],
		["cab-level",Vector3(-124.41,0,27.35),Vector3(-122.92,1.09,29.39)],
		["cab-side",Vector3(-126.37,0,29.72),Vector3(-122.96,.989,30.26)],
		["unload",Vector3(-125.36,0,34.82),Vector3(-122.95,.788,32.92)],
		["islands-family",Vector3(-114.31,0,33.32),Vector3(-119.78,.77,35.18)],
		["islands-push",Vector3(-110.,0,30.42),Vector3(-108.87,.93,26.18)],
		["caster",Vector3(-108.98,0,29.46),Vector3(-110.,.264,28.76)],
		["mail-closed",Vector3(-32.57,-.16,71.19),Vector3(-30.3,1.04,69.36)],
		["mail-open",Vector3(-32.68,-.16,77.63),Vector3(-30.3,1.04,75.86)],
		["mail-loading",Vector3(-32.58,-.16,70.97),Vector3(-30.3,1.01,72.32)]
	]
