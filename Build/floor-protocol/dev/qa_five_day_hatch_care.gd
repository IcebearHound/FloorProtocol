extends "res://dev/qa_five_day_world.gd"

func walking(at: Vector3,limit: int=650) -> bool:
	var p=game.local_player
	for i in limit:
		var direction=at-p.position; direction.y=0
		if direction.length()<.10: return true
		p.velocity=direction.normalized()*1.7+Vector3.DOWN*.5; p.move_with_steps(1.0/60); await step()
	print("RETURN_BLOCKED ",p.position-c.ORIGIN," target=",at-c.ORIGIN); return false

# Keep inventory equip time in step with the campaign clock, as the
# normal Game loop does. A physical item requires a real station ray.
func step():
	game.state.elapsed=float(game.state.get("elapsed",0))+1./60.
	await super.step()

func approach(station: String) -> bool:
	# With Chapter._process disabled, present the new fitting once before
	# asking the ray to hit it. Physics alone never enables its collision.
	c.five_day.update_visuals(0.)
	return await super.approach(station)

func face(station: String):
	var p=game.local_player
	var ray=c.five_day.station_target(station).global_position-(p.global_position+Vector3.UP*(1.1 if p.crouching else 1.64))
	p.yaw=atan2(-ray.x,-ray.z); p.pitch=atan2(ray.y,Vector2(ray.x,ray.z).length())
	p.rotation.y=p.yaw; p.camera.rotation.x=p.pitch

func act_task(id: String,station: String):
	await approach(station); face(station); c.five_day.transact(1,"five_act",c.model.data.five_day.event+"/"+id,station); await step()
func held_task(id: String,station: String,count: int):
	await approach(station); face(station)
	var day=c.model.data.five_day.event
	var definition=c.State.FiveDay.find_task(c.model.data,id)
	var precision=c.State.FiveDay.SkillCheck.selected(str(c.model.data.five_day.event),id)
	if precision: await precision_begin(definition)
	for i in count:
		if i%6==0: c.five_day.transact(1,"five_hold",c.model.data.five_day.event+"/"+id,station)
		if precision: precision_press(definition)
		await step()
		if c.model.data.five_day.done.has(id) or c.model.data.five_day.event!=day: break
	if precision: precision_end()
	if id=="pin" and not c.model.data.five_day.done.has(id):
		print("PIN_DIAG ",c.aim()," ",c.five_day.hatch_struggle.guard(id,1)," gear=",game.local_player.inventory.equipped," ",preload("res://scripts/campaign/physical_items.gd").task_guard(c.five_day,"D5-06",id,1))
func bedside(station: String,operation: String):
	await approach(station); face(station)
	c.five_day.medical_care.request(1,operation)
	for i in 50:
		await step()
		if not game.local_player.inventory.busy(game.local_player): break

func run():
	root.unfocusable=true; game=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await frames(); c=game.campaign
	c.model.save_path="user://qa-five-day-hatch-care.json"; await game.campaign_loading.begin(false); await frames()
	game.set_process(false); game.set_physics_process(false); c.set_process(false); game.local_player.set_physics_process(false)
	game.set_process_input(false); game.set_process_unhandled_input(false); game.local_player.set_process_unhandled_input(false)
	c.model.begin_five_day(204); c.public=c.model.public_view(); c.Layout.assign(c); c.update_stage()
	# The map is already built, but begin_five_day replaced its state.
	c.five_day.initialize_structure(); await frames()
	var w=c.five_day; var p=game.local_player; var h=w.hatch_struggle; var care=w.medical_care
	# Previous-day stock is a fixture. None of the two new events' tasks is pre-done.
	var f=c.model.data.five_day; f.world.actors={}; f.world.preparation={"alarm_energy":100.0,"backup_connected":true,"backup_seconds":1000.0}; f.items.medical_kit=true; f.items.medical_card=true
	w.preparation.reserve.state().goods={"parts":1,"battery":2,"water":2,"bread":2}; w.preparation.reserve.state().gear.medical_kit=true
	# This fixture skips the preceding well/storage chapters. Their original
	# conserved toolbox must still exist when care advances into evacuation.
	f.items.well_tools=true; f.world.well_tools={"mode":"stored","progress":1.0,"holder":0,"token":"","blocked":false}
	w.preparation.reserve.state().gear.well_tools=true
	w.preparation.reserve.state().gear.medical_card=true
	p.health=90; c.State.FiveDay.enter(c.model,"D5-06"); w.initialize_event(); c.public=c.model.public_view(); w.update_visuals(0); await frames()
	check(h.count()==0 and not h.guard("bar",1).is_empty(),"bar cannot be taken with no real pressure input")
	await approach("hatch_edge")
	for i in 205:
		if i%6==0: h.request(1,"five_pressure_0")
		await step()
	check(f.done.has("press") and h.state().stop and h.count()>=1,"solo sustained edge work seats stop and supplies measured pressure")
	check(f.pressure<2,"real stop prevents unavoidable pressure failure")
	check(await walking(w.approach("hatch_tools")),"collision walk from pressure edge to actual nearby bar shelf")
	await held_task("bar","hatch_tools",205)
	check(h.state().bar=="carried" and h.state().token==c.member_tokens[1],"bar custody belongs to actual operator token")
	await held_task("pin","hatch_pin",205)
	check(h.state().grabbed and f.injury.token==c.member_tokens[1] and f.injury.actor==1,"bite binds to physical pin operator")
	check(p.health==72 and w.preparation.reserve.state().goods.parts==0,"bite is nonlethal and final material spent once")
	check(not h.escape.has_spacer(),"spending the last part on the pin retires the spacer action")
	var dial=preload("res://scripts/campaign/hatch_dial.gd")
	for i in 460:
		var e=h.escape.state()
		if h.state().released or c.failure: break
		if e.beat=="sweep" and e.clock>=e.target*dial.period(e): h.escape.request(1,e.round)
		await step()
	check(h.state().released and not h.state().grabbed and h.escape.state().phase==3 and h.escape.state().misses==0 and f.injury.release_seconds>=3.5,"three live timed pulls release the arm before treatment")
	await held_task("latch","hatch",205)
	check(f.event=="D5-07" and h.state().latched and not f.injury.treated,"physical final latch reaches care with persistent untreated wound")
	check(c.model.data.checkpoint.five_day.world.hatch_struggle.latched,"care checkpoint includes completed final latch")
	if f.event!="D5-07": quit(1); return
	var before_bleed=p.health
	var wound=care.state()
	care.update_wound(float(wound.get("bleed_in",60.))-.25)
	check(is_equal_approx(p.health,before_bleed) and is_equal_approx(wound.bleed_in,.25),"no damage before the first blood loss")
	var patient_token=c.member_tokens[1]
	c.member_tokens.erase(1)
	care.update_wound(15.)
	check(is_equal_approx(p.health,before_bleed) and is_equal_approx(wound.bleed_in,.25),"offline time is not charged to anyone")
	c.member_tokens[1]=patient_token
	var saved_wound=JSON.parse_string(JSON.stringify(wound))
	check(care.valid(saved_wound) and is_equal_approx(saved_wound.bleed_in,.25),"remaining bleed time survives a save round trip")
	care.update_wound(.25)
	check(is_equal_approx(p.health,before_bleed-4.) and wound.bleed_in==15.,"the first untreated interval costs the original patient four HP")
	care.update_wound(15.)
	check(is_equal_approx(p.health,before_bleed-8.),"persistent blood loss recurs once per interval")
	await bedside("medical_surface","move:five_care_canvas")
	await bedside("five_care_dirty","move:five_care_dirty")
	check(care.state().clean and care.state().dirty_separated,"clean and dirty zones recorded through physical surface task")
	await act_task("light","medical_lamp"); check(care.ready_light() and w.preparation.reserve.state().goods.battery==1,"fixed real light uses one spare cell and no radio cell")
	await bedside("five_care_kit","case")
	await bedside("medical_surface","move:five_medical_surface")
	check(care.supplies.ready(),"the kit and clipped dressing reach the clean side together")
	for detail in care.DETAILS:
		face(detail)
		check(c.targets[detail].collision_layer==0 and c.aim()==care.BENCH and "拆开医疗包" in w.hint(c.aim()),"tray wins even over "+detail)
	await act_task("kit","medical_surface"); check(care.state().opened and not care.state().consumed,"sealed kit is staged before consumption")
	await approach("medical_surface"); var before=care.state().duplicate(true); care.request(1,"dirty")
	check(care.state()==before,"wrong material gives feedback without damage or consumption")
	await held_task("dress","injured_player",150)
	for i in 25: await step() # In-flight input expires before measuring pause.
	var progress=float(f.holds.get("dress",{}).get("progress",0))
	for i in 60: await step()
	check(progress>2 and progress<6 and is_equal_approx(float(f.holds.get("dress",{}).get("progress",0)),progress),"medical hold safely preserves progress when input expires")
	if progress<=2: print("PRECISION_CARE_DIAG progress=",progress," aim=",c.aim()," held=",Input.is_physical_key_pressed(KEY_E)," panel=",c.panel.visible," talk=",c.actions.talking," target=",care.patient.global_position," pos=",p.position," phase=",f.holds.get("dress",{}).get("skill_check",{}).get("phase",""))
	# Retired timing challenge packets cannot penalize interrupted work.
	w.transact(1,"five_skill_check","D5-07/dress/1","injured_player")
	var held=f.holds.get("dress",{})
	check(not held.has("skill_check") and is_equal_approx(float(held.get("progress",0)),progress) and not care.state().consumed and f.items.medical_kit and not f.injury.treated,"a stale timed check cannot lose dressing progress, spend the kit or skip care")
	await held_task("dress","injured_player",440)
	check(f.injury.treated and care.state().consumed and not f.items.medical_kit and not w.preparation.reserve.state().gear.medical_kit,"completed bandage consumes stored kit once and treats actual wound")
	check(not care.state().has("bleed_in"),"the dressing immediately stops bleeding")
	var treated_health=p.health
	care.update_wound(60.)
	check(p.health==treated_health and not care.state().has("bleed_in"),"completed treatment cannot restart the clock")
	if not f.injury.treated:
		print("CARE_FINISH_DIAG progress=",f.holds.get("dress",{}).get("progress",0)," phase=",f.holds.get("dress",{}).get("skill_check",{}).get("phase","")," aim=",c.aim()," pointer=",game.pointer.gameplay()," notice=",c.notice.text)
		print("FIVE_DAY_HATCH_CARE_RESULT ",checks," checks ",failures.size()," failures"); game.return_menu(); game.queue_free(); await frames(6); quit(1); return
	await bedside("medical_card","card")
	await act_task("record","medical_card")
	check(not f.done.has("record") and care.state().record.is_empty() and p.inventory.equipped=="medical_card","a legacy instant request cannot sign the card")
	await held_task("record","medical_card",80)
	w.transact(1,"five_hold_stop","D5-07/record","")
	var written=float(f.holds.get("record",{}).get("progress",0))
	for i in 30: await step()
	check(written>0 and written==float(f.holds.get("record",{}).get("progress",0)) and care.state().record.is_empty() and not f.done.has("record"),"lifting the pen keeps the partial marks and the unsigned original")
	await held_task("record","medical_card",360)
	check(f.items.get("medical_record",false) and care.state().record.token==f.injury.token and care.state().record.time==f.injury.time and care.state().record.used==f.injury.used,"physical handoff record retains original wound identity, time and used items")
	await act_task("power_light","bath_power")
	check(not c.Household.cameras_online(c.model.data),"lighting priority actually disables exterior camera feed")
	await bedside("five_care_water","move:five_care_water")
	await act_task("comfort","injured_player"); check(care.state().comfort and care.state().water_spent and w.preparation.reserve.state().goods.water==1,"comfort spends exactly one drinking-water portion")
	check(preload("res://scripts/campaign/physical_items.gd").valid(c.model.data),"card and record are valid inventory keys in memory before saving")
	check(c.model.valid(c.model.data),"production validator accepts completed care state")
	c.model.save_game(); var load_state=c.State.new()
	check(load_state.load_game(c.model.save_path) and load_state.data.five_day.world.medical_care.consumed,"real JSON reload retains consumed kit and record")
	var used=w.preparation.reserve.state().goods.duplicate(); w.transact(1,"five_act","D5-07/comfort","injured_player")
	check(used==w.preparation.reserve.state().goods,"replayed completion cannot consume water again")
	await approach("bath"); face("bath")
	care.rest.request(1,true)
	for i in 570:
		await step()
		if f.event=="E-01": break
	check(f.event=="E-01" and care.state().rested and f.injury.treated,"safe all-here rest advances to dawn without waiting hours")
	check(c.model.data.checkpoint.five_day.world.medical_care.rested and c.model.valid(c.model.data),"dawn checkpoint conserves injury and spent resources")
	print("FIVE_DAY_HATCH_CARE ",checks," checks ",failures.size()," failures")
	game.return_menu(); game.queue_free(); await frames(6); quit(0 if failures.is_empty() else 1)
