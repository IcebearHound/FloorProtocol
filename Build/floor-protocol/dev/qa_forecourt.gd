extends "res://dev/qa_five_day_continuous.gd"
## D2-03 -> D2-04 with the actual controller, an E-only cart push and no
## forced player positions, actor states or completed observation timers.
var shots={}
var heard={}
var clips={}
var sounds={}
var choices=false
var popup=false

# Measure the actual phone after its navigation button has framed the
# walked leg. A close-up must separate the approach from the player;
# on the way home the whole long route must still fit on one sheet.
func capture_endpoint(tag: String="endpoint"):
	await super.capture_endpoint(tag)
	if not (tag.begins_with("fuel-leg-") and tag.ends_with("-map") or tag in ["fuel-map-cart","fuel-map-charge"]): return
	var view
	for child in c.panel_body.find_children("*","Control",true,false):
		if child.get_script()==preload("res://scripts/campaign/phone_map.gd"): view=child; break
	if not check(is_instance_valid(view) and view.is_visible_in_tree() and not view.route_points.is_empty(),"live forecourt map: "+tag): return
	var feet=c.map.to_local(p.global_position)
	var goal=view.route_points[-1]
	var here=view.screen_point(Vector2(feet.x,feet.z))
	var there=view.screen_point(Vector2(goal.x,goal.z))
	var area=Rect2(Vector2(14,view.HEADER+14),view.size-Vector2(28,view.HEADER+28))
	print("FOREFRAME ",tag," zoom=",view.zoom," start=",here," goal=",there," separation=",here.distance_to(there))
	check(area.has_point(here) and area.has_point(there),"both ends visible: "+tag)
	if tag=="fuel-map-charge":
		check(view.zoom<=3.25,"return trip uses the street sheet")
	else:
		check(view.fuel_visit() and view.zoom>3.25 and view.factor()>=10.,"local plan is drawn: "+tag)
		check(here.distance_to(there)>32.,"two leg symbols have clearance: "+tag)

func snap(tag: String):
	if not shots.has(tag):
		shots[tag]=true; capture_endpoint(tag)

func watch():
	var f=c.public.five_day; var store=c.five_day.fuel
	if f.event!="D2-03": return
	var stage=store.stage
	var box=c.actions.textbox
	if c.modal_key=="item_intro": popup=true
	if not c.actions.talking.is_empty(): choices=true
	if stage.casters.playing: sounds.rollers=true
	if stage.mesh_motor.playing: sounds.grid=true
	if store.charge_panel.contact.playing: sounds.socket=true
	var audio=c.dialogue_audio
	var src=audio.current.get("source_key","")
	if src in ["fuel_inspection","fuel_intercom"] and not heard.has(src) and is_instance_valid(audio.current_voice) and audio.current_voice.player.playing:
		var player=audio.current_voice.player
		# The legacy survey puts the speaker 1.4 m above the .14 m pad.
		# The sight ray aims lower, at the torso, not at the emitter.
		var expected=c.ORIGIN+store.Space.point(c,"B02",Vector3(-102,1.54,19.4)) if src=="fuel_inspection" else store.radio.global_position
		check(player is AudioStreamPlayer3D and player.global_position.distance_to(expected)<.12,"physical voice origin: "+src)
		check(box.is_visible_in_tree() and box.speaker.text==("三号位" if src=="fuel_inspection" else "对讲机"),"live subtitle gives only source: "+box.speaker.text)
		clips[src]=player.stream.resource_path
		heard[src]=str(audio.current.text)
		print("SOURCE ",src," ",player.stream.resource_path.get_file()," ",player.global_position-c.ORIGIN)
	if f.world.actors.get("fuel_shadow",{}).get("phase","")=="watching" and store.observing_empty(p.peer_id):
		snap("figure")
	if f.world.fuel.gate>.36 and f.world.fuel.gate<.8 and not shots.has("lever"):
		check(p.arm_motion.work_grip(c)==stage.slide_grip and p.held_arms.is_visible_in_tree() and p.arm_motion.grip_error<.003,"the moving yoke is in the operator's hand")
		snap("lever")
	if store.charge_panel.plug.visible and store.charge_panel.last_level>.47: snap("current")

func take_out_owned(key_name: String) -> bool:
	if key_name!="portable_power": return await super.take_out_owned(key_name)
	await aim(c.targets.five_kitchen_charge)
	if not check(c.aim()=="five_kitchen_charge" and p.inventory.equipped!="portable_power","map put the pack away before reaching the real socket"): return false
	if not check(c.five_day.hint(c.aim()).begins_with("[ E ]"),"wall offers direct retrieval instead of requiring another menu"): return false
	key(KEY_E); key(KEY_E,false); await step(45)
	if not check(p.inventory.equipped=="portable_power" and not p.inventory.bag_open and not c.public.five_day.holds.has("charge"),"first tap takes out only the operator's own pack"): return false
	await capture_endpoint("outlet")
	return true

func push():
	if not await fuel_guidance("cart"): return false
	var store=c.five_day.fuel
	if not await walk("public side of the cart",store.cart.global_position+Vector3(1.35,0,1.3)): return false
	if not await walk("yellow handle",point("fuel_cart")): return false
	await aim(c.targets.five_fuel_cart)
	if not check(c.aim()=="five_fuel_cart" and Input.get_vector("left","right","forward","back").is_zero_approx(),"stationary start at actual handle"): return false
	var origin=p.global_position
	key(KEY_E,true,true)
	for i in 86:
		held_poll(KEY_E); await step()
		if i==57:
			if not check(p.arm_motion.work_grip(c)==store.stage.cart_grip and p.held_arms.is_visible_in_tree() and p.arm_motion.grip_error<.003,"a hand on the rolling trolley instead of the phone"): return false
			snap("wheels")
	key(KEY_E,false,true); await step(14)
	var stopped=store.cart.global_position; var feet=p.global_position
	var before=store.remaining(c.public.five_day.world.fuel)
	await step(24)
	if not check(origin.z-feet.z>.7 and before>1. and before<5.6,"E alone moves both feet and the crate"): return false
	if not check(stopped.distance_to(store.cart.global_position)<.02 and feet.distance_to(p.global_position)<.02 and not c.public.five_day.holds.has("cart"),"release stops both, retaining the crate position"): return false
	if not check(p.arm_motion.shown_item==p.held_item.current and p.arm_motion.work_reach==0.,"let go to recover the original equipment"): return false
	await capture_endpoint("released")
	key(KEY_E,true,true)
	for i in 600:
		if c.public.five_day.done.has("cart"): break
		held_poll(KEY_E); await step()
	key(KEY_E,false,true); await step(6)
	return check(c.public.five_day.done.has("cart") and store.cart_arrived(c.public.five_day.world.fuel) and origin.z-p.global_position.z>5.3,"same stationary view, no W or camera tracking, physical docking completes")

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if task_id=="cart": return await push()
	if not await super.physical(task_id,move_to_station): return false
	print("FORECOURT ",task_id," ",c.public.total_time," at ",p.global_position-c.ORIGIN)
	match task_id:
		"register":
			await step(16); await capture_endpoint("counter")
		"tag":
			await step(60)
			if not check(c.public.five_day.world.actors.fuel_shadow.phase=="watching" and not c.public.five_day.done.has("empty"),"no unseen crossing or empty-bay credit behind our back"): return false
			await capture_endpoint("plug")
		"empty":
			if not check(c.aim()!="service_GasStation_Door_03" and not c.prompt.text.contains("开关门"),"no phantom door prompt over the bay"): return false
			await step(36); await capture_endpoint("reply")
		"isolate":
			if not check(c.public.five_day.world.fuel.gate>.99 and c.five_day.fuel.stage.handle.position.y<1.04,"the lever follows the actual closing gate"): return false
			if not check(c.five_day.fuel.stage.limit.emission==c.five_day.fuel.stage.GREEN and c.five_day.fuel.stage.slide_grip.global_position.y<c.five_day.fuel.gate.global_position.y,"the stop lamp and grip reach the bottom with the gate"): return false
			await capture_endpoint("seated")
		"power":
			await step(38)
			if not check(p.inventory.equipped=="portable_power" and p.held_arms.is_visible_in_tree() and not game.ui_block,"the received pack is already on the player's hand"): return false
			await capture_endpoint("kit")
	return true

func route():
	if not check(current_endpoint()=="D2-03" and c.public.five_day.done.is_empty(),"actual post-laundry route save"): return
	process_frame.connect(watch)
	await super.route()
	process_frame.disconnect(watch)
	if not failures.is_empty(): return
	check(shots.has("figure") and shots.has("current"),"saw the figure and a live socket before completion")
	check(not choices and not popup,"no conversation selector or blocking equipment receipt")
	check(heard.has("fuel_inspection") and heard.fuel_inspection==heard.get("fuel_intercom",""),"same call from the unplugged radio after the figure leaves")
	check(not clips.get("fuel_inspection","").is_empty() and clips.fuel_inspection==clips.get("fuel_intercom",""),"both emitters play the identical recorded call")
	check(sounds.size()==3,"actual rolling, shutter and contact audio: "+str(sounds))
	check(current_endpoint()=="D2-04" and c.public.five_day.branches.backup_charged and c.five_day.fuel.charge_panel.last_level==1.0,"charged pack and meter reach full together")
