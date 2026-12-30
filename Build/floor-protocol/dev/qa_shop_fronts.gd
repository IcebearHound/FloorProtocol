extends "res://dev/qa_five_day_continuous.gd"
## Independent inspection lens over the live district. D1 for open shops,
## D3-03 for the last invitation and D3-06 for the evening power cut.
const Signs=preload("res://scripts/campaign/shop_signs.gd")
const Joinery=preload("res://scripts/campaign/shop_joinery.gd")
const Depot=preload("res://scripts/campaign/parcel_depot.gd")
const Cards=preload("res://scripts/campaign/service_counter_cards.gd")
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
	check(supports.get_child_count()==6 and supports.get_children().all(func(s): return s.position.x< -2.6 and s.shape.size==Depot.BAY_SIZE),"wall run and both faces of the island retain the entrance aisle")
	check(depot.get_node("PackingBench").get_child_count()==4 and Depot.OUTGOING.position.x-Depot.RETURN.end.x>1.3,"two worktops and bins leave room for unloading")
	check(map.has_meta("parcel_aisles") and c.targets.has("dispatch_enquiries"),"new aisle network and separate shipping contact")
	var nav=map.get_node("Navigation").neighborhood_map
	var from=depot.to_global(Vector3(0,.19,.6))
	var stops=[Vector3(-4.439,-.12,-4.835),Vector3(-1.823,-.12,-4.83),Vector3(0,-.12,-2.5),Vector3(2.993,-.12,-3.34)]
	for i in 3:
		var job=map.get_node("NeighborhoodJobs/job_sorting_"+str(i))
		var at=depot.to_local(job.global_position)
		var shelf=depot.to_local(job.to_global(job.get_meta("shelved")))
		check(absf(at.z-Depot.INCOMING)<.005 and absf(shelf.z-Depot.SHELVED.z)<.005 and absf(shelf.y-.922)<.005,"job on floor and shelf "+str(i))
		stops.append(depot.to_local(job.to_global(job.get_node("Action").get_meta("approach"))))
	for at in stops:
		var to=depot.to_global(at)
		var path=NavigationServer3D.map_get_path(nav,from,to,true)
		check(not path.is_empty() and path[-1].distance_to(to)<.12,"walk through the entrance to "+str(at))
	for side in ["EastAisle","WestAisle"]:
		var lamp=depot.get_node(side)
		check(lamp.visible!=dark and lamp.get_meta("circuit")=="shop" and not lamp.shadow_enabled,side+" follows the shop outage")
	for i in 5:
		var cart=lot.get_node("mailBox-"+str(i))
		var bounds=Signs.bounds(map,cart)
		check(bounds.size.distance_to(cart.get_meta("postal_dimensions"))<.006 and absf(bounds.position.y-.152)<.005,"loaded trolley keeps its pavement footprint: "+str(i))

# Independently index the photographed sheets in reading order, not by the
# text requested by the presenter. Reject a blank, reversed or adjacent cell.
func shows(face: MeshInstance3D,sheet: Texture2D,index: int,reverse=false,displayed=true) -> bool:
	if face.is_visible_in_tree()!=displayed: return false
	if not face.mesh is QuadMesh or not face.basis.is_equal_approx(Basis(Vector3.UP,PI) if reverse else Basis.IDENTITY): return false
	var ink=face.get_active_material(0) as StandardMaterial3D
	if not ink or ink.albedo_texture!=sheet or ink.emission_enabled or ink.cull_mode!=BaseMaterial3D.CULL_BACK: return false
	var span=ink.uv1_scale
	var uv=ink.uv1_offset+span*.5
	return span.x>.47 and span.x<.5 and span.y>.13 and span.y<.18 and absf(uv.x-(.25+.5*(index%2)))<.01 and absf(uv.y-(floorf(index*.5)+.5)/6.)<.032

func check_contact(face: MeshInstance3D,key: String,approach: Vector3):
	var area=c.targets.get(key)
	if not check(area is Area3D and area==c.map.get_node(key) and area.collision_layer==4,key+" retains a single live information target"): return
	var pose=face.global_transform.translated_local(Vector3(0,-.044,.062))
	check(area.global_transform.is_equal_approx(pose) and area.get_child(0).shape.size.is_equal_approx(Vector3(.51,.34,.096))
		and c.map.to_global(area.get_meta("approach")).distance_to(face.get_parent().to_global(approach))<.003,key+" reader depth and approach")

func inspect_plates(sill: Node3D,depot: Node3D,on_shift: bool):
	var collection=Cards.collection_state(c) if on_shift else "应急物资"
	var status=["应急物资","预约登记","已登记","值班问询","正在备货","请领取","已领取"].find(collection)
	check(status>=0 and shows(sill.get_node("CollectionState"),Cards.FUEL,2+status) and shows(sill.get_node("ServiceSign"),Cards.FUEL,0),"collection window: "+collection)
	check(shows(sill.get_node("PriceSign"),Cards.FUEL,1) and shows(sill.get_node("PriceState"),Cards.FUEL,9 if Cards.sales(c) else 10),"spares plate follows the original till")
	var counter=c.map.get_node("Dispatch/Counter")
	var staffed=c.household_view.courier.visible
	var reserved=c.State.FiveDay.active(c.public) and c.public.five_day.event=="D4-02"
	var pickup=6 if reserved else (4 if staffed else (5 if Cards.self_pickup(c) else 7))
	check(shows(depot.get_node("PickupState"),Cards.DEPOT,pickup) and shows(depot.get_node("Staging"),Cards.DEPOT,8),"pickup status and sorting shelf")
	check(shows(depot.get_node("ShippingSign"),Cards.DEPOT,0) and shows(depot.get_node("ShippingState"),Cards.DEPOT,2 if reserved else (1 if staffed else 3)),"shipping / exceptions and actual desk status")
	var badge=counter.get_node("Clerk")
	check(badge.visible==staffed and shows(badge,Cards.DEPOT,9,false,staffed) and counter.get_node("Readout") is Label3D,"employee insert follows Xiao Fang; live SMS display remains separate")
	var board=counter.get_node("Magpie")
	var back=board.get_node("MagpieReverse")
	check(shows(board,Cards.DEPOT,10 if staffed and not reserved else 11),"request the pickup code only during attended parcel service")
	check(shows(depot.get_node("ShippingReverse"),Cards.DEPOT,11,true) and back.is_visible_in_tree() and back.basis.is_equal_approx(Basis(Vector3.UP,PI))
		and back.get_active_material(0).albedo_texture==preload("res://assets/fieldwork/dispatch.png"),"two staff sides read upright without mirrored lettering")
	check_contact(sill.get_node("PriceSign"),Cards.SPARES,Vector3(1.302,-1.16,1.23))
	check_contact(depot.get_node("ShippingSign"),Cards.SHIPPING,Vector3(1.975,-.012,-1.05))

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
	var depot=map.get_node("Buildings/B07/Depot")
	var sill=map.get_node("CashWindow")
	var leaf=sill.get_node("SlidingSash")
	var pane=leaf.get_node("SlidingPane")
	var card=leaf.get_node("AfterHours")
	var on_shift=c.State.FiveDay.active(c.public) and c.public.five_day.event=="D2-03"
	var glass=leaf.transform*pane.transform*pane.get_aabb()
	check(pane.visible and (absf(glass.get_center().x)<.025 and glass.size.x>1.2)!=on_shift,"the glass itself covers the opening off shift")
	var closed=card.get_node("Closed")
	check(card.visible!=on_shift and shows(closed,Cards.FUEL,11,false,not on_shift),"closure card comes down for service")
	inspect_plates(sill,depot,on_shift)
	for shot in [
		["dispatch-entry",depot,Vector3(.16,1.59,-.35),Vector3(-.512,1.23,-3.68),68.],
		["dispatch-aisle",depot,Vector3(-4.35,1.518,-1.42),Vector3(-4.36,1.063,-5.53),68.],
		["dispatch-shipping",depot,Vector3(1.58,1.483,-1.012),Vector3(1.91,1.02,-3.038),61.],
		["dispatch-return",depot,Vector3(2.83,1.396,-3.08),Vector3(2.015,1.137,-2.19),36.],
		["dispatch-scale",depot,Vector3(.545,1.252,-2.378),Vector3(.123,.876,-3.55),53.],
		["dispatch-magpie",depot,Vector3(1.1,2.07,-6.62),Vector3(0,2.21,-4.68),39.],
		["dispatch-sorting",depot,Vector3(2.623,1.376,-5.642),Vector3(2.186,.884,-7.237),38.],
		["dispatch-rear",depot,Vector3(3.061,1.478,-4.626),Vector3(.118,1.007,-7.535),67.],
		["fuel-front",sill,Vector3(.502,.413,3.077),Vector3(.463,.432,0),50.],
		["fuel-sleeve",sill,Vector3(-.521,.433,1.17),Vector3(-.46,.393,.02),41.],
		["fuel-price",sill,Vector3(1.562,.456,1.2),Vector3(1.302,.38,.024),33.],
		["fuel-inside",sill,Vector3(-.768,.463,-2.632),Vector3(.304,.105,-.16),67.]
	]:
		var frame=shot[1]
		var at=frame.to_global(shot[3])
		await aim_at(shot[0],at,frame.to_global(shot[2])-at,shot[4])
	var menu=map.to_global(Signs.bounds(map,board).get_center())
	await aim_at("pizza",menu+Vector3(2.45,0,9.24),Vector3(1.35,-1.42,8.86),47.)
	await aim_at("chalk",menu-Vector3.UP*.71,Vector3(.32,-.73,4.6),47.)
	var west=Signs.find(map,"B06","Decorative_Sign_051")
	if check(west!=null and not west.visible,"printed local photographs replace unrelated adverts"):
		var at=map.to_global(Signs.bounds(map,west).get_center())
		await aim_at("album",at+Vector3(0,.18,-.85),Vector3(2.25,-.29,.07),64.)
	eye.queue_free(); p.camera.current=true
	c.ui.visible=ui; game.hud.visible=hud
