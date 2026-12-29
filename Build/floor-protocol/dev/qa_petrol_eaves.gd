extends SceneTree
## Real B02 prefab only. Set FLOOR_PROTOCOL_QA_DIR with a display for a
## daylight approach, the fascia, the pump island and a night comparison.
const Eaves=preload("res://scripts/campaign/petrol_eaves.gd")
const APPROACH=Vector3(6.278,1.65,1.033)
const WINDOW=Vector3(-.022,1.5,-6.417)
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var failures=0
var checks=0
var triangles=0
var draws=0

func _initialize(): call_deferred("test")

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		print("MISS ",label)
		failures+=1

func geometry(part: MeshInstance3D):
	var mesh=part.mesh
	var faces=mesh.get_faces()
	triangles+=faces.size()/3
	draws+=mesh.get_surface_count()
	check(part.get_child_count()==0 and part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and not part.is_processing(),"passive batch "+str(part.name))
	var sight=TriangleMesh.new()
	sight.create_from_faces(part.transform*faces)
	# In B02-local space: D2-03's staged approach, register, radio, bay
	# observation, 03 sign, lantern and the top of the moving grid.
	var eye=Vector3(-1.222,1.64,-5.467)
	for ray in [[APPROACH,WINDOW],[eye,WINDOW],[eye,Vector3(1.378,1.65,-6.417)],[eye,Vector3(8.778,1.3,-3.067)],[eye,Vector3(10.398,2.09,-3.067)],[eye,Vector3(10.398,2.846,-3.067)],[APPROACH,Vector3(8.778,4.64,-.297)]]:
		check(sight.intersect_segment(ray[0],ray[1]).is_empty(),"original sight line "+str(ray[1]))
	# Check face orientation as well as size. A broken CJK extrusion can
	# leave the side wall of a character but none of its readable face.
	for i in mesh.get_surface_count():
		var m=mesh.surface_get_material(i)
		var a=mesh.surface_get_arrays(i)
		var v=a[Mesh.ARRAY_VERTEX]; var n=a[Mesh.ARRAY_NORMAL]; var idx=a[Mesh.ARRAY_INDEX]
		var valid=true
		if m.emission_enabled and m.emission_energy_multiplier<.2:
			var centres=[-9.75,-8.28,-6.56,-4.84,-1.74,-.02,1.70]
			var coverage=[0.,0.,0.,0.,0.,0.,0.]
			for j in range(0,idx.size(),3):
				var p=v[idx[j]]; var q=v[idx[j+1]]; var r=v[idx[j+2]]
				var area=(r-p).cross(q-p).z*.5
				if area<=0.: continue
				for k in centres.size():
					if absf((p.x+q.x+r.x)/3.-centres[k])<.69: coverage[k]+=area
			for area in coverage:
				check(area>.045,"front-facing lettering "+str(area))
		else:
			for j in range(0,idx.size(),3):
				var x=idx[j]; var y=idx[j+1]; var z=idx[j+2]
				if (v[z]-v[x]).cross(v[y]-v[x]).normalized().dot(n[x])<.74: valid=false
			check(valid,"outward rim and stamp "+str(part.name))
		if m.emission_enabled: check(m.emission_energy_multiplier<1.,"no overbright strip")

func test():
	var map=Node3D.new()
	var buildings=Node3D.new(); buildings.name="Buildings"; map.add_child(buildings)
	var lot=load("res://huaiyin_v6/map/prefabs/gas.tscn").instantiate()
	lot.name="B02"; buildings.add_child(lot)
	var shop=lot.get_node("6twelve")
	var pumps=lot.get_node("The_ceiling")
	var logo=lot.get_node("6twelve_Logo")
	var road=lot.get_node("6twelve_Sign")
	var skin=shop.get_active_material(1)
	var price=road.get_active_material(0)
	var old=[]
	for node in [shop,pumps,logo,road,lot.get_node("Door_03"),lot.get_node("Glass_003")]:
		old.append([node,node.mesh,node.transform,node.visible,node.get_active_material(0)])
	var bodies=lot.find_children("*","CollisionObject3D",true,false).size()
	var before=lot.get_child_count()
	var custom=StandardMaterial3D.new()
	shop.set_surface_override_material(1,custom)
	pumps.hide()
	Eaves.install(map)
	check(lot.get_child_count()==before and shop.get_active_material(1)==custom,"skip reskinned and hidden stock")
	pumps.show(); shop.set_surface_override_material(1,null)
	lot.position=Vector3(-110.7776,0,22.46695)
	Eaves.install(map)
	if not lot.has_node("OilDrop") or not lot.has_node("PumpEaves"):
		push_error("B02 stock not recognised")
		map.free(); quit(1); return
	var sign=lot.get_node("OilDrop")
	var rim=lot.get_node("PumpEaves")
	geometry(sign); geometry(rim)
	check(triangles<=5600 and draws<=4,"detail budget")
	var board=lot.get_node_or_null("RoadPrices") as MeshInstance3D
	check(is_instance_valid(board) and board.mesh.get_surface_count()<=2 and not board.is_processing(),"both road faces share one passive assembly")
	if board:
		var footprint=board.transform*board.get_aabb()
		check(footprint.position.y>4.2 and footprint.end.y<10.32 and footprint.size.z<3.01,"replacement panels stay above the road and between the feet")
		check(footprint.position.x<Eaves.PYLON.x-.193 and footprint.end.x>Eaves.PYLON.x+.193,"the road sign is clad on both sides")
	var opening=lot.get_node("Glass_003")
	var sash=opening.transform*opening.get_aabb()
	var bounds=sign.transform*sign.get_aabb()
	check(bounds.position.y>sash.end.y+.25 and bounds.end.z< -5.96,"no hanging trim in the raised sash")
	check((rim.transform*rim.get_aabb()).position.y>6.5,"preserve island headroom")
	check(shop.mesh.surface_get_material(1)==skin and skin.emission_enabled and road.get_active_material(0)==price,"stock and price pylon unchanged")
	var pigment=Vector3(Eaves.RED.r,Eaves.RED.g,Eaves.RED.b)
	check(pigment.x>.72 and pigment.y<.25 and pigment.z<.25,"station is vermilion, not the street utility finish")
	for item in [shop,pumps]:
		var paint=item.get_active_material(1) as ShaderMaterial
		if not paint:
			check(false,"missing station lacquer"); continue
		check(paint.shader==Eaves.LACQUER and paint.get_shader_parameter("stock")==Eaves.ENAMEL and paint.get_shader_parameter("pigment")==pigment,"red coat over original weathering")
		var uv=item.mesh.surface_get_arrays(1)[Mesh.ARRAY_TEX_UV]
		var low=1.; var high=0.
		for p in uv:
			low=minf(low,p.x); high=maxf(high,p.x)
		check(absf((high-low)*float(paint.get_shader_parameter("pitch"))-(4. if item==shop else 6.))<.002,"physical sheet pitch")
	var rack: ShaderMaterial
	for key in Eaves.PUMPS:
		var pump=lot.get_node(key)
		var coat=pump.get_active_material(0) as ShaderMaterial
		if not coat:
			check(false,"untreated pump "+key); continue
		if not rack: rack=coat
		check(coat==rack and coat.shader==Eaves.LACQUER and coat.get_shader_parameter("pigment")==pigment and is_zero_approx(coat.get_shader_parameter("pitch")),"shared pump livery "+key)
		check(coat.get_shader_parameter("stock")==pump.mesh.surface_get_material(0).albedo_texture,"pump keeps original meter and metal "+key)
	for record in old:
		var node=record[0]
		check(node.mesh==record[1] and node.transform==record[2] and node.visible==record[3],"unchanged geometry "+str(node.name))
		check((node.get_active_material(0)!=record[4])==(node==logo),"only badge replaces slot zero")
	lot.position=Vector3(-77,0,23)
	map.set_meta("prepared_runtime_render",true)
	Eaves.install(map)
	check(lot.get_child_count()==before+3 and lot.get_node("OilDrop")==sign and sign.get_parent()==lot and lot.get_node_or_null("RoadPrices")==board,"cached re-entry and compact lot")
	check(lot.find_children("*","CollisionObject3D",true,false).size()==bodies,"original collision only")
	if DisplayServer.get_name()!="headless" and not output.is_empty():
		lot.position=Vector3.ZERO
		root.add_child(map)
		await shoot(map)
	print("PETROL_EAVES checks=",checks," failures=",failures," added_triangles=",triangles," surfaces=",draws)
	map.free()
	quit(1 if failures else 0)

func frame(camera: Camera3D,key: String,eye: Vector3,aim: Vector3,fov: float):
	camera.position=eye; camera.look_at(aim); camera.fov=fov
	await process_frame
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	check(img.save_png(output.path_join("petrol-"+key+".png"))==OK,key)

func shoot(map: Node3D):
	var sky=Environment.new()
	sky.background_mode=Environment.BG_COLOR; sky.background_color=Color("9db7bf")
	sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color=Color("d7e0eb"); sky.ambient_light_energy=.62
	var camera=Camera3D.new(); map.add_child(camera); camera.current=true; camera.environment=sky
	var sun=DirectionalLight3D.new(); map.add_child(sun)
	sun.position=Vector3(2,7,3); sun.look_at(Vector3.ZERO); sun.shadow_enabled=true
	sun.light_color=Color("fff0da"); sun.light_energy=1.48
	await frame(camera,"approach",APPROACH,WINDOW,75.)
	await frame(camera,"stamp",Vector3(-3.1,1.7,1.6),Vector3(-4.,4.16,-6.2),54.)
	await frame(camera,"island",Vector3(-1.22,1.64,-5.47),Vector3(6.8,4.7,3.),65.)
	await frame(camera,"canopy",Vector3(-3.,1.68,-4.7),Vector3(-2.4,4.81,4.),72.)
	await frame(camera,"pump",Vector3(.9,1.66,8.55),Vector3(4.63,1.59,8.62),49.)
	await frame(camera,"road",Vector3(-5.2,1.66,25.55),Vector3(-18.,6.77,23.96),45.)
	sun.hide(); sky.ambient_light_energy=.08; sky.background_color=Color("131c28")
	await frame(camera,"night",APPROACH,Vector3(-2.1,2.9,-6.2),66.)
