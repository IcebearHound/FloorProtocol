extends "res://dev/qa_five_day_continuous.gd"
## Independent inspection lens over the live district. D1 for open shops,
## D3-03 for the last invitation and D3-06 for the evening power cut.
const Signs=preload("res://scripts/campaign/shop_signs.gd")
const Joinery=preload("res://scripts/campaign/shop_joinery.gd")
const Depot=preload("res://scripts/campaign/parcel_depot.gd")
var eye: Camera3D

func aim_at(tag: String,center: Vector3,step_back: Vector3,angle: float):
	eye.global_position=center+step_back
	eye.look_at(center)
	eye.fov=angle
	await process_frame; await process_frame
	await capture_endpoint(tag)

func inspect_street(map: Node3D):
	var weather=c.neighborhood_environment.weather
	check(Joinery.steps(map).is_empty(),"shop window kits are idempotent")
	for key in Joinery.LOTS:
		var lot=map.get_node("Buildings/"+key)
		var kit=lot.get_node("StreetFlashings")
		var mesh=kit.multimesh.mesh if kit is MultiMeshInstance3D else kit.mesh
		check(mesh.get_surface_count()==1 and kit.get_child_count()==0 and kit.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			and kit.visibility_range_end>=50. and kit.visibility_range_end<100.,key+" single receding batch; no light, collision or extra shadow")
		if key=="B06": check(kit.multimesh.instance_count==24,"one archivolt kit for all 24 window pairs")
		for info in Joinery.LOTS[key]:
			var node=lot.get_node(info[0])
			var matches=0
			for i in node.mesh.get_surface_count():
				var mat=node.get_active_material(i)
				if not mat is ShaderMaterial or mat.shader not in [Joinery.COAT,Joinery.TWO_SIDED]: continue
				if key in ["B06","B07"]: check(mat.shader==Joinery.TWO_SIDED,key+" single skin keeps its inside face")
				if not mat in weather.cladding or not info[3].has(mat.resource_name): continue
				if mat.get_shader_parameter("finish")==info[3][mat.resource_name][0]: matches+=1
			check(matches==info[3].size(),key+"/"+info[0]+" only the designated cladding takes rain")
	var glass=map.get_node("Buildings/B05/Glasses").get_active_material(0)
	check(glass.shader==preload("res://shaders/building_window.gdshader") and glass.get_shader_parameter("street") and glass in weather.cladding,"grocery sightline uses the weathered transparent pane")

func inspect_depot(map: Node3D,dark: bool):
	var lot=map.get_node("Buildings/B07")
	var depot=lot.get_node_or_null("Depot")
	if not check(depot and depot.has_node("Storefront") and depot.has_node("Shelving"),"street-facing parcel shop fitted"): return
	Depot.install(map,{})
	check(lot.get_node("Depot")==depot and not lot.get_node("PostalEntrance/ParcelSign").visible,"single B07 lightbox replaces the old entrance title")
	var weather=c.neighborhood_environment.weather
	var face=depot.get_node("Storefront")
	var glass=false
	var header=false
	for i in face.mesh.get_surface_count():
		var m=face.get_active_material(i)
		if m is ShaderMaterial:
			glass=m in weather.cladding and m.get_shader_parameter("single_surface")
		elif m.albedo_texture==Depot.PRINT and m.emission_enabled:
			header=(m.emission_energy_multiplier==0.)==dark
	check(glass and header and face.visibility_range_end==0.,"north pane takes rain and the full-width sign follows the circuit")
	var shell=lot.get_node("Hangar1")
	var triangles=shell.mesh.get_faces()
	var pose=map.global_transform.affine_inverse()*shell.global_transform
	var clear=true
	for i in range(0,triangles.size(),3):
		var center=pose*((triangles[i]+triangles[i+1]+triangles[i+2])/3.)
		if center.z<64.85 and center.y<2.78 and center.x> -42.9 and center.x< -33.15: clear=false
	check(clear,"no opaque warehouse wall behind the new windows")
	var supports=depot.get_node("ShelfSupports")
	check(supports.get_child_count()==3 and supports.get_children().all(func(s): return absf(s.position.x)>3.7 and s.shape.size==Depot.BAY_SIZE),"side racks have supports clear of the centre aisle")
	for side in ["EastAisle","WestAisle"]:
		var lamp=depot.get_node(side)
		check(lamp.visible!=dark and lamp.get_meta("circuit")=="shop" and not lamp.shadow_enabled,side+" follows the shop outage")
	for i in 5:
		var cart=lot.get_node("mailBox-"+str(i))
		var bounds=Signs.bounds(map,cart)
		check(bounds.size.distance_to(cart.get_meta("postal_dimensions"))<.006 and absf(bounds.position.y-.152)<.005,"loaded trolley keeps its pavement footprint: "+str(i))

func route():
	if not check(DisplayServer.get_name()!="headless","requires live shop facades"):return
	await step(12)
	var map=c.map
	inspect_street(map)
	var shop=map.get_node_or_null("Shopfronts")
	if not check(shop!=null and ["Diner","Noodles","WashHouse","SixTwelve","Spin","Oven","Studio","Posters","Album","Shutter"].all(func(n):return shop.has_node(n)),"fronts, lightbox and closed studio fitted"):return
	var count=shop.get_child_count()
	Signs.install(map)
	check(shop.get_child_count()==count and shop.find_children("*","CollisionObject3D",true,false).is_empty(),"no duplicate plates or hits")
	var diner=Signs.find(map,"B03","Sing_DINER")
	var laundry=Signs.find(map,"B04","Sign_Laundry")
	check(not diner.visible and not Signs.find(map,"B04","Text").visible and laundry.visible,"replace letters without removing the laundry hangers")
	check(absf(shop.get_node("Diner").position.x-Signs.bounds(map,diner).get_center().x)<.001 and absf(shop.get_node("WashHouse").position.x-Signs.bounds(map,laundry).get_center().x)<.001,"original mounting centers, in the actual district")
	var store=Signs.find(map,"B05","6twelve")
	var pizza=Signs.find(map,"B06","building_01_001")
	var board=Signs.find(map,"B06","Cube_033")
	if not check(store.visible and pizza.visible and board.visible and map.has_meta("pizza_menu"),"full original buildings remain visible"):return
	var title=pizza.get_surface_override_material(9)
	if not check(title is StandardMaterial3D and title.albedo_texture==Signs.MARKET and title.uv1_offset.y>.5,"the native pizza lightbox uses the lower panel"):return
	check(store.get_surface_override_material(11).albedo_texture==Signs.GLASS and store.get_active_material(12).albedo_texture!=Signs.GLASS,"the grocery band never repaints the rest of the building")
	var display=map.get_node("Buildings/SixTwelve/ShopServiceNotice")
	var hours=display.get_node("Enamel").material_override
	check(hours.albedo_texture==Signs.HOURS and (hours.uv1_offset.y<.5)==c.five_day.delivery.operating(c.public),"actual hanging notice follows the store calendar")
	check(display.position.x>=3.5 and display.has_node("Twine"),"leave the left encounter window transparent")
	for path in c.civic_view.SPEAKERS.values():
		var speaker=c.map.get_node_or_null(path)
		if speaker:
			check(not speaker.get_children().any(func(child):return child is Label3D and child.visible and child.text==str(speaker.name)),"no overhead name: "+path)
	var chalk=map.get_meta("pizza_menu")
	var invitation=c.public.day>3 or c.public.five_day.event=="D3-03" or "D3-03" in c.public.five_day.history
	check(board.get_surface_override_material(0)==chalk and (chalk.uv1_offset.y>.5)==invitation,"counter chalk follows the actual invitation")
	var dark=c.Household.evening(c.public)
	inspect_depot(map,dark)
	var spin=shop.get_node("Spin")
	var connected=[title,chalk,spin.get_active_material(0),spin.get_active_material(1)]
	check(absf(shop.get_node("Oven").position.z-shop.get_node("Studio").position.z)<.01,"lightboxes meet at shared edge")
	for key in ["Diner","WashHouse","Noodles"]:
		connected.append(shop.get_node(key+"/Enamel").material_override)
	check(connected.all(func(m):return m.emission_enabled and (m.emission_operator!=BaseMaterial3D.EMISSION_OP_MULTIPLY or m.emission_texture==m.albedo_texture and m.emission_texture!=null) and (m.emission_energy_multiplier==0.)==dark),"all municipal sign lights follow the real shop outage")
	check(shop.get_node("SixTwelve/Enamel").material_override.emission_energy_multiplier>0,"generator-backed store retains its light")
	var ui=c.ui.visible; var hud=game.hud.visible
	c.ui.hide(); game.hud.hide()
	eye=Camera3D.new(); c.map.add_child(eye)
	eye.cull_mask=p.camera.cull_mask & ~6; eye.environment=p.camera.environment; eye.current=true
	for row in [["Diner",10.,1.55],["WashHouse",10.,-1.1],["SixTwelve",14.,2.8]]:
		var at=shop.get_node(row[0]).global_position
		await aim_at(row[0],at-Vector3.UP*.84,Vector3(row[2],map.global_position.y+2.46-at.y,row[1]),43.)
	await aim_at("hours",display.global_position,Vector3(-.25,-.1,2.17),39.)
	await aim_at("market-corner",map.to_global(Vector3(4.22,2.67,-73.65)),Vector3(-5.45,-.67,4.27),55.)
	await aim_at("laundry-joint",map.to_global(Vector3(-47.2448,.92,-68.91)),Vector3(.64,.7,2.08),59.)
	await aim_at("arch",map.to_global(Vector3(61.113,7.94,-61.83)),Vector3(-6.91,-5.46,8.44),49.)
	await aim_at("dispatch",map.to_global(Vector3(-38.8,2.52,64.76)),Vector3(-2.54,-.72,-6.1),54.)
	await aim_at("dispatch-corner",map.to_global(Vector3(-40.6,2.05,65.6)),Vector3(-6.45,-.32,-5.51),55.)
	await aim_at("dispatch-racks",map.to_global(Vector3(-36.12,1.07,68.94)),Vector3(-3.43,.58,-3.42),61.)
	var menu=map.to_global(Signs.bounds(map,board).get_center())
	await aim_at("pizza",menu+Vector3(2.45,0,9.24),Vector3(1.35,-1.42,8.86),47.)
	await aim_at("chalk",menu-Vector3.UP*.71,Vector3(.32,-.73,4.6),47.)
	var west=Signs.find(map,"B06","Decorative_Sign_051")
	if check(west!=null and not west.visible,"printed local photographs replace unrelated adverts"):
		var at=map.to_global(Signs.bounds(map,west).get_center())
		await aim_at("album",at+Vector3(0,.18,-.85),Vector3(2.25,-.29,.07),64.)
	eye.queue_free(); p.camera.current=true
	c.ui.visible=ui; game.hud.visible=hud
