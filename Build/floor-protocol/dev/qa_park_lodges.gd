extends SceneTree
## Headless first-person walk, in an empty QA profile. Use -- --development
## --five-day-dev and optionally --loader for the paged scene loader.
class Pointer extends "res://scripts/pointer_policy.gd":
	func owns_focus() -> bool: return true
	func _desktop_capture_allowed() -> bool: return false
	func gameplay() -> bool: return true

const SAVE="user://qa-park-lodges.json"
const Jobs=preload("res://scripts/campaign/neighborhood_jobs.gd")
const Civic=preload("res://scripts/campaign/civic_jobs.gd")
const Items=preload("res://scripts/campaign/physical_items.gd")
const Chart=preload("res://scripts/campaign/phone_map.gd")
var game
var c
var p
var nav: RID
var failures=[]

func _initialize(): run.call_deferred()

func check(ok: bool,what: String) -> bool:
	if ok: print("PASS ",what)
	else:
		failures.append(what)
		push_error(what)
	return ok

func approach(key: String) -> Vector3:
	var area=c.targets[key]
	return area.get_parent().to_global(area.get_meta("approach"))

func target(key: String) -> bool:
	var n=c.targets[key]
	var eye=p.global_position+Vector3.UP*1.64
	var dir=(n.global_position-eye).normalized()
	p.yaw=atan2(-dir.x,-dir.z)
	p.pitch=asin(dir.y)
	p.camera.global_position=eye
	p.camera.look_at(n.global_position)
	var hit=c.aim()
	var aimed=Items.aimed(p,n,c.Reach.RANGE)
	if not aimed:
		var query=PhysicsRayQueryParameters3D.create(eye,eye+dir*c.Reach.RANGE,13)
		query.collide_with_areas=true
		query.exclude=[p.get_rid()]
		var ray=p.get_world_3d().direct_space_state.intersect_ray(query)
		print("AIM ",dir," from ",eye-c.ORIGIN," live=",Items.live(p)," collider=",ray.collider.get_path() if not ray.is_empty() else "none")
	return check(hit==key and aimed and c.Reach.accessible(p,n),"aim and reach "+key+" (hit "+hit+")")

func walk(label: String,goal: Vector3) -> bool:
	var path=NavigationServer3D.map_get_path(nav,p.global_position,goal,true)
	if path.is_empty() or path[-1].distance_to(goal)>.24:
		print("ROUTE ",label," to ",goal-c.ORIGIN," path=",path)
		return check(false,"route to "+label)
	var previous=p.position
	var still=0
	var i=1
	p.pitch=0.
	for frame in 750:
		if i==path.size(): break
		var delta=path[i]-p.global_position
		delta.y=0
		if delta.length()<.086: i+=1; continue
		p.yaw=atan2(-delta.x,-delta.z)
		Input.action_press("forward")
		await physics_frame
		still=still+1 if p.position.distance_to(previous)<.001 else 0
		previous=p.position
		if still>30: break
	Input.action_release("forward")
	for frame in 5: await physics_frame
	var reached=p.global_position.distance_to(goal)<.255
	if not reached:
		print("WALK ",label," at ",p.global_position-c.ORIGIN," to ",goal-c.ORIGIN," leg ",i,"/",path.size())
		for hit in p.get_slide_collision_count(): print("CONTACT ",p.get_slide_collision(hit).get_collider().get_path())
	return check(reached and c.residential_space.supported(c,p.global_position),"walk to "+label)

func press(code: int) -> bool:
	return c.input(preload("res://dev/pointer_phone_input.gd").field_event(code))

func capture(label: String):
	if DisplayServer.get_name()=="headless" or "--photos" not in OS.get_cmdline_user_args(): return
	for frame in 16: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join(label+".png"))

func panel_button(caption: String) -> Button:
	for button in c.panel_body.find_children("*","Button",true,false):
		if button.text==caption and button.is_visible_in_tree() and not button.disabled: return button
	return null

func register_desk():
	var power=c.phone_power.ensure(1)
	power.level=80; power.settings.cellular=true; power.cellular_seconds=600
	c.phone_power.publish()
	c.handbook.open("pets",false)
	await capture("park-directory")
	var go=panel_button("导航到寄养屋")
	if check(go!=null,"online pet directory offers the desk"):
		go.pressed.emit()
		check(c.handbook.page=="map" and c.handbook.destination()=="pet_keeper","directory starts a route to the keeper")
	c.close_panel()

func find_hound():
	c.handbook.tracked_place="civic_park"
	c.handbook.open("pets",false)
	await capture("park-family")
	await check_location(false)
	# A teammate leads the dog underground while the directory is open.
	# A click should use the new position, not the old card's snapshot.
	c.handbook.open("pets",false)
	var live=c.public
	var at: Vector3=c.map.get_node("Entrances/M").get_meta("tunnel_position")
	c.public=live.duplicate(true)
	c.public.companions.hound.position=[at.x,at.y,at.z]
	await check_location(true)
	c.public=live
	check(c.handbook.destination()=="civic_park","finding a dog preserves the active task")
	c.close_panel()
	c.handbook.tracked_place=""

func check_location(below: bool):
	var find_pet=panel_button("找它")
	if not check(find_pet!=null,"adopted hound can be located from the phone"): return
	var at=c.public.companions.hound.position
	find_pet.pressed.emit()
	if not below: await capture("park-find")
	var maps=c.panel_body.find_children("*","Control",true,false).filter(func(node):return node.get_script()==Chart)
	check(c.handbook.page=="map" and maps.size()==1 and maps[0].below()==below and maps[0].center.distance_to(Vector2(at[0],at[2]))<.01,"find on "+("metro platform" if below else "street"))

func check_hound_card(status: String):
	for frame in 3: await process_frame
	var labels=c.panel_body.find_children("*","Label",true,false).map(func(node):return node.text)
	var portrait=preload("res://scripts/campaign/phone_avatar.gd").pet("hound")
	var faces=c.panel_body.find_children("*","TextureRect",true,false)
	var name_on_card="我的斑斑" if c.public.get("companions",{}).has("hound") else "斑斑"
	check(name_on_card in labels and status in labels and faces.any(func(face):return face.texture==portrait),"hound portrait and status: "+status)
	var width=c.panel.get_parent().size.x
	check(c.panel.position.x>width*.6 and c.panel.get_rect().end.x<=width,"care panel leaves the dog in view")

func meet_hound() -> bool:
	if not await walk("meet the hound",approach(Jobs.target("feeding",1))) or not target("pet_hound"): return false
	if not check(c.actions.hints("pet_hound")=="[ E ] 认识斑斑" and press(KEY_E) and c.modal_key=="field_choices","meet a dog before adoption"): return false
	await check_hound_card("等待领养 · 照护费 ¥380")
	check(c.field_panel.keys.is_empty() and not panel_button("跟随我") and not c.public.get("companions",{}).has("hound"),"no care commands or adoption away from the keeper")
	await capture("park-meet")
	return check(press(KEY_ESCAPE) and not c.panel.visible,"Esc leaves introduction")

func command_hound(code: Key,expected: String) -> bool:
	if not check(press(MOUSE_BUTTON_LEFT) and c.modal_key=="field_choices","左键 opens pet commands"): return false
	await check_hound_card(("跟随中" if code==KEY_2 else "原地等待")+" · 今日待喂食")
	if not check(panel_button("跟随我") and panel_button("原地等待") and panel_button("喂食 · 食物 ×1"),"follow, stay and feed are accessible"): return false
	if code==KEY_2: await capture("park-commands")
	return check(press(code) and not c.panel.visible and c.model.data.companions.hound.mode==expected,"pet command: "+expected)

func feed_hound() -> bool:
	c.model.data.supplies.food+=2
	Items.reconcile(c,1)
	c.public=c.model.public_view()
	var bag=Items.bag(c.model.data,c.member_tokens[1])
	var before=bag.food
	if not check(press(MOUSE_BUTTON_LEFT) and press(KEY_3) and not c.panel.visible and bag.food==before-1,"feed from the player's bag"): return false
	if not check(press(MOUSE_BUTTON_LEFT) and c.modal_key=="field_choices","reopen after feeding"): return false
	await check_hound_card("跟随中 · 今日已喂食")
	check(not panel_button("喂食 · 食物 ×1") and not c.field_panel.keys.has(KEY_3) and panel_button("原地等待"),"no second meal offered")
	if not check(press(KEY_ESCAPE) and not c.panel.visible,"Esc leaves care controls"): return false
	# Let the eating gesture finish before asking the dog to walk again.
	c.model.data.total_time+=4.1
	c.public=c.model.public_view()
	var today=c.public
	c.public=today.duplicate(true)
	c.public.day+=1
	var tomorrow=c.actions.collect("pet_hound",true)
	check(tomorrow.any(func(row):return row.value=="feed:hound"),"meal returns on the next day")
	c.public=today
	c.actions.collect("pet_hound",true)
	return true

func order(key: String,action: String,value: String,earlier: Dictionary={}) -> bool:
	if not target(key): return false
	var handled=press(KEY_E)
	if not check(handled and c.actions.talking==key and is_instance_valid(c.actions.camera) and c.actions.camera.current,"E opens "+key):
		print("INPUT handled=",handled," focus=",game.pointer.focused," blocked=",game.ui_block," modal=",c.modal_key," talking=",c.actions.talking," camera=",root.get_camera_3d())
		return false
	var speaker="寄养员 · 阿岚" if key=="pet_keeper" else "园艺管理员"
	check(c.actions.speaker.text==speaker and not c.actions.textbox.source_text.is_empty(),"counter greeting from "+speaker)
	var chosen=""
	for option in c.actions.collect(key,true):
		if option.action==action and option.value==value:
			chosen=c.actions.choice_id(option)
			break
	if not earlier.is_empty():
		var old=c.actions.choice_id(earlier)
		check(not old.is_empty() and old!=chosen,"asking about the job is not collecting the reward")
		c.actions.submit_choice(old)
		check(not Civic.state(c.public,value).paid,"stale question cannot resolve to a new dialogue choice")
		c.request(action,earlier.request_value,key)
		check(not Civic.state(c.public,value).paid,"a delayed question cannot collect at the host")
	if not chosen.is_empty(): c.actions.submit_choice(chosen)
	else: print("CHOICES ",key," ",c.actions.options)
	c.actions.finish()
	return check(not chosen.is_empty(),"choose "+action+" "+value)

func arrive(key: String) -> bool:
	c.handbook.tracked_place=key
	var route=c.handbook.navigation_route()
	check(route.status=="ready" and route.goal.distance_to(approach(key))<.01 and route.path[-1].distance_to(route.goal)<.24,"phone route ends at "+key+" queue")
	c.handbook.tracked_place=""
	return await walk(key,approach(key))

func chalk(office: Node3D,expected: String):
	c.civic_view.update(c)
	var message=office.get_node("Chalk").text
	check(message==expected,"chalkboard: "+message+" (expected "+expected+")")

func garden_job(office: Node3D):
	chalk(office,"请帮忙收落叶")
	if not await arrive("civic_park") or not order("civic_park","civic_visit","park"): return
	if not check(not Civic.state(c.public,"park").is_empty(),"accept park clean-up"): return
	var pending=c.actions.collect("civic_park",true).filter(func(row):return row.action=="civic_visit")
	if not check(pending.size()==1 and pending[0].get("request_value")=="park:ask","pending question before work"): return
	chalk(office,"已收 0 / 2 袋")
	for i in 2:
		var key=Civic.target("park",i)
		if not await walk(key,approach(key)) or not target(key): return
		if not check(press(KEY_E) and Civic.state(c.public,"park").step==i+1,"collect leaves "+str(i)): return
		chalk(office,"已收 1 / 2 袋" if i==0 else "收齐啦，来领工钱")
	if not await arrive("civic_park") or not order("civic_park","civic_visit","park",pending[0]): return
	check(Civic.state(c.public,"park").paid,"turn in park clean-up")
	chalk(office,"多谢帮忙")

func check_time(office: Node3D,h: int,m: int,night: bool):
	c.neighborhood_environment.sync_clock(c,h*60+m,night)
	var short=Vector3.UP.rotated(Vector3.BACK,-TAU*(h+m/60.)/12.)
	var long_hand=Vector3.UP.rotated(Vector3.BACK,-TAU*m/60.)
	check(office.get_node("Hour").basis.y.distance_to(short)<.0001 and office.get_node("Minute").basis.y.distance_to(long_hand)<.0001,"wall clock at %02d:%02d"%[h,m])

func feeding_stations():
	# Neighbour errands are gated by the five-day story. Exercise the physical
	# stations with an accepted job, without changing the campaign's rules.
	c.model.data.home_tasks.parcel_done=true
	c.model.data.neighbor_jobs={}
	for key in Jobs.ORDER:
		if key=="feeding": break
		c.model.data.neighbor_jobs[key]={"accepted":true,"completed":range(Jobs.JOBS[key].steps),"paid":true}
	Jobs.visit(c.model,"feeding")
	c.public=c.model.public_view()
	c.household_view.update_jobs()
	for i in 2:
		var key=Jobs.target("feeding",i)
		if not await walk(key,approach(key)) or not target(key): return
		var area=c.targets[key]
		var allowed=c.Layout.job_space(c,key,p.global_position)
		Jobs.work(c.model,key,{"id":1,"layout_revision":c.Layout.REVISION,"job_room_valid":allowed})
		c.public=c.model.public_view()
		c.household_view.update_jobs()
		check(area.collision_layer==0 and area.get_parent().get_node("Complete").is_visible_in_tree(),"fill "+key)

func exercise(lodges: Node3D):
	var kennel=lodges.get_node("BoardingHouse")
	var office=lodges.get_node("PottingHouse")
	for pair in [[kennel,c.companions.keeper],[office,c.map.get_node("District/PocketPark/园艺管理员")]]:
		var clerk=pair[1]
		var queue=pair[0].get_node("Queue")
		check(Chart.location(c.map.to_local(queue.global_position))==pair[0].get_node("ShopName").text.replace(" ",""),"map names "+str(pair[0].name))
		check(clerk.global_position.distance_to(pair[0].get_node("Staff").global_position)<.01 and clerk.global_basis.z.dot(clerk.global_position.direction_to(queue.global_position))>.98,str(pair[0].name)+" staffed and facing customer")
		check(not c.residential_space.clear_position(c,clerk.global_position),"counter blocks walking through staff")
		var restored=c.residential_space.restore_position(c,clerk.global_position,queue.global_position)
		check(c.residential_space.clear_position(c,restored),"old plaza saves recover outside "+str(pair[0].name)+" furniture")
	var lamps=c.neighborhood_environment.lamps
	check_time(office,10,27,false)
	var day=lamps.opal.emission_energy_multiplier
	check_time(office,20,20,true)
	check(lamps.lodges.size()==4 and lamps.opal.emission_energy_multiplier>day and lamps.lodges[0].light_energy>1.,"porch and room lights follow dusk")
	check_time(office,0,0,true)
	check_time(office,11,0,false)
	await garden_job(office)
	await walk("potting shed",office.get_node("Interior").global_position)
	await walk("glasshouse",office.get_node("Seedlings").global_position)
	await walk("passage",c.ORIGIN+Vector3(-50.82,.19,20.93))
	await register_desk()
	if not await meet_hound(): return
	if not await arrive("pet_keeper") or not order("pet_keeper","pet","intro"): return
	var log_entries=c.public.get("dialogue_log",[])
	check(not log_entries.is_empty() and log_entries.back().speaker=="寄养员 · 阿岚","keeper transcript")
	check(not c.actions.collect("pet_keeper",true).any(func(row):return row.action=="job_visit" or "免费领养" in row.text),"five-day keeper only offers available services")
	var wallet=c.State.Accounts.ensure(c.model.data,c.member_tokens[1])
	wallet.cents=60000
	var card=kennel.get_node("Record_hound")
	check(card.text=="斑斑 ¥380","boarding photograph before adoption")
	if not order("pet_keeper","pet","buy:hound"): return
	if not check(c.public.get("companions",{}).has("hound") and wallet.cents==22000,"adopt hound at new counter"): return
	c.civic_view.update(c)
	check(card.text=="斑斑 ¥380" and kennel.get_node("Record_dog").text=="小黑 ¥480" and kennel.get_node("Record_shepherd").text=="阿牧 ¥480","prices stay visible to other buyers")
	var offers=c.actions.collect("pet_keeper",true).map(func(row):return row.value)
	check("buy:hound" not in offers and "buy:dog" not in offers and "buy:shepherd" not in offers,"no second offer to the same buyer")
	await find_hound()
	await feeding_stations()
	if not target("pet_hound"): return
	var hound=c.companions.animals.hound
	if not check(press(KEY_E) and c.model.data.companions.hound.gesture_until>c.public.total_time,"E pets the adopted hound"): return
	if not await command_hound(KEY_1,"follow"): return
	if not await command_hound(KEY_2,"stay"): return
	if not await command_hound(KEY_1,"follow"): return
	if not await feed_hound(): return
	await walk("sleeping bays",kennel.get_node("Interior").global_position)
	for i in 240:
		c.companions.tick(1./60.)
		await physics_frame
		if kennel.to_local(hound.global_position).z<-.15: break
	check(kennel.to_local(hound.global_position).z<-.15,"hound follows through door")
	await walk("shared yard",c.ORIGIN+Vector3(-41.48,.18,21.28))
	for i in 240:
		c.companions.tick(1./60.)
		await physics_frame
		if kennel.to_local(hound.global_position).z>2.: break
	check(kennel.to_local(hound.global_position).z>2.,"hound returns to yard")
	# Reuse the same two houses for a later day, then restore this view.
	var live=c.public
	c.public=live.duplicate(true)
	c.public.day=3; c.public.companions={}
	c.civic_view.update(c)
	check(kennel.get_node("KeeperName").text=="暂停寄养" and card.text=="斑斑","closed counter and fresh household")
	c.handbook.open("pets",false)
	check(c.handbook.page=="shop" and c.handbook.phone.apps.store_section=="宠物寄养" and not panel_button("导航到寄养屋"),"phone does not route to an unstaffed desk")
	await capture("park-closed")
	c.close_panel()
	c.public=live
	c.civic_view.update(c)
	check(kennel.get_node("KeeperName").text=="寄养员  阿岚" and card.text=="斑斑 ¥380","restored household and staff plate")

func pet_party():
	# Use the normal host handlers, both wallets and the local counter UI.
	var pets=c.State.Companions
	var queue=approach("pet_keeper")
	game.roster[2]={"name":"小周","role":1}
	game._spawn_player(2)
	var guest=game.players[2]
	guest.set_physics_process(false)
	c.member_tokens[2]="b".repeat(64)
	guest.global_position=queue
	var first=c.social.account(2)
	var second=c.social.account(1)
	await physics_frame
	c.perform(2,"pet","buy:hound","pet_keeper")
	if not check(first.cents==342000 and second.cents==380000 and pets.mine(c.public,2)=="hound","guest registers the first hound"): return
	guest.global_position=queue+Vector3.RIGHT*5
	p.global_position=queue; p.velocity=Vector3.ZERO
	await physics_frame
	var offers=c.actions.collect("pet_keeper",true).map(func(row): return row.value)
	check(offers.has("buy:hound") and offers.has("buy:dog") and offers.has("buy:shepherd"),"the local player can still choose any breed")
	await register_desk()
	if not order("pet_keeper","pet","buy:hound"): return
	c.companions.tick(1./60.)
	if not check(second.cents==342000 and pets.mine(c.public,1)=="hound_2" and c.targets.has("pet_hound_2"),"local player buys the same breed at the desk"): return
	c.perform(1,"pet","buy:dog","pet_keeper")
	check(second.cents==342000 and c.public.companions.size()==2 and not c.actions.collect("pet_keeper",true).any(func(row): return row.value.begins_with("buy:")),"second choice rejected even with enough money")
	var mine=c.companions.animals.hound_2
	var other=c.companions.animals.hound
	for i in 12:
		await physics_frame
		c.companions.tick(1./60.)
	check(mine.global_position.distance_to(other.global_position)>1.1 and mine.is_on_floor() and other.is_on_floor(),"two distinct grounded dogs")
	check(not c.actions.collect("pet_hound",true).any(func(row):return row.value.begins_with("follow:")),"teammate dog does not offer a handoff")
	p.global_position=mine.global_position+Vector3.RIGHT*1.45
	p.velocity=Vector3.ZERO
	await physics_frame
	if not target("pet_hound_2"): return
	if not check(press(MOUSE_BUTTON_LEFT) and c.modal_key=="field_choices","左键 opens commands on the second dog"): return
	await capture("pet-party-commands")
	if not check(press(KEY_1) and c.model.data.companions.hound_2.leader==c.member_tokens[1] and c.model.data.companions.hound.mode=="stay","follow addresses only the second hound"): return
	c.handbook.open("pets",false)
	await capture("pet-party-phone")
	var labels=c.panel_body.find_children("*","Label",true,false).map(func(node):return node.text)
	check("我的宠物" in labels and "队友的宠物" in labels and "斑斑·2号" in labels and labels.find("斑斑·2号")<labels.find("斑斑"),"my hound is listed first")
	var locate=panel_button("找它")
	if not check(locate!=null,"locate the second hound"): return
	locate.pressed.emit()
	await capture("pet-party-map")
	var maps=c.panel_body.find_children("*","Control",true,false).filter(func(node):return node.get_script()==Chart)
	check(maps.size()==1 and maps[0].center.distance_to(Vector2(mine.position.x,mine.position.z))<.01,"map centers on my dog, not the first of this breed")
	c.close_panel()
	var original=c.public
	c.public=original.duplicate(true)
	c.public.companions.erase("hound_2")
	c.companions.setup(c)
	await process_frame
	check(not c.targets.has("pet_hound_2") and not is_instance_valid(mine),"rewind retires the extra target")
	c.public=original
	c.companions.setup(c)
	var at=original.companions.hound_2.position
	check(c.targets.has("pet_hound_2") and c.companions.animals.hound_2.position.distance_to(Vector3(at[0],at[1],at[2]))<.01,"snapshot restores the extra actor")
	for number in range(3,9): pets.grant(c.model.data,"hound",str(number).repeat(64))
	c.public=c.model.public_view()
	for i in 20:
		await physics_frame
		c.companions.tick(1./60.)
	var positions=[]
	for key in c.public.companions:
		var dog=c.companions.animals[key]
		check(dog.is_on_floor() and c.targets["pet_"+key]==dog.area and not positions.any(func(pos): return pos.distance_to(dog.position)<1.),"grounded with a distinct target: "+key)
		positions.append(dog.position)

func run():
	var args=OS.get_cmdline_user_args()
	if "--development" not in args or OS.get_environment("FLOOR_PROTOCOL_QA_DIR").is_empty() or FileAccess.file_exists(SAVE):
		quit(2); return
	root.unfocusable=true
	game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	while not game.boot_ready: await process_frame
	# Synthetic input only: the off-screen window must not compete for
	# desktop focus or subscribe this pointer to native focus changes.
	game.pointer=Pointer.new(); game.pointer.game=game; game.pointer.focused=true
	c=game.campaign
	c.model.save_path=SAVE
	if "--loader" in args: await game.campaign_loading.begin(false)
	else: game.start_campaign(false)
	p=game.local_player
	game.set_process(false); game.set_physics_process(false); c.set_process(false)
	p.process_mode=Node.PROCESS_MODE_ALWAYS; game.ui_block=false
	p.position=c.ORIGIN+Vector3(-40.7,.19,21.4)
	p.target_pos=p.position; p.velocity=Vector3.ZERO
	nav=c.map.get_node("Navigation").neighborhood_map
	# The first iteration can publish an empty map before the region worker
	# commits its polygons. Wait for a projected point on this very plaza.
	for i in 600:
		await physics_frame
		if i%12==0 and NavigationServer3D.map_get_iteration_id(nav)>0:
			if NavigationServer3D.map_get_closest_point(nav,p.global_position).distance_to(p.global_position)<.3: break
	print("PARK_NAV iteration=",NavigationServer3D.map_get_iteration_id(nav)," at=",p.global_position-c.ORIGIN," closest=",NavigationServer3D.map_get_closest_point(nav,p.global_position)-c.ORIGIN)
	var lodges=c.map.get_node_or_null("Buildings/ParkLodges")
	if check(is_instance_valid(lodges),"park lodges loaded"):
		if "--pet-party" in args: await pet_party()
		else: await exercise(lodges)
	print("PARK_LODGES failures=",failures)
	if failures.is_empty(): game.request_quit()
	else: quit(1)
