extends "res://dev/qa_five_day_continuous.gd"
## Focused dealership acceptance using an isolated host save. Do not walk
## the story: use the first day and evening to exercise the shop.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Motors=preload("res://scripts/campaign/arc_catalog.gd")
const Plates=preload("res://scripts/campaign/arc_prints.gd")
const Sales=preload("res://scripts/campaign/arc_sales.gd")
const Corner=Motors.Corner
const StreetMap=preload("res://scripts/campaign/phone_map.gd")
const Bank=preload("res://scripts/campaign/neighborhood_bank.gd")
const CAR_FINISH={"body":"2946c6","finish":"satin","rim":"c68e54","rim_finish":"matte"}
const BIKE_FINISH={"body":"9d2150","finish":"pearl","rim":"97a4ba","rim_finish":"metallic"}
const STAMP_BOOK=6
var hall
var handset
var cash
var stamps
var tour_only=false
var reached_end=false

func photo(tag: String,clean:=false):
	if DisplayServer.get_name()=="headless" or OS.get_environment("FLOOR_PROTOCOL_QA_DIR").is_empty(): return
	var visibility=[game.hud.visible,c.ui.visible]
	if clean:
		game.hud.hide()
		c.ui.hide()
	await step(8)
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var frame=root.get_texture().get_image()
	game.hud.visible=visibility[0]
	c.ui.visible=visibility[1]
	check(frame.save_png(OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join(tag+".png"))==OK,"captured "+tag)
	print("ARC_FRAME ",tag," size=",frame.get_size()," at=",hall.to_local(p.position)," aim=",c.aim())

func place_at(foot: Vector3):
	var at=hall.to_global(foot)
	p.global_position=at; p.target_pos=at; p.last_safe=at
	p.velocity=Vector3.ZERO; p.grounded=true; p.motion_guard.air_since=-1.

func pose_at(foot: Vector3,view: Vector3):
	place_at(foot)
	await look_at_showroom(view)

func look_at_showroom(view: Vector3):
	for i in 3:
		var to=hall.to_global(view)-p.camera.global_position
		p.yaw=atan2(-to.x,-to.z)
		p.pitch=atan2(to.y,Vector2(to.x,to.z).length())
		await step(4)

func click_button(label: String) -> bool:
	# The handset rises from below the screen. A button already exists
	# during that animation but a real pointer cannot hit it there.
	var b: BaseButton
	var at=Vector2.INF
	var settled=0
	for i in 60:
		await process_frame
		b=c.panel_body.find_child(label,true,false) as BaseButton
		if not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled: continue
		var center=b.get_global_transform_with_canvas()*(b.size*.5)
		settled=settled+1 if center.distance_to(at)<.2 and root.get_visible_rect().has_point(center) else 0
		at=center
		if settled>=2: break
	if not check(b is BaseButton and b.is_visible_in_tree() and not b.disabled,"visible enabled "+label):
		await photo("failed-"+label)
		return false
	var point=InputEventMouseMotion.new()
	point.position=at; point.global_position=at; root.push_input(point,true)
	var sent=[false]
	b.pressed.connect(func(): sent[0]=true,CONNECT_ONE_SHOT)
	var signing=label=="ArcConfirm" and gallery().channel=="desk"
	for down in [true,false]:
		var ev=InputEventMouseButton.new()
		ev.position=at; ev.global_position=at; ev.pressed=down; ev.button_index=MOUSE_BUTTON_LEFT
		root.push_input(ev,true)
		if signing and down:
			var balance=cash.cents
			await step(35)
			if not check(c.signatures.jobs.has(p.peer_id) and cash.cents==balance,"a half-signed quotation cannot spend money"): return false
			await photo("14-signature")
			await step(115)
	await step(9)
	if signing: return check(gallery().page=="receipt","hold to sign a counter order")
	if sent[0]: return true
	await photo("missed-"+label)
	return check(false,"mouse missed "+label+" at "+str(at)+", hovered: "+str(root.gui_get_hovered_control()))

func hit_e(station: String) -> bool:
	await aim(c.targets[station])
	c.update_interaction_prompt()
	if not check(c.aim()==station,"physical line of sight to "+station): return false
	key(KEY_E); key(KEY_E,false)
	await step(8)
	return check(c.modal_key==Motors.COUNTER and c.panel_body.has_node("ArcGallery"),"E opens sales folio: "+station)

func gallery(): return c.panel_body.get_node_or_null("ArcGallery")

# The normal route checks orders. This branch uses the original dealer
# targets twice, with a direction reversal during a threaded reread.
func wait_displays(count: int) -> bool:
	var start=Time.get_ticks_usec()
	var last=start
	var before=hall.detailed
	var peak=0
	for i in 360:
		await process_frame
		var now=Time.get_ticks_usec()
		peak=maxi(peak,now-last)
		last=now
		if hall.detailed!=before and not check(abs(hall.detailed-before)==1,"at most one display per draw"): return false
		before=hall.detailed
		if before==count and hall.reading.is_empty():
			print("ARC_STREAM count=",count," frames=",i+1," elapsed_us=",now-start," peak_us=",peak)
			return true
	return check(false,"display residency converges to "+str(count))

func display_shapes(with_detail: bool) -> Dictionary:
	var out={}
	for sku in hall.inventory:
		var key="arc_car_"+sku
		var target=c.targets[key]
		var stand=target.get_parent()
		if not check(stand.name=="Show_"+sku and stand.has_node("Footprint") and stand is StaticBody3D and target is Area3D,"physical display intact: "+sku): return {}
		var row=[target.get_instance_id(),c.targets["arc_card_"+sku].get_instance_id(),stand.global_transform,stand.get_child_count(),stand.get_rid()]
		out[sku]=row
		if sku=="motorcycle": continue
		var items=stand.get_children().filter(func(item): return item.has_node("Distant"))
		if not check(items.size()==1,"one model on "+sku): return {}
		var view=items.front()
		var far=view.get_node("Distant")
		var meshes=view.find_children("*","MeshInstance3D",true,false)
		var valid=far.is_visible_in_tree() and far.visibility_range_end==58. and view.scene_file_path==Motors.Cars.path_for(Motors.model(sku))
		if with_detail:
			valid=valid and view.has_node("Hull") and meshes.size()>1 and far.visibility_range_begin==32. and far.visibility_range_begin_margin==2.
		else:
			valid=valid and meshes.size()==1 and view.get_child_count()==1 and far.visibility_range_begin==0.
		if not check(valid,"intact far mesh and expected near layers: "+sku): return {}
		row.append([view.get_index(),view.name,far.mesh.get_surface_count(),far.get_instance_shader_parameter("body_coat"),far.get_instance_shader_parameter("rim_coat")])
		if with_detail:
			for part in meshes:
				row.append([view.get_path_to(part),part.transform,part.mesh.surface_get_array_index_len(0),part.visibility_range_end,part.visibility_parent])
	return out

func stream_route():
	hall=c.map.get_node("Buildings/ArcMotors")
	if not check(DisplayServer.get_name()!="headless" and qa_timing=="realtime","real-time display return"): return
	game.set_process(true); game.pointer.engaged=true
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false
	c.campaign_inventory.equip("none")
	var total=hall.inventory.size()-1
	if not check(total>0 and hall.displays.size()==total,"local shop indexes only retail cars"): return
	var entry=Vector3(.18,.042,8.04)
	var view=Vector3(0,1.45,-3.79)
	var remote=hall.to_local(c.ORIGIN+Vector3(59.935,.012,-63.102))
	await pose_at(entry,view)
	if not await wait_displays(total): return
	var models=display_shapes(true)
	if not check(models.size()==hall.inventory.size(),"complete initial geometry"): return
	var camera=c.handbook.phone.camera_app
	camera.prepare_scene()
	var heat=camera.thermal_scene
	var ids=[]
	for car in hall.displays:
		ids.append(car[1].get_node("Hull").get_child(0).get_instance_id())
	var rd=RenderingServer.get_rendering_device()
	var buffers=rd.get_memory_usage(RenderingDevice.MEMORY_BUFFERS)
	await pose_at(remote,view)
	if not await wait_displays(0): return
	await step(9)
	var cold=display_shapes(false)
	if not check(cold.size()==models.size(),"distant stock intact"): return
	for sku in cold:
		check(cold[sku]==models[sku].slice(0,cold[sku].size()),"same collision, targets and finish: "+sku)
	print("ARC_STORAGE cars=",total," buffers_before=",buffers," distant=",rd.get_memory_usage(RenderingDevice.MEMORY_BUFFERS))
	if not check(not ids.any(func(id): return heat.entries.has(id) or is_instance_id_valid(id)),"retired model instances and heat sources released"): return
	# Start reading; leave again before the current model has mounted.
	place_at(entry)
	for i in 12:
		await process_frame
		if not hall.reading.is_empty(): break
	if not check(not hall.reading.is_empty() and hall.detailed<total,"turned back during approach"): return
	await pose_at(remote,view)
	if not await wait_displays(0): return
	if not check(cold==display_shapes(false),"reversal leaves precisely the same proxies"): return
	# The player's body has not moved. A separate shot at the east
	# gate must not summon the fleet, a closer observer must do so.
	var observer=Camera3D.new()
	game.add_child(observer)
	observer.global_position=c.ORIGIN+Vector3(35.65,1.37,4.8)
	observer.look_at(hall.global_position)
	observer.make_current()
	await step(12)
	var clear=check(observer.current and hall.detailed==0 and hall.reading.is_empty(),"independent gate lens leaves the distant set in place")
	var gate=observer.global_position.distance_to(hall.global_position)
	check(gate>71. and gate<72. and hall.position.is_equal_approx(Corner.PLAZA),"independent lens measured at the J4 corner")
	# Move through the approach band, not into the near mesh. All the
	# displays must be resident before a camera reaches the 32 m swap.
	observer.global_position=hall.to_global(Vector3(0,1.71,64.))
	observer.look_at(hall.global_position)
	print("ARC_LENS gate_m=",gate," approach_m=",observer.global_position.distance_to(hall.global_position))
	var arrived=await wait_displays(total)
	p.camera.make_current()
	observer.free()
	if not (clear and arrived): return
	await pose_at(Vector3(5.6,.045,23.639),Vector3(0,5.84,6.52))
	if not check(display_shapes(true)==models,"all part paths, transforms, mesh sizes, HLOD ranges, paint and target identities restored"): return
	for i in 450:
		if heat.pending.is_empty(): break
		heat.pump_registry()
		await process_frame
	for car in hall.displays:
		var live=car[1].find_children("*","MeshInstance3D",true,false)
		check(live.all(func(m): return heat.entries.has(m.get_instance_id()) and heat.entries[m.get_instance_id()].source.get_ref()==m),"thermal sources restored: "+car[0])
	await photo("return-front",true)
	await pose_at(entry,view)
	await photo("return-door",true)
	for level in [1,2]:
		if Motors.stock(level,hall.inventory).is_empty(): continue
		var h=level*Motors.RISE
		await pose_at(Vector3(-8.144,h+.03,-.066),Vector3(2.19,h+1.62,-.22))
		await photo("return-floor-"+str(level+1),true)
	await pose_at(Vector3(2.02,.033,2.67),Vector3(5.64,.78,2.13))
	if not await hit_e("arc_car_jade"): return
	check(gallery().sku=="jade","returning to the same exhibit opens its own offer")
	c.close_panel()
	print("ARC_STREAM_FINISHED")

func route():
	if "--stream-display" in OS.get_cmdline_user_args():
		await stream_route()
		return
	tour_only=OS.get_cmdline_user_args().has("--gallery-tour")
	await showroom_route()
	check(reached_end,"completed the showroom route through "+("the signed quote preview" if tour_only else "payment, handover, save and overflow"))

func showroom_route():
	var orders_only=OS.get_cmdline_user_args().has("--orders-only")
	OS.set_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP","D1-05")
	game.set_process(true); game.pointer.engaged=true
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false
	handset=c.handbook.phone
	var d=c.model.data
	var f=d.five_day
	cash=c.social.account(1)
	stamps=game.hud.achievements.ledger
	hall=c.map.get_node_or_null("Buildings/ArcMotors")
	if not check(is_instance_valid(hall) and c.targets.has(Motors.DESK),"street, doors and advisor bound"): return
	check(hall.has_node("SideEast") and hall.has_node("SideWest") and hall.has_node("CornerWest") and hall.has_node("GlassAwning") and hall.has_node("WestEntry/SideAwning"),"two street windows and two glass canopies")
	check(hall.position.is_equal_approx(Vector3(59.65,0,72.24)) and not hall.has_node("AdWest") and not hall.has_node("Tower"),"showroom faces J4 without obstructions")
	var tower=c.map.get_node("Buildings/T04")
	check(tower.position.distance_to(Vector3(85.5,0,78.26))<.01 and tower.find_children("*","StaticBody3D",true,false).size()>0,"T04 retains the original building and collision on the former lot")
	for key in ["FEATURE-41","FEATURE-43"]:
		var tree=c.map.get_node_or_null("Decoration/"+key)
		check(not tree or tree.position.z>89.,"tree clear of both doors, windows and delivery spaces: "+key)
	check(StreetMap.location(hall.position)=="弧光 4S 店 · 1F" and StreetMap.location(Corner.bay_at(0)).ends_with("西侧交车区") and not StreetMap.location(tower.position).contains("弧光"),"map names the corner, west court and relocated building correctly")
	check(c.map.get_node("Navigation").navigation_mesh.has_meta("arc_corner"),"J4 surface installed with the district navigation mesh")
	check(Corner.restore_visitor(Corner.OLD_HALL).is_equal_approx(Motors.PLAZA) and Corner.restore_visitor(Vector3(79,0,71))==Vector3(79,0,71),"old visitors leave the sealed tower; T04 entrance remains a valid saved position")
	check_access()
	for i in Corner.BAYS.size():
		var old={"private":true,"park":[Corner.OLD_BAYS[i],0.,69.6,0.]}
		var moved=Corner.restore_park(old)
		check(Motors.Round.decode(moved).is_equal_approx(Corner.bay_at(i)) and moved[3]==Corner.YAW,"untouched older delivery migrates to space "+str(i+1))
		old.park[2]+=1.
		check(Corner.restore_park(old)==old.park,"player's own parking position is not a delivery")
	var roof=hall
	for level in ["Gallery2","Gallery3"]:
		if not hall.has_node(level): continue
		roof=hall.get_node(level)
		check(roof.has_node("GlassBridge") and roof.has_node("StairGlass") and roof.has_node("Panorama") and roof.has_node("SideWest"),"walk-on glass, stairs and two glass street fronts: "+level)
	check(roof.has_node("RoofLantern"),"daylight above the transverse aisle")
	check(stamps.tally(STAMP_BOOK)==0,"new profile: no sales stamps")
	if DisplayServer.get_name()!="headless" and not orders_only:
		root.size=Vector2i(1440,900)
		await process_frame
		var initial=hall.to_local(p.global_position)
		var look=Vector2(p.yaw,p.pitch)
		await pose_at(Vector3(1.8,.19,20.5),Vector3(0,6.65 if hall.has_node("Gallery2") else 2.45,6.52))
		await photo("day-front",true)
		await pose_at(Vector3(19.02,.04,15.41),Vector3(2.03,6.37 if hall.has_node("Gallery2") else 2.4,1.68))
		await photo("day-corner",true)
		await pose_at(Vector3(22.56,.195,-2.96),Vector3(10.67,5.32 if hall.has_node("Gallery2") else 2.4,-1.1))
		await photo("day-west",true)
		await pose_at(Vector3(.18,.126,8.04),Vector3(0,1.49,-3.51))
		await photo("day-door",true)
		await pose_at(Vector3(-.69,.042,3.936),Vector3(4.914,1.077,2.))
		await photo("day-jade",true)
		await pose_at(initial,initial+Vector3.FORWARD)
		p.yaw=look.x; p.pitch=look.y
	f.branches.network_repaired=true
	f.order={"number":f.codes.order,"camera":2,"glass":false,"due_day":2,"delivery":"door","status":"paid"}
	f.history=["D1-01","D1-02","D1-03","D1-04"]
	Rules.enter(c.model,"D1-05")
	var power=c.phone_power.ensure(1)
	power.settings.airplane=false
	c.phone_power.publish(); c.sync_state()
	handset.open("home",false)
	await step(8)
	if not await ready_phone(): return
	if not orders_only:
		await visit_showroom()
		if not failures.is_empty(): return
	else:
		c.close_panel()
		c.campaign_inventory.equip("none")
	await visit_counter()

func visit_showroom():
	handset.open("home",false)
	await photo("01-home")
	if not await click_button("Open_arcline"): return
	await photo("02-phone")
	if not check(gallery()!=null,"standalone app"): return
	var pocket={"ArcLocate":"到店导航","ArcList":"全部车型","ArcPaint":"选车漆"}
	for part in pocket:
		var label=pocket[part]
		var button=c.panel_body.find_child(part,true,false)
		check(button and button.accessibility_name==label and button.texture==button.POCKET and button.region==button.POCKET_RECTS[label],"unbroken printed label and transparent corners: "+label)
	check(not c.panel_body.find_child("ArcTrial",true,false),"mobile trial is navigation only")
	check(gallery().lineup==hall.inventory,"same offer in phone, peer projection and showroom")
	check(c.network_view(c.public).arc_stock==gallery().lineup,"only installed offers projected to peers")
	check(Motors.stock(1,["elva","jade","motorcycle"]).is_empty(),"a base-game room cannot advertise local optional models")
	for model in Motors.Cars.DUTY:
		check(not Motors.available(model) and not model in gallery().lineup and not c.targets.has("arc_car_"+model),"no display or quote for "+model)
	for item in gallery().lineup:
		check(c.targets.has("arc_car_"+item) and c.targets.has("arc_card_"+item),"physical vehicle and specification: "+item)
		var total=Motors.cost(item)
		check(Plates.EDITION[item][1]*100==total,"printed price = signed price for "+item)
		for n in Motors.TERMS:
			var sum=Motors.down(total,n)
			for i in n: sum+=Motors.instalment(total,n,i)
			check(sum==total,"balanced %d terms: "%n+item)
	if not await click_button("ArcList"): return
	await photo("03-list")
	if hall.has_node("Gallery3"):
		if not await click_button("ArcFloor3"): return
		await photo("03-coupe-list")
		if not await click_button("ArcPick_"+Motors.stock(2).back()): return
		await photo("03-coupe-photo")
		if not await click_button("ArcList"): return
		if not await click_button("ArcFloor1"): return
	if not await click_button("ArcPick_motorcycle"): return
	await photo("04-bike")
	if not await click_button("ArcLocate"): return
	await step(15)
	check(c.handbook.page=="map" and c.handbook.tracked_place==Motors.DESK and hall.selected=="motorcycle","navigation takes the current selection to the dealer")
	check_route("north entrance",hall.to_global(Vector3(0,.11,9.32)))
	await photo("05-map")
	c.close_panel()
	c.campaign_inventory.equip("none")
	await pose_at(Vector3(3.87,.195,20.52),Vector3(0,6.54 if hall.has_node("Gallery2") else 2.49,6.6))
	await photo("06-exterior",true)
	await pose_at(Vector3(21.56,.04,17.54),Vector3(1.2,6.68 if hall.has_node("Gallery2") else 2.4,2.))
	await photo("night-corner",true)
	await pose_at(Vector3(20.14,.04,-9.62),Vector3(9.57,3.42,-3.42))
	await photo("night-west",true)
	await pose_at(Vector3(13.62,.196,-1.175),Vector3(0,1.45,-1.54))
	check(c.targets[Motors.DESK].get_meta("approach")==hall.Interior.WEST_WALK,"arriving from the west uses the nearer entrance")
	if not await walk_line("automatic west door into 4S",hall.to_global(Vector3(9.28,.032,-1.175))): return
	check(hall.side_slide>.98 and hall.slide<.08,"delivery exit opens separately")
	if not await walk_line("unobstructed aisle from the west door",hall.to_global(Vector3(0,.032,-1.55))): return
	check(c.targets[Motors.DESK].get_meta("approach")==hall.Interior.DESK_WALK,"inside route advances to the advisor")
	await pose_at(Vector3(0,.195,10.47),Vector3(0,1.45,-3.8))
	if not await walk_line("automatic door into 4S",hall.to_global(Vector3(0,.032,5.14))): return
	check(hall.slide>1.1,"automatic doors open for a walking visitor")
	await pose_at(Vector3(0,.039,6.859),Vector3(0,1.54,-3.61))
	await photo("07-interior",true)
	await pose_at(Vector3(-2.58,.035,5.59),Vector3(-5.85,1.08,2.04))
	await photo("08-elva",true)
	await pose_at(Vector3(-2.14,.034,-.24),Vector3(-6.31,1.21,-3.78))
	await photo("09-motorcycle",true)
	await pose_at(Vector3(2.77,.033,-1.03),Vector3(6.71,1.456,-4.88))
	await photo("10-lounge",true)
	if hall.has_node("Gallery2"):
		await pose_at(Vector3(-4.22,.038,5.99),Vector3(-9.58,1.78,5.1))
		if not await stairs(1): return

func check_access():
	var nav=c.map.get_node("Navigation").neighborhood_map
	var desk=Motors.PLAZA+Vector3(0,.03,1.96)
	var start=Vector3(40.63,.03,56.83)
	var legs=[[start,desk,"intersection to advisor"],[start,Vector3(79,0,72.8),"T04 entrance"],[Vector3(73.5,0,64.76),Vector3(73.5,0,104),"service alley"]]
	for i in Corner.BAYS.size():
		var target=c.targets[Motors.BAY+str(i+1)]
		legs.append([desk,target.global_position-c.ORIGIN-Vector3.UP,"desk to bay "+str(i+1)])
	for leg in legs:
		var path=NavigationServer3D.map_get_path(nav,c.ORIGIN+leg[0],c.ORIGIN+leg[1],true)
		if not check(not path.is_empty() and path[0].distance_to(c.ORIGIN+leg[0])<.65 and path[-1].distance_to(c.ORIGIN+leg[1])<.65,"street navigation: "+leg[2]): continue
		var blocked=false
		for j in range(1,path.size()):
			var count=maxi(1,ceili(path[j-1].distance_to(path[j])/.2))
			for n in count:
				var v=path[j-1].lerp(path[j],float(n)/count)-c.ORIGIN
				if v.x>75 and v.x<96 and v.z>64.76 and v.z<91.76 and (v.x>84 or v.z>73.76): blocked=true
		check(not blocked,"T04 is not a shortcut: "+leg[2])

func check_route(title: String,target: Vector3):
	var route=c.handbook.navigation_route()
	if not check(route.status=="ready" and not route.path.is_empty(),"connected route to "+title+": "+route.status): return
	check(route.path[-1].distance_to(target)<.65,"route ends at "+title)

func visit_counter():
	await pose_at(Vector3(2.02,.033,2.67),Vector3(5.64,.78,2.13))
	if not await hit_e("arc_car_jade"): return
	await photo("11-display")
	if not check(gallery().channel=="exhibit" and gallery().sku=="jade" and not c.panel_body.find_child("ArcConfirm",true,false),"viewing a car is not signing an order"): return
	check(not c.panel_body.find_child("ArcTrial",true,false) and gallery().coat()==Motors.paint("jade"),"display starts with edition paint and cannot dispatch a vehicle")
	if not await click_button("ArcTerm24"): return
	if not await click_button("ArcReserve"): return
	var original=cash.cents
	if not tour_only:
		c.request(Motors.ACTION,"jade",Sales.quote(c,"desk","buy",24,298000,cash))
		check(cash.cents==original,"counter order out of reach is refused")
		c.request(Motors.ACTION,"jade",Sales.quote(c,"desk","trial",0,0,cash))
		check(c.rides.trials.leases.is_empty(),"a plinth is not the advisor")
	await pose_at(Vector3(0,.038,-1.654),Vector3(0,1.45,-4.54))
	await photo("12-advisor",true)
	if not await hit_e(Motors.DESK): return
	if not check(gallery().sku=="jade" and gallery().terms==24,"advisor remembers selected finish and term"): return
	if not await click_button("ArcTerm0"): return
	check(c.panel_body.find_child("ArcReview",true,false).disabled,"full-price payment unaffordable in a new save")
	if not await click_button("ArcTerm24"): return
	await photo("13-order")
	if not await select_paint(false): return
	if not tour_only and not await demonstrate(): return
	if not await click_button("ArcReview"): return
	await photo("14-review")
	check(gallery().quote==Sales.quote(c,"desk","buy",24,298000,cash,CAR_FINISH),"the signed quote binds both colours and finishes")
	if not check(cash.cents==original,"quote does not deduct funds"): return
	if tour_only:
		c.close_panel()
		reached_end=true
		return
	await purchase(original)

func stairs(index: int) -> bool:
	var h=(index-1)*Motors.RISE
	var upper=h+Motors.RISE
	if not await walk_line("reach flight "+str(index),hall.to_global(Vector3(-9.71,h+.03,6.04))): return false
	await look_at_showroom(Vector3(-9.68,h+4.52,-3.2))
	await photo("stairs-"+str(index),true)
	if not await walk_line("walk to level "+str(index+1),hall.to_global(Vector3(-9.68,upper+.03,-5.78))): return false
	if not check(c.residential_space.clear_position(c,p.position) and absf(p.position.y-h-Motors.RISE)<.15,"walkable upper landing"): return false
	if not await walk_line("turn onto the gallery floor",hall.to_global(Vector3(-8.102,upper+.03,-5.8)),false,.075): return false
	if not await walk_line("walk past rear bumper",hall.to_global(Vector3(-8.144,upper+.03,-.066))): return false
	await look_at_showroom(Vector3(2.19,upper+1.62,-.22))
	await photo("gallery-"+str(index+1),true)
	if index==2:
		await look_at_showroom(Vector3(-2.67,upper+3.48,-.89))
		await photo("skylight",true)
		await look_at_showroom(Vector3(-4.51,upper-.383,1.68))
		await photo("glass-aisle",true)
	var listing=Motors.stock(index).front()
	if not await hit_e("arc_card_"+listing): return false
	if not check(gallery().sku==listing,"the upstairs price stand selects its own car"): return false
	c.close_panel()
	if index==1 and hall.has_node("Gallery3"):
		if not await walk_line("continue to the next flight",hall.to_global(Vector3(-8.148,upper+.03,5.844))): return false
		if not await stairs(2): return false
		if not await walk_line("turn back around the stair spine",hall.to_global(Vector3(-8.103,upper+.03,5.82)),false,.075): return false
	if not await walk_line("return to the staircase",hall.to_global(Vector3(-8.147,upper+.03,-5.77))): return false
	if not await walk_line("arrive at the down sign",hall.to_global(Vector3(-9.72,upper+.03,-5.781))): return false
	if not await walk_line("walk down from level "+str(index+1),hall.to_global(Vector3(-9.68,h+.03,5.67))): return false
	return true

func check_coat(actor: Node3D,chosen: Dictionary,bike: bool) -> bool:
	if DisplayServer.get_name()=="headless": return true
	if not is_instance_valid(actor): return false
	var body=Motors.Round.Paint.pigment(chosen,false)
	var rim=Motors.Round.Paint.pigment(chosen,true)
	var shell_ok=false
	var wheel_ok=false
	for part in actor.find_children("*","MeshInstance3D",true,false):
		if not part.mesh or part.mesh.get_surface_count()==0 or not part.get_active_material(0) is ShaderMaterial: continue
		if bike:
			var value=part.get_instance_shader_parameter("tint")
			if value is Vector4:
				if value.is_equal_approx(body): shell_ok=true
				if value.is_equal_approx(rim): wheel_ok=true
		else:
			var shell=part.get_instance_shader_parameter("body_coat")
			var wheel=part.get_instance_shader_parameter("rim_coat")
			if shell is Vector4 and shell.is_equal_approx(body): shell_ok=true
			if wheel is Vector4 and wheel.is_equal_approx(rim): wheel_ok=true
		if shell_ok and wheel_ok: return true
	return false

func select_paint(bike: bool) -> bool:
	var expected=BIKE_FINISH if bike else CAR_FINISH
	if not await click_button("ArcPaint"): return false
	var folio=gallery()
	if not bike:
		if not await click_button("ArcFactory"): return false
		check(folio.atelier.draft.is_empty(),"factory paint is distinct from the alternate Elva")
		if not await click_button("ArcReset"): return false
		check(folio.atelier.draft==Motors.paint("jade"),"restore the display's own finish")
		if not await click_button("ArcTint_2946c6"): return false
		if not await click_button("ArcFinish_satin"): return false
	else:
		var field=folio.atelier.field
		check(field.get_global_rect().end.y+2<=folio.atelier.surfaces[2].get_global_rect().position.y,"phone colour field stays clear of the factory paint button")
		field.grab_focus()
		field.text="#9D2"; field.text_changed.emit(field.text)
		await step(3)
		check(folio.atelier.apply_key.disabled,"partial paint code cannot be accepted")
		field.text="#9D2150"; field.text_changed.emit(field.text)
		await step(3)
		field.release_focus()
		if not check(not folio.atelier.apply_key.disabled and folio.atelier.draft.get("body")=="9d2150","phone accepts custom uppercase body colour"): return false
	if not await click_button("ArcRim"): return false
	if not await click_button("ArcTint_"+expected.rim): return false
	if not await click_button("ArcFinish_"+expected.rim_finish): return false
	if not check(folio.atelier.draft==expected and check_coat(folio.booth.actor,expected,bike),"independent body and wheel materials on "+folio.sku+" preview"): return false
	if DisplayServer.get_name()!="headless":
		var turntable=folio.booth
		var yaw=turntable.yaw
		var drag=InputEventMouseMotion.new()
		drag.position=turntable.get_global_transform_with_canvas()*(turntable.size*.5)
		drag.global_position=drag.position
		root.push_input(drag,true)
		for down in [true,false]:
			var touch=InputEventMouseButton.new()
			touch.button_index=MOUSE_BUTTON_LEFT
			touch.position=drag.position; touch.global_position=drag.position; touch.pressed=down
			root.push_input(touch,true)
			if down:
				drag.relative=Vector2(26,4); drag.position+=drag.relative; drag.global_position=drag.position
				drag.button_mask=MOUSE_BUTTON_MASK_LEFT
				root.push_input(drag,true)
		await step(4)
		check(not is_equal_approx(yaw,turntable.yaw),"real pointer rotates the preview")
	await photo("mobile-paint" if bike else "advisor-paint")
	if not await click_button("ArcApply"): return false
	return check(folio.coat()==expected and not folio.atelier and folio.page=="browse","selecting paint returns to the current offer")

func advisor() -> bool:
	await pose_at(Vector3(0,.038,-1.654),Vector3(0,1.45,-4.54))
	return await hit_e(Motors.DESK)

func demonstrate() -> bool:
	var offers=c.rides.trials
	var d=c.model.data
	var marker=c.social.wallet_marker(cash)
	var fleet=d.watch_round.keys()
	var money=cash.cents
	var detail=Sales.quote(c,"desk","trial",0,0,cash)
	for model in Motors.Cars.DUTY:
		c.request(Motors.ACTION,model,detail)
		check(offers.leases.is_empty(),"no demonstration of duty vehicle "+model)
	c.request(Motors.ACTION,"elva",Sales.quote(c,"app","trial",0,0,cash))
	c.request(Motors.ACTION,"motorcycle",detail+":BAD.car..")
	c.request(Motors.ACTION,"jade",Sales.quote(c,"desk","buy",24,298000,cash)+":ffffff.missing..")
	if not check(offers.leases.is_empty() and money==cash.cents and d.watch_round.keys()==fleet,"no remote test drive or malformed paint accepted"): return false
	# The customer can withdraw a reservation. The collection clock runs
	# even without an occupied vehicle, and is not the driving clock.
	if not await click_button("ArcTrial"): return false
	var first=offers.for_driver(1)
	if not check(not first.is_empty() and gallery()==null,"trial dispatches a car without a payment sheet"): return false
	c.request(Motors.ACTION,"motorcycle",detail)
	check(offers.leases.size()==1 and offers.for_driver(1)==first,"one test drive per driver")
	handset.open("arcline",false)
	await step(12)
	if not await ready_phone(): return false
	var bay=offers.leases[first].bay
	if not await click_button("ArcLocate"): return false
	check(c.handbook.page=="map" and c.handbook.tracked_place==Motors.BAY+str(bay),"after booking the phone leads to the test car")
	check_route("trial pickup",c.targets[Motors.BAY+str(bay)].global_position-Vector3.UP)
	await photo("pickup-map")
	c.close_panel()
	c.campaign_inventory.equip("none")
	if not await advisor(): return false
	if not await click_button("ArcTrial"): return false
	if not check(offers.leases.is_empty() and not c.rides.vehicles.has(first),"advisor cancels an unclaimed car"): return false
	check(c.handbook.tracked_place.is_empty(),"cancelled reservation also removes its pickup pin")
	c.request(Motors.ACTION,"jade",Sales.quote(c,"desk","trial",0,0,cash,{}))
	var idle=offers.for_driver(1)
	if not check(not idle.is_empty() and offers.leases[idle].paint.is_empty() and offers.remaining(c,idle)==offers.PICKUP,"explicit factory paint, full collection time"): return false
	offers.leases[idle].until=d.total_time-.01
	await step(4)
	if not check(offers.leases.is_empty() and not c.rides.vehicles.has(idle),"unclaimed demonstrator expires without any rider"): return false
	if not await drive_sample(false): return false
	if not await advisor(): return false
	if not await click_button("ArcPick_motorcycle"): return false
	if not await drive_sample(true): return false
	if not await advisor(): return false
	if not await click_button("ArcPick_jade"): return false
	check(cash.cents==money and c.social.wallet_marker(cash)==marker and cash.get("auto_orders",{}).is_empty() and d.watch_round.keys()==fleet and stamps.tally(STAMP_BOOK)==0,"neither drive creates a payment, title, debt or achievement")
	return check(gallery().coat()==CAR_FINISH and gallery().terms==24,"trial retains the chosen body, rims and payment plan")

func drive_sample(bike: bool) -> bool:
	var sku="motorcycle" if bike else "jade"
	var chosen={} if bike else CAR_FINISH
	var rides=c.rides
	var book=rides.trials
	if not await click_button("ArcTrial"): return false
	var unit=book.for_driver(1)
	if not check(not unit.is_empty() and rides.vehicles.has(unit),"advisor dispatched "+sku): return false
	var lease=book.leases[unit]
	var v=rides.vehicles[unit]
	var data=c.model.data
	var rows=rides.snapshot()
	if not check(rows.has(unit) and rows[unit].size()==20 and rows[unit][19]==lease and rows[unit][18]==false and not lease.has("token") and (rows[unit][17]==null)==bike,"late peer sees separate lease, brake and correct cabin frame"): return false
	check(lease.sku==sku and lease.paint==chosen and lease.bay>0 and v.code==Motors.model(sku),"test vehicle matches selected edition and bay")
	check(not data.watch_round.has(unit) and unit not in cash.get("garage",[]) and not Motors.Round.assignment(data,unit),"trial is not a registration or paid patrol")
	check(not rides.may_drive({"peer_id":2},v) and rides.seat_for({"peer_id":2},v)<0 and rides.seat_for(p,v)==0,"only requester can enter the driver seat")
	var locator=v.locate_until
	c.request("ride_find",unit,str(v.generation))
	c.request("ride_paint",unit,v.paint_code+":ababab.matte..")
	c.request("ride_order",unit,"store")
	if not check(rides.vehicles.has(unit) and v.paint_code==Motors.Round.Paint.encode(chosen) and v.locate_until==locator,"no find, respray or garage commands on trial chassis"): return false
	if not bike: check(check_coat(v.model,chosen,false),"custom trial finish rendered on road car")
	var at=hall.to_local(v.frame.origin)
	check((v.frame.origin-c.ORIGIN).distance_to(Corner.bay_at(lease.bay-1))<.28 and absf(angle_difference(v.motion.yaw,Corner.YAW))<.01,"trial faces the west street")
	var pin=Motors.BAY+str(lease.bay)
	if not bike:
		handset.open("arcline",false)
		await step(12)
		if not await ready_phone() or not await click_button("ArcLocate"): return false
		if not check(c.handbook.tracked_place==pin,"pickup directions active before taking the wheel"): return false
		c.close_panel()
		c.campaign_inventory.equip("none")
		# Closing the phone starts the real put-away animation. Our jump to
		# the pickup space takes no time, unlike walking out of the showroom.
		for i in 90:
			if not p.inventory.busy(p): break
			await step()
		if not check(not p.inventory.busy(p),"phone put away before trying the door"): return false
	await pose_at(at+Vector3(0,.04,-1.27 if bike else -1.716),at+Vector3.UP*.83)
	await photo("pickup-"+sku)
	if not check(rides.nearest(p)==v and rides.blocked(p,v).is_empty(),"actual reachable test vehicle: "+rides.hint(p)): return false
	key(KEY_E); key(KEY_E,false)
	await step(82 if not bike else 38)
	if not check(v.seats[0]==1 and lease.started and book.remaining(c,unit)>book.PICKUP and (bike or v.ready_to_move()),"E starts a fresh driving clock on "+sku): return false
	check(c.handbook.tracked_place!=pin and c.notice_kind!="arc:trial","driving no longer directs the customer back to the pickup space")
	check(rides.seat_for({"peer_id":2},v)<0,"no pillion or front passenger on a solo test")
	check_snapshot(rides,unit)
	var origin=v.frame.origin
	# Actually clear the apron and cross the kerb at low speed. A wheel
	# turning against a bollard does not count as an accessible pickup.
	for i in 270:
		if v.frame.origin.x-c.ORIGIN.x<43.27: break
		if absf(v.motion.speed)<3.75: Input.action_press("forward")
		elif absf(v.motion.speed)>4.55: Input.action_release("forward")
		await step()
	Input.action_release("forward")
	print("ARC_ROAD ",sku," start=",origin-c.ORIGIN," end=",v.frame.origin-c.ORIGIN," speed=",v.motion.speed)
	if not check(origin.x-v.frame.origin.x>8.6 and absf(v.motion.speed)>.12,"drive the actual "+sku+" across the pavement onto the west street"): return false
	if DisplayServer.get_name()!="headless":
		check(rides.gauge.visible and rides.gauge.energy.begins_with("试驾") and not rides.gauge.trip,"driving timer, no patrol HUD")
		await photo("trial-"+sku)
	if bike:
		lease.until=data.total_time-.001
		await step(1)
		check(v.parking or not rides.riders.has(1),"expiry initiates a controlled stop")
	else:
		key(KEY_ESCAPE); key(KEY_ESCAPE,false)
	for i in 225:
		await step()
		if not book.leases.has(unit): break
	return check(not rides.riders.has(1) and not p.traversing and not rides.vehicles.has(unit) and not book.leases.has(unit) and p.global_position.is_finite(),"driver grounded before return of "+sku)

func check_snapshot(rides,unit: String):
	# Exercise the real receiver. No second game process and no
	# registration for a demonstrator, even on a mid-drive join.
	var remote=rides.get_script().new()
	var lane=Node3D.new()
	lane.visible=false
	c.map.add_child(lane)
	remote.c={"map":lane,"ORIGIN":c.ORIGIN,"game":{"authority":false},"public":{"watch_round":{},"total_time":c.model.data.total_time}}
	var source=rides.vehicles[unit]
	var waiting=source.shutter_brake
	var demo=rides.trials.leases.has(unit)
	if not demo: remote.c.public.watch_round[unit]=c.model.data.watch_round[unit].duplicate(true)
	for i in 3:
		source.shutter_brake=i==1
		var row=rides.snapshot()[unit]
		var length=20 if demo else 19 if i==1 else 18 if source.car else 16
		if not check(row.size()==length and (length<18 or (row[17]!=null)==source.car) and (length<19 or row[18]==(i==1)),"protocol 138 cabin and brake: "+unit+" frame "+str(i)): break
		var v=remote.receive_vehicle(unit,row,i*.05)
		check(v.shutter_brake==(i==1) and v.paint_code==source.paint_code and v.seats==source.seats,"receiver preserves seats, brake and paint")
		if demo:
			check(remote.trials.leases.get(unit)==rides.trials.leases[unit] and v.seats[0]==1 and not is_instance_valid(v.pad),"mid-drive lease restores driver and clock, no garage marker")
		else: check(remote.trials.leases.is_empty(),"no lease inferred from shutter brake or short frame")
	source.shutter_brake=waiting
	if remote.vehicles.has(unit): remote.retire(unit)
	check(remote.vehicles.is_empty() and remote.trials.leases.is_empty(),"retiring the client copy clears the lease")
	lane.free()

func purchase(original: int):
	for i in Corner.BAYS.size():
		var point=Corner.bay_at(i)
		var blocked=[]
		for item in Motors.installed():
			var kind=Motors.model(item)
			if item=="jade": continue
			if not c.rides.delivery_at(kind,point,Corner.YAW).origin.is_finite(): blocked.append(kind)
		check(blocked.is_empty(),"clear handover bay %02d, blocked models: "%(i+1)+str(blocked))
	var stale=gallery().quote
	if not await click_button("ArcConfirm"): return
	var key_car=gallery().unit
	print("ARC_BUY sku=jade page=",gallery().page," warning=",gallery().warning," bay=",gallery().bay," unit=",key_car," funds=",cash.cents)
	if not check(gallery().page=="receipt" and cash.cents==original-298000,"only the 10% down payment leaves the wallet"): return
	await photo("15-keys")
	var d=c.model.data
	var first_size=d.watch_round.size()
	check(d.watch_round[key_car].get("paint",{})==CAR_FINISH and cash.auto_orders[key_car].paint==CAR_FINISH and key_car in cash.garage,"signed body and wheel colours saved with the registration")
	check(stamps.tally(STAMP_BOOK)==1 and stamps.unlocked.has("just_looking"),"first paid receipt, not the test drive, awards the first key")
	if not check(gallery().bay>0 and c.rides.vehicles.has(key_car),"new car delivered in the west court"): return
	var vehicle=c.rides.vehicles[key_car]
	check_snapshot(c.rides,key_car)
	check(check_coat(vehicle.model,CAR_FINISH,false),"delivered private car wears the previewed paint")
	var point=hall.to_local(vehicle.frame.origin)
	var bay_point=Corner.bay_at(gallery().bay-1)
	check((vehicle.frame.origin-c.ORIGIN).distance_to(bay_point)<.28 and absf(angle_difference(vehicle.motion.yaw,Corner.YAW))<.01,"real chassis matches the receipt bay")
	check(vehicle.frame.origin.distance_to(Motors.Round.decode(d.watch_round[key_car].park)+c.ORIGIN)<.004,"chassis matches the parked position on disk")
	c.request(Motors.ACTION,"jade",stale)
	check(cash.cents==original-298000 and d.watch_round.size()==first_size,"replaying a signed quote cannot purchase a duplicate")
	if not await click_button("ArcDone"): return
	await pose_at(point+Vector3(4.7,.14,-3.55),point+Vector3.UP*.83)
	await photo("16-delivery",true)
	# The receipt promises a usable car, not a second showroom model.
	# Take the actual driver's seat and leave the car parked in its bay.
	await pose_at(point+Vector3(0,.04,-1.716),point+Vector3.UP*.83)
	if not check(c.rides.nearest(p)==vehicle and c.rides.blocked(p,vehicle).is_empty(),"driver can approach the delivered car: "+c.rides.hint(p)): return
	key(KEY_E); key(KEY_E,false)
	await step(82)
	if not check(vehicle.seats[0]==1 and vehicle.ready_to_move(),"E hands the buyer the driver's seat"): return
	key(KEY_E); key(KEY_E,false)
	await step(78)
	if not check(not c.rides.riders.has(1) and not p.traversing,"buyer steps out at the handover bay"): return
	handset.open("home",false)
	await step(6)
	if not await ready_phone(): return
	if not await click_button("Open_arcline"): return
	if not await click_button("ArcList"): return
	if not await click_button("ArcPick_motorcycle"): return
	if not await click_button("ArcTerm12"): return
	if not await select_paint(true): return
	if not await click_button("ArcReview"): return
	await photo("17-mobile-sign")
	if not await click_button("ArcConfirm"): return
	var bike=gallery().unit
	print("ARC_BUY sku=motorcycle page=",gallery().page," warning=",gallery().warning," bay=",gallery().bay," unit=",bike," funds=",cash.cents)
	if not check(gallery().page=="receipt" and cash.cents==original-298000-68990 and c.rides.vehicles.has(bike),"mobile motorcycle order delivered for ¥689.90"): return
	check(not bike in Bank.assets(d,cash),"financed motorcycle cannot secure a second loan")
	check_snapshot(c.rides,bike)
	check(cash.auto_orders[bike].paint==BIKE_FINISH and d.watch_round[bike].paint==BIKE_FINISH and check_coat(c.rides.vehicles[bike].model,BIKE_FINISH,true),"phone order delivered with custom body and wheels")
	check(stamps.tally(STAMP_BOOK)==4 and stamps.unlocked.has("six_wheels") and stamps.unlocked.has("twice_due") and stamps.unlocked.has("fuel_money"),"two loans, six wheels, less than ¥200 left after the second deposit")
	await photo("18-mobile-keys")
	var bay_key=Motors.BAY+str(gallery().bay)
	if not await click_button("ArcDone"): return
	check(c.handbook.page=="map" and c.handbook.tracked_place==bay_key and c.targets.has(bay_key),"pickup navigation points at the numbered bay")
	check_route("phone delivery",c.targets[bay_key].global_position-Vector3.UP)
	handset.open("arcline",false)
	await step(12)
	if not await click_button("ArcGarage"): return
	await photo("19-contracts")
	if not await click_button("ArcPeriod_"+bike): return
	if not await click_button("ArcConfirm"): return
	check(cash.auto_orders[bike].completed==0 and cash.cents==original-366990,"insufficient funds do not advance an instalment")
	check(not stamps.unlocked.has("outpace"),"rejected payment cannot earn early settlement")
	for model in Motors.Cars.DUTY:
		var previous=cash.cents
		c.request(Motors.ACTION,model,Sales.quote(c,"app","buy",12,100,cash))
		check(cash.cents==previous and not model in cash.get("garage",[]),"host refuses "+model)
	Motors.Cash.credit(d,c.member_tokens[1],700000,"专项验收 · 还款资金")
	c.sync_state()
	var credit=int(cash.cents)
	if not await click_button("ArcPeriod_"+bike): return
	var once=gallery().quote
	if not await click_button("ArcConfirm"): return
	check(cash.auto_orders[bike].completed==1 and cash.cents==credit-51742,"manual period posts exactly once")
	c.request(Motors.ACTION,bike,once)
	check(cash.auto_orders[bike].completed==1,"duplicate repayment rejected")
	if not await click_button("ArcGarage"): return
	if not await click_button("ArcSettle_"+bike): return
	if not await click_button("ArcConfirm"): return
	check(Motors.due(cash.auto_orders[bike])==0 and cash.cents==credit-620910 and bike in Bank.assets(d,cash),"early settlement clears the last cent and releases collateral")
	check(stamps.unlocked.has("outpace") and stamps.tally(STAMP_BOOK)==5,"early settlement earns the rear-view stamp")
	await photo("20-cleared")
	c.close_panel()
	var restored=c.model.get_script().new()
	if not check(restored.load_game(c.model.save_path) and not restored.loaded_backup,"read committed isolated save, not its backup"): return
	var token=c.member_tokens[1]
	var owner=restored.data.personal_wallets[token]
	check(owner.auto_orders==cash.auto_orders and owner.cents==cash.cents and restored.data.watch_round[key_car].paint==CAR_FINISH and restored.data.watch_round[bike].paint==BIKE_FINISH,"save restores both contracts, owner, paint and balance")
	for key_name in restored.data.watch_round: check("_demo" not in key_name,"temporary chassis absent after reload")
	if not check(restored.data.get("checkpoint",{}).has("five_day"),"a real retry checkpoint exists"): return
	# Distinguish a real rollback from the restore method declining to act.
	owner.cents=0
	restored.restore_checkpoint()
	var retry=restored.data.personal_wallets[token]
	check(retry.cents==cash.cents and retry.auto_orders==cash.auto_orders and restored.data.watch_round.has(bike),"story retry cannot separate the debit and both deliveries")
	await extra_deliveries(d,token)

func extra_deliveries(d: Dictionary,token: String):
	# Two live vehicles already occupy places. Buy another by phone at
	# full price, then fill the last place and test a stored delivery.
	Motors.Cash.credit(d,token,5000000,"专项验收 · 交车资金")
	c.sync_state()
	handset.open("arcline",false)
	await step(12)
	if not await ready_phone(): return
	var sku=Motors.stock(1).front() if hall.has_node("Gallery2") else "elva"
	if not await click_button("ArcList"): return
	if not await click_button("ArcFloor"+str(Motors.level(sku)+1)): return
	if not await click_button("ArcPick_"+sku): return
	if not await click_button("ArcTerm0"): return
	if not await click_button("ArcReview"): return
	var before=cash.cents
	if not await click_button("ArcConfirm"): return
	var car=gallery().unit
	if not check(gallery().page=="receipt" and cash.cents==before-Motors.cost(sku) and not Motors.owed(cash,car) and c.rides.vehicles.has(car),"full purchase of "+sku+" delivered without financing"): return
	check(stamps.unlocked.has("cash_keys") and stamps.tally(STAMP_BOOK)==6,"full-price keys finish all six sales stamps")
	var marker=c.social.wallet_marker(cash)
	var expected=cash.cents
	for proposal in [[12,1],[6,68990]]:
		c.request(Motors.ACTION,"motorcycle",Sales.quote(c,"app","buy",proposal[0],proposal[1],cash))
	check(cash.cents==expected and c.social.wallet_marker(cash)==marker,"invalid term and forged price cannot charge the account")
	# Make a single save impossible: the current temporary save is a file,
	# not a directory. The next real order must still get this serial.
	var path=c.model.save_path
	var candidate=Motors.Round.next_key(d.watch_round,"motorcycle")
	var prior=d.checkpoint
	c.model.save_path=path.path_join("blocked")
	c.request(Motors.ACTION,"motorcycle",Sales.quote(c,"app","buy",24,68990,cash))
	c.model.save_path=path
	check(c.model.deposit.get("ok")==false and cash.cents==expected and c.social.wallet_marker(cash)==marker and is_same(d.checkpoint,prior),"write failure restores the wallet, ledger and retry point")
	check(not (candidate in cash.garage or cash.auto_orders.has(candidate) or d.watch_round.has(candidate) or c.rides.vehicles.has(candidate)),"failed save leaves no vehicle or finance contract")
	var ordered=[]
	for i in 2:
		var id=Motors.Round.next_key(d.watch_round,"motorcycle")
		c.request(Motors.ACTION,"motorcycle",Sales.quote(c,"app","buy",24,68990,cash))
		await step(3)
		if not check(id in cash.garage and cash.auto_orders.has(id),"additional motorcycle registered exactly once"): return
		ordered.append(id)
	check(c.rides.vehicles.has(ordered.front()) and not c.rides.vehicles.has(ordered.back()) and d.watch_round[ordered.back()].park.is_empty(),"when all four bays are occupied, only the next order goes into storage")
	check(cash.cents==expected-137980 and Motors.valid(cash,d.watch_round),"private serials and financed contracts remain distinct")
	c.close_panel()
	if not await advisor(): return
	if not await click_button("ArcTrial"): return
	if not check(c.rides.trials.leases.is_empty() and gallery()!=null and "空位" in gallery().warning and cash.cents==expected-137980,"full handover court declines a trial instead of storing a car"): return
	c.close_panel()
	if not await read_stamps(): return
	reached_end=true

func read_stamps() -> bool:
	var read=stamps.get_script().new()
	read.open("--development" in game.boot_args)
	if not check(read.tally(STAMP_BOOK)==6 and read.unlocked==stamps.unlocked,"new local stamp ledger restores every award from disk"): return false
	handset.open("achievements",false)
	await step(15)
	if not await ready_phone(): return false
	var album=c.panel_body.find_child("PhoneAchievements",true,false)
	if not check(album!=null and album.ledger==stamps,"phone uses the current player's stamp collection"): return false
	if not await click_button("StampSection6"): return false
	check(album.motors.selected and album.motors.tally=="6 / 6" and album.motors.size.x>album.grid.size.x*.94,"full-width collector ticket carries the owner's live count")
	if not await click_button("StampRow0"): return false
	check(album.size.x<=album.scroll.size.x and album.rows[5].visible,"new section fits the phone with all six records")
	await photo("21-key-album")
	if not await click_button("StampRow4"): return false
	album.scroll.ensure_control_visible(album.detail)
	await step(5)
	if not check(album.selected=="twice_due" and album.picture.texture_normal!=null and album.condition.text==stamps.description("twice_due"),"phone shows the two-loan condition and the new print"): return false
	await photo("22-debt")
	if not await click_button("InspectPrint"): return false
	check(not album.motors.visible and album.spread.vertical,"print inspection hides the section ticket")
	await photo("23-debt-print")
	c.close_panel()
	return true
