extends "res://dev/qa_five_day_continuous.gd"
## Start on a real post-hospital save. Never move the player or set a task bit.
var job=""
var shots={}
var heard={}
var bites={}
var contact=0.
var lip=0.
var meal
var occupied_door=false
var seen_runner=false
var stock=0
var original_look=Vector2.ZERO
var original_body=Vector3.ZERO
var start_hunger=0.
var decline=OS.get_environment("FLOOR_PROTOCOL_SKIP_TOAST")=="1"
var grip=0.
var echo=false
var taps={}
var phone_taken=false
var wrist_at_cradle=false

func snap(tag: String):
	if shots.has(tag): return
	shots[tag]=true; capture_endpoint(tag)

func watch():
	var f=c.public.five_day
	if f.event!="D3-03" or not is_instance_valid(meal.fittings): return
	var rig=meal.fittings
	for sound in ["bell","rustle","ring"]:
		if rig.get(sound).playing: heard[sound]=true
	var s=f.world.pizza
	if s.active:
		if not c.prompt.text.is_empty():
			if not occupied_door: print("SUPPER_PROMPT at=",s.elapsed," prompt=",c.prompt.text)
			occupied_door=true
		if s.elapsed<.52 or s.elapsed>=6.06 or not meal.modifiers.has(p.peer_id): return
		var t=meal.drinks.age(s,0)
		for i in meal.drinks.taps.size():
			if meal.drinks.taps[i].playing: taps[i]=true
		if t>.66 and t<.98:
			snap("toast")
			grip=maxf(grip,meal.modifiers[p.peer_id].cup_error)
		if t>1.14 and t<1.3:
			echo=meal.drinks.cups[2].position.y>1. and not meal.food_segments[0][2].visible and rig.lamps[0][0].light_energy<rig.lamps[0][1]*.47 and is_equal_approx(rig.lamps[1][0].light_energy,rig.lamps[1][1])
			snap("answer")
		if t>2. and t<2.3: snap("after")
		var hand=meal.modifiers[p.peer_id]
		if hand.captured_frame<Engine.get_process_frames()-1: return
		var actual=meal.slices[p.peer_id].filter(func(node): return node.is_visible_in_tree())
		if actual.size()!=1: return
		contact=maxf(contact,hand.support_error)
		if meal.mouth_amount()>.998:
			var cut=meal.slices[p.peer_id].find(actual[0])
			if not bites.has(cut) and hand.lip_error<.025:
				lip=maxf(lip,hand.lip_error); bites[cut]=true
				snap("bite-"+str(cut))
		if s.elapsed>.54 and s.elapsed<1.: snap("supper")
		if s.elapsed>5.02 and s.elapsed<5.3: snap("crust")
	if s.packed and rig.receiver.reach>.99 and rig.receiver.lift<.02 and rig.receiver.wrist_error<.012:
		wrist_at_cradle=true
	if s.packed and rig.receiver.lift>.999 and not phone_taken:
		var phone=rig.receiver
		if phone.wrist_error<.012 and phone.ear_error<.005 and not rig.ring.playing:
			phone_taken=true
			print("RECEIVER palm=",phone.wrist_error," ear=",phone.ear_error)
	if s.packed and s.passed:
		for i in 3:
			var actor=c.five_day.actors.get("camp_flee_"+str(i))
			if not is_instance_valid(actor) or not actor.moving: continue
			var at=actor.global_position+Vector3.UP
			if p.camera.is_position_in_frustum(at) and absf(at.x-c.targets.five_pizza_window.global_position.x)<.8:
				seen_runner=true; snap("street")

func aim(target: Node3D):
	await super.aim(target)
	if target==c.targets.five_pizza_table and job=="gather":
		original_look=Vector2(p.yaw,p.pitch); original_body=p.global_position
		snap("booth")
	if target==c.targets.five_pizza_counter: await capture_endpoint("last-order")

func hunger() -> float:
	return float(meal.Nutrition.state(c.model.data,p.peer_id).hunger)

func physical(task_id: String,move_to_station: bool=true) -> bool:
	job=task_id
	if task_id=="pack":
		if not check(meal.fittings.box.is_visible_in_tree(),"real box on serving counter before pickup"): return false
		stock=int(c.model.data.supplies.get("pizza",0))
	if not await super.physical(task_id,move_to_station): return false
	match task_id:
		"gather":
			await step(41)
			check(not c.objective_hud.visible and "举杯" in c.handbook.quickbar.text and not "背包" in c.handbook.quickbar.text,"the seated footer replaces unavailable inventory and waypoint hints")
			if not check(meal.seated(p.peer_id) and p.avatar.locomotion=="seated" and not c.panel.visible,"one E begins the actual seat pose without choices"): return false
			var pin=c.handbook.quickbar.get_node_or_null("RaiseCup")
			check(pin and pin.is_visible_in_tree() and c.handbook.quickbar.get_meta("action_footer_cues",[]).size()==1,"one cue on the cup, not two prompts")
			check(meal.drinks.cups[0].has_node("Sun") and meal.drinks.cups[2].has_node("Moon"),"matching sun and moon cups")
			start_hunger=hunger()
			var door=c.model.flag("pizza_entry_0_open")
			key(KEY_E); key(KEY_E,false); await step(5)
			check(c.model.flag("pizza_entry_0_open")==door and meal.seated(p.peer_id) and c.prompt.text.is_empty(),"seated E does not operate furniture or doors")
			key(KEY_SPACE); key(KEY_SPACE,false); await step(8)
			check(not meal.seated(p.peer_id) and not c.public.five_day.done.has("share") and hunger()<=start_hunger and not meal.fittings.box.visible,"standing early grants neither food nor leftovers")
			check(not pin.visible and not c.model.data.five_day.world.pizza.has("souvenir"),"leaving early removes the cup action without a keepsake")
			check(p.global_position.distance_to(original_body)<.08 and Vector2(p.yaw,p.pitch).distance_to(original_look)<.02,"standing restores the aisle and original view")
			await aim(c.targets.five_pizza_table)
			key(KEY_E); key(KEY_E,false); await step(8)
			if not check(meal.seated(p.peer_id),"one E resumes interrupted meal"): return false
			if not decline:
				for i in 180:
					if float(c.public.five_day.world.pizza.elapsed)>2.: break
					await step(1)
				var torch=p.flashlight
				var in_hand=p.inventory.equipped
				key(KEY_F); key(KEY_F,false); await step(8)
				check(not meal.can_raise(p.peer_id) and p.flashlight==torch and not p.lamp.visible and p.inventory.equipped==in_hand and not "举杯" in c.handbook.quickbar.text,"F lifts a single drink and retires the cue")
		"share":
			await step(12)
			check(c.Household.evening(c.public) and c.State.FiveDay.minute(c.public)==1138,"the cut to evening occurs when standing up, not during the crossing")
			snap("stood")
			print("TOAST palm=",grip," echo=",echo," ice=",taps)
			check(c.objective_hud.visible and "背包" in c.handbook.quickbar.text,"standing returns the normal HUD")
			var album=meal.fittings.Album
			var photo=album.NEXT_DOOR if decline else album.EMPTY
			check(meal.fittings.booth_print.get_meta("photo")==photo and meal.fittings.counter_print.get_meta("photo")==photo and c.public.five_day.world.pizza.get("souvenir")==photo,"the same photograph travels from the table to the till")
			if decline: check(not echo and taps.is_empty() and not shots.has("toast"),"no unprompted reply")
			else: check(grip<.012 and echo and taps.size()==2 and taps.has(0) and taps.has(2),"cup follows left grip; only the vacant opposite place answers")
			print("SUPPER_SKIN palm=",contact," lip=",lip," bites=",bites.keys())
			check(bites.size()==3 and contact<.004 and not occupied_door,"three progressively smaller slices meet the mouth on skinned hand without door prompt")
			check(absf(hunger()-minf(start_hunger+45.,100.))<1.4 and p.stamina>=p.stamina_limit()-1.,"exactly one hunger and stamina refill")
		"pack":
			await step(62); snap("ring")
			await step(52); snap("answering")
			await step(67); snap("phone")
			await step(56)
			var s=c.model.data.five_day.world.pizza
			check(c.State.FiveDay.minute(c.public)==1139 and meal.fittings.rim.light_energy>0,"street already lit before turning around")
			check(int(c.model.data.supplies.pizza)==stock+1 and not meal.fittings.box.visible,"one box becomes one real inventory portion")
			check(not s.crossing and not s.passed and not c.public.five_day.done.has("window"),"waiting with back to street does not spend the crossing")
			check(wrist_at_cradle and phone_taken,"shopkeeper lifts the receiver to his ear and ringing stops: "+str(meal.fittings.receiver.wrist_error))
			check(heard.size()==3,"service bell, cardboard and ringing phone play from the counter: "+str(heard.keys()))
		"window":
			check(seen_runner and c.public.five_day.event=="D3-04" and c.public.five_day.gate_remaining<0,"real runner crosses our view before camp begins; gate clock stays off")
	return true

func route():
	meal=c.five_day.pizza
	RenderingServer.frame_post_draw.connect(watch)
	await super.route()
	RenderingServer.frame_post_draw.disconnect(watch)
