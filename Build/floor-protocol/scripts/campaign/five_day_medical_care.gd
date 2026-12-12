extends RefCounted
## Stable, interruptible bedside work. Consumables belong to saved host state.
const BINDINGS={"medical_surface":"five_medical_surface","medical_lamp":"five_medical_lamp","medical_card":"five_medical_card","injured_player":"five_patient","bath_power":"five_medical_power"}
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Supplies=preload("res://scripts/campaign/five_day_care_supplies.gd")
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Props=preload("res://scripts/held_prop_factory.gd")
const InteractionAudio=preload("res://scripts/world_interaction_audio.gd")
const Identity=preload("res://scripts/campaign/five_day_care_identity.gd")
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var lamp: SpotLight3D
var surface=Vector3.ZERO
var dirty=Vector3.ZERO
var patient: Area3D
var caption: Label3D
var models={}
var lamp_support=AABB()
var lamp_audio_previous={}
var supplies=Supplies.new()
var handheld_seconds=0.0
var position_work={}
var position_camera={}
const POSITION_SECONDS=2.0
var rest=preload("res://scripts/campaign/five_day_care_rest.gd").new()
var speech=preload("res://scripts/campaign/five_day_care_speech.gd").new()
func state() -> Dictionary: return c.model.data.five_day.get("world",{}).get("medical_care",{})
func setup(world):
	_world=weakref(world); c=w.c
	rest.setup(self)
	speech.setup(self)
	var machine=c.map.get_node("Buildings/A02/Washing_machine_d_02")
	var bounds=machine.global_transform*machine.mesh.get_aabb()
	lamp_support=AABB(bounds.position-c.ORIGIN,bounds.size)
	surface=Vector3(bounds.get_center().x,bounds.end.y+.035,bounds.get_center().z)-c.ORIGIN
	dirty=c.map.get_node("Entrances/A02_Bathroom").get_meta("shaft_center")+Vector3(-.48,.20,-1.0)
	var approach=w.approach("pipe")-c.ORIGIN
	w.anchor("five_medical_surface","洁净操作面 · 密封用品",surface+Vector3(-.12,.10,0),approach)
	w.anchor("five_medical_lamp","固定手电 · 独立照明",surface+Vector3(.20,.38,0),approach)
	w.anchor("five_medical_card","伤情记录 / 图示卡",surface+Vector3(-.20,.10,.24),approach)
	w.anchor("five_medical_power","照明 / 外部监控电力分配",surface+Vector3(-.22,.10,-.24),approach)
	# These items share a small washer shelf. The default anchor boxes overlap
	# and the edge-mounted lamp needs its own reachable interaction volume.
	for spec in [["five_medical_surface",Vector3(.32,.12,.22)],["five_medical_lamp",Vector3(.14,.22,.14)],["five_medical_card",Vector3(.18,.12,.12)],["five_medical_power",Vector3(.16,.12,.12)]]:
		c.targets[spec[0]].get_child(0).shape.size=spec[1]
	w.anchor("five_patient","伤者 · 前臂处理",approach+Vector3(0,.95,0),approach)
	patient=c.targets.five_patient
	for spec in [["medical_kit","medical_kit",surface+Vector3(-.12,.02,0),.20],["dressing","sealed_dressing",surface+Vector3(.15,.02,.10),.10],["blanket","medical_blanket",approach+Vector3(0,.2,0),1.25],["dirty_canvas","canvas",dirty,.7]]:
		var model=w.Assets.instantiate(spec[1]); w.root.add_child(model)
		var b=preload("res://scripts/asset_library.gd").new().bounds(model)
		if b.size.length()>.001: model.scale=Vector3.ONE*(float(spec[3])/maxf(.01,b.size.length()))
		model.position=spec[2]-Vector3(b.get_center().x,b.position.y,b.get_center().z)*model.scale; models[spec[0]]=model
	models.card=w.clinic.medical_card.paper
	var torch=Props.create("flashlight",preload("res://scripts/asset_library.gd").new()); w.root.add_child(torch); models.flashlight=torch
	place_fixed_flashlight()
	lamp=SpotLight3D.new(); w.root.add_child(lamp); lamp.light_color=Color("fff0cd"); lamp.light_energy=2.5; lamp.shadow_enabled=false
	align_fixed_lamp()
	supplies.setup(self)
	caption=Label3D.new(); w.root.add_child(caption); caption.position=surface+Vector3(0,.6,.1); caption.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); caption.font_size=18; caption.pixel_size=.003; caption.billboard=BaseMaterial3D.BILLBOARD_ENABLED
func initialize():
	if c.model.data.five_day.event!="D5-07":
		# Earlier dawn saves can still contain the genuine unspent care bottle.
		if c.model.data.five_day.event in ["E-01","E-02"] and c.model.data.stage=="home": supplies.return_unused_water()
		return
	if not state().is_empty():
		# A saved presentation marker cannot resume an unobserved physical action.
		if position_work.is_empty(): state().erase("comfort_support")
		supplies.ensure(); rest.initialize(); normalize_mounted_flashlight(); return
	c.model.data.five_day.world.medical_care={"clean":false,"dirty_separated":false,"lamp_fixed":false,"light_seconds":0.0,"opened":false,"consumed":false,"record":{},"comfort":false,"water_spent":false,"priority":"","outside_voice":false,"rested":false,"guidance":"nurse" if c.model.data.five_day.items.get("nurse_channel",false) else "card"}
	c.model.data.power=0; c.remember_members(); c.model._checkpoint()
	supplies.ensure()
	rest.initialize()
func valid_mount_token(token: String) -> bool:
	if token.length()!=64: return false
	for offset in token.length():
		if token[offset] not in "0123456789abcdef": return false
	return true
func normalize_mounted_flashlight():
	var mounted=state().get("mounted_flashlight",{})
	# A remaining body may legitimately be equipped as a second torch.
	if not mounted.get("mounted",false) or int(c.model.data.supplies.get("flashlight",0))>0: return
	# Reload never adjusts stock or refills the saved lamp clock.
	for id in c.game.players:
		if c.member_tokens.get(id,"!")==mounted.get("token",""):
			var p=c.game.players[id]
			if p.inventory.equipped=="flashlight": p.inventory.equipped="none"
			p.flashlight=false
			if is_instance_valid(p.lamp): p.lamp.visible=false
func can_mount_flashlight(id: int) -> bool:
	var p=c.game.players.get(id); var s=state(); var token=str(c.member_tokens.get(id,""))
	if not is_instance_valid(p) or s.is_empty() or not valid_mount_token(token) or p.downed or p.hidden or p.traversing: return false
	if w.request_context(id,"medical_lamp").is_empty() or int(c.model.data.supplies.get("flashlight",0))<1 or not p.effective_flashlight() or not supplies.carried(token).is_empty(): return false
	var mounted=s.get("mounted_flashlight",{})
	return not s.get("lamp_fixed",false) and (mounted.is_empty() or not mounted.mounted and mounted.token==token)
func mount_flashlight(id: int) -> bool:
	if not can_mount_flashlight(id): return false
	var s=state(); var token=str(c.member_tokens[id]); var p=c.game.players[id]
	if not s.has("mounted_flashlight"):
		# The existing bought torch already includes its installed cell.
		# This is its finite mounted runtime, initialized once for this body.
		s["mounted_flashlight"]={"token":token,"mounted":false}; s.light_seconds=1200.0
	s.mounted_flashlight.mounted=true; s.lamp_fixed=true; s["light_method"]="fixed"
	c.model.data.supplies.flashlight-=1; p.inventory.equipped="none"; p.flashlight=false
	if is_instance_valid(p.lamp): p.lamp.visible=false
	# Persist the disarmed owner before the ordinary reconnect restore runs.
	c.remember_member(id)
	return true
func return_mounted_flashlight() -> bool:
	var s=state(); var mounted=s.get("mounted_flashlight",{})
	if not mounted.get("mounted",false): return false
	c.model.data.supplies["flashlight"]=int(c.model.data.supplies.get("flashlight",0))+1
	mounted.mounted=false; s.lamp_fixed=false
	# The body is back in the original shared stock; its lamp clock persists.
	return true
func injured_id() -> int:
	var token=str(c.model.data.five_day.injury.get("token",""))
	if token.is_empty(): return 0
	for id in c.game.players:
		if c.member_tokens.get(id,"!")==token: return int(id)
	return 0
func comfort_ready(view: Dictionary) -> bool:
	return Rules.available(view,Rules.find_task(view,"comfort"))
func position_context(id: int) -> Dictionary:
	var who=w.request_context(id,"injured_player"); var patient_id=injured_id()
	if who.is_empty() or patient_id==0 or not w.Rules.guard(c.model,"D5-07","comfort",who).ok: return {}
	var helper=c.game.players[id]; var hurt=c.game.players[patient_id]
	if helper.downed or helper.hidden or helper.traversing or hurt.downed or hurt.hidden or hurt.traversing or not c.model.data.five_day.injury.get("treated",false): return {}
	if helper.global_position.distance_to(hurt.global_position)>1.9: return {}
	if helper!=hurt and not c.game.clear_line(helper.global_position+Vector3.UP,hurt.global_position+Vector3.UP): return {}
	return who
func position_rig_ready() -> bool:
	var hurt=c.game.players.get(injured_id())
	if position_work.is_empty() or not is_instance_valid(hurt) or not is_instance_valid(hurt.avatar.animation) or not is_instance_valid(hurt.avatar.model): return false
	if hurt.avatar.animated_bones<=0 or not hurt.avatar.animation.is_playing() or hurt.avatar.animation.current_animation!="motion/seated" or hurt.avatar.model.position.y>=float(position_work.model_y)-.35: return false
	var helper=c.game.players.get(int(position_work.helper))
	if not is_instance_valid(helper): return false
	return helper==hurt or helper.avatar.animated_bones>0 and is_instance_valid(helper.avatar.animation) and helper.avatar.animation.is_playing() and helper.avatar.animation.current_animation=="motion/offer"
func end_position():
	var support=state().get("comfort_support",{})
	for id in [int(support.get("patient",0)),int(support.get("helper",0))]:
		var p=c.game.players.get(id)
		if is_instance_valid(p) and p.avatar.action in ["seated","offer"]: p.avatar.action_until=p.avatar.clock
	state().erase("comfort_support"); position_work={}
func position_tick(delta: float):
	if position_work.is_empty(): return
	if state().get("comfort",false):
		var hurt=c.game.players.get(injured_id())
		if not is_instance_valid(hurt) or injured_id()!=int(position_work.patient) or hurt.downed or hurt.hidden or hurt.traversing or hurt.global_position.distance_to(position_work.patient_at)>.20 or rest.state().get("active",false):
			end_position(); w.commit()
		return
	var id=int(position_work.helper); var patient_id=injured_id(); var who=position_context(id)
	if who.is_empty() or patient_id!=int(position_work.patient) or c.member_tokens.get(id,"")!=position_work.helper_token or c.member_tokens.get(patient_id,"")!=position_work.patient_token:
		end_position(); w.commit(); return
	var helper=c.game.players[id]; var hurt=c.game.players[patient_id]
	if helper.global_position.distance_to(position_work.helper_at)>.20 or hurt.global_position.distance_to(position_work.patient_at)>.20:
		end_position(); w.commit(); return
	# Only time actually spent in the original seated rig counts as settling.
	if not position_rig_ready(): return
	position_work.elapsed+=clampf(delta,0,.25)
	if float(position_work.elapsed)>=POSITION_SECONDS: w.finish_task("D5-07","comfort",who)
func expend(item: String,quantity: int=1) -> bool:
	var r=w.preparation.reserve.state().goods
	var amount=int(r.get(item,0))+int(c.model.data.supplies.get(item,0))
	if amount<quantity: return false
	var take=mini(quantity,int(r.get(item,0))); r[item]=int(r.get(item,0))-take
	c.model.data.supplies[item]=int(c.model.data.supplies.get(item,0))-(quantity-take); return true
static func beam_geometry(origin: Vector3,forward: Vector3,target: Vector3) -> bool:
	var to=target-origin
	return to.length()<=3.0 and to.length()>.04 and forward.normalized().dot(to.normalized())>=cos(deg_to_rad(38))
func lamp_holder(exclude_id: int=0,view: Dictionary={}) -> int:
	if c.game.players.size()<2: return 0
	var layout=(c.model.data if view.is_empty() else view).five_day.world.get("medical_care",{}).get("supplies",{})
	var at=c.ORIGIN+surface+Vector3.UP*.02
	for id in c.game.players:
		var p=c.game.players[id]
		if int(id)==exclude_id or p.downed or p.hidden or p.traversing or p.monitor or p.focus_blocked or not p.effective_flashlight() or not supplies.carried(Identity.token(c,int(id),view),layout).is_empty(): continue
		var yaw=p.yaw if p.local else p.target_yaw
		var forward=Vector3(0,0,-1).rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,yaw)
		var origin=p.global_position+Vector3(0,1.5,0)+Vector3(.15,-.14,-.10).rotated(Vector3.UP,yaw)
		if not beam_geometry(origin,forward,at): continue
		var ray=PhysicsRayQueryParameters3D.create(origin,at,9); ray.exclude=[p.get_rid()]
		var hit=p.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or hit.position.distance_to(at)<.12: return int(id)
	return 0
func ready_light(exclude_id: int=0) -> bool:
	return state().get("lamp_fixed",false) and float(state().get("light_seconds",0))>0 or lamp_holder(exclude_id)>0
func guard(task: String,id: int) -> String:
	var s=state(); var f=c.model.data.five_day
	if s.is_empty(): return "尚未进入伤者照料阶段。"
	if task=="surface" and not s.dirty_separated: return "先拿起台上的污染帆布，放到另一侧。"
	if task=="light" and not ready_light() and not can_mount_flashlight(id) and preload("res://scripts/campaign/five_day_reserve.gd").total(c.model.data,"battery")<1: return "请同伴拿出手电照向台面，或用储备电池固定照明。"
	if task=="kit" and (not s.clean or not s.dirty_separated or not ready_light(id)): return "请把台面照亮，单人可将手电固定在台面边缘。"
	if task=="kit" and not supplies.ready(): return "将储物处的医疗包与密封敷料逐件拿到洁净台面。"
	if task=="kit" and not f.items.get("medical_kit",false): return "请将医院取得的密封医疗包取到操作面。"
	if task=="dress":
		if injured_id()==0: return "伤者身份不在线，请等原伤者重新连接；不会把伤势转给新队员。"
		if not supplies.ready(): return "密封用品离开了洁净台面，先放回再继续处理。"
		if not ready_light(id) or not s.opened: return "照明或密封用品未就位，包扎进度暂停。"
		if c.game.players[id].global_position.distance_to(c.game.players[injured_id()].global_position)>1.9: return "请靠近伤者前臂，在无遮挡处稳定处理。"
	if task=="record" and not s.consumed: return "完成处理后记录实际已用物品。"
	if task=="power_camera" and float(f.world.get("preparation",{}).get("backup_seconds",0))<=0: return "监控备用电源已耗尽，可选择保留独立照明。"
	if task=="comfort" and s.get("comfort_method","water")=="water" and Supplies.water_count(c.model.data)<1 and not s.water_spent: return "饮水不足；可在伤者面板改选调整到舒适姿势，不消耗饮水。"
	if task=="comfort" and injured_id()==0: return "等原伤者回到照料位置。"
	if task=="comfort" and (not f.injury.get("treated",false) or c.game.players[id].global_position.distance_to(c.game.players[injured_id()].global_position)>1.9): return "先完成包扎，再靠近伤者进行照料。"
	if task=="comfort" and s.get("comfort_method","water")=="position":
		if position_work.is_empty() or int(position_work.get("helper",0))!=id or float(position_work.get("elapsed",0))<POSITION_SECONDS or not position_rig_ready(): return "靠近伤者按 E 扶稳，让伤者坐到舒适姿势。"
	if task=="rest":
		var why=minimum_rest()
		if not why.is_empty(): return why
		if not rest.state().get("finished",false): return "先在卫生间安顿好，等同伴准备交替休息。"
	return ""
func minimum_rest() -> String:
	var s=state(); var f=c.model.data.five_day
	if not f.injury.get("treated",false) or not s.get("comfort",false) or s.get("record",{}).is_empty() or not ready_light(): return "包扎、记录、一次有效照料及最低照明齐备后才能交替休息。"
	if not s.lamp_fixed or float(s.light_seconds)<=0: return "轮班前把手电固定在台面边缘，睡下后仍需照亮伤者。"
	if injured_id()==0: return "伤者尚未重新连接。"
	if c.game.players.keys().any(func(id): return not rest.here(int(id))): return "全队先回到卫生间，留出伤者的位置，再交替休息。"
	return ""
func effect(task: String,who: Dictionary):
	var s=state(); var f=c.model.data.five_day
	match task:
		"surface": s.clean=true
		"light":
			if s.lamp_fixed: pass
			elif lamp_holder()>0: s["light_method"]="handheld"
			elif mount_flashlight(int(who.id)): pass
			elif not s.lamp_fixed and not s.has("mounted_flashlight") and expend("battery"): s.lamp_fixed=true; s.light_seconds=1200.0; s["light_method"]="fixed"
		"kit":
			s.opened=true
			if s.guidance=="nurse": speech.queue("nurse_material")
		"dress":
			if not s.consumed:
				s.consumed=true; w.preparation.reserve.state().gear.medical_kit=false
				var used=f.injury.get("used",[]).duplicate(); used.append_array(["密封敷料","包扎用品"]); f.injury["used"]=used
				if s.guidance=="nurse": speech.queue("nurse_record")
		"record":
			s.record={"token":f.injury.token,"time":f.injury.time,"part":f.injury.part,"used":f.injury.get("used",[]).duplicate(),"treated":true}
		"power_light":
			s.priority="light"
			# Camera power is truly switched off; its original charge survives.
			f.world.preparation["care_camera_paused"]=true
		"power_camera": s.priority="camera"; f.world.preparation["care_camera_paused"]=false
		"comfort":
			if s.get("comfort_method","water")=="water" and not s.water_spent and (s.get("water_reserved",false) or expend("water")):
				s.water_spent=true
				s.water_reserved=false; s.erase("water_owner")
				if s.get("supplies",{}).has("water"): s.supplies.water={"mode":"clean","holder":""}
				c.Nutrition.restore_consumed(c.model.data,injured_id(),"water")
			if not s.has("comfort_method"): s["comfort_method"]="water"
			s.comfort=true
			if s.get("comfort_method","")=="position":
				supplies.return_unused_water()
				var helper=c.game.players.get(int(position_work.get("helper",0)))
				if is_instance_valid(helper) and helper.peer_id!=injured_id() and helper.avatar.action=="offer": helper.avatar.action_until=helper.avatar.clock
		"rest":
			s.rested=true; f.world.preparation["care_camera_paused"]=false
			return_mounted_flashlight()
func tick(delta: float):
	if c.model.data.five_day.event!="D5-07" or state().is_empty(): return
	var s=state()
	supplies.tick()
	position_tick(delta)
	if c.model.data.five_day.done.has("surface") and not c.model.data.five_day.done.has("light"):
		var holder=lamp_holder()
		handheld_seconds=handheld_seconds+delta if holder>0 else 0.0
		if handheld_seconds>=.75:
			var who={"id":holder,"token":c.member_tokens.get(holder,""),"online":c.game.players.keys(),"station":"medical_lamp","all_here":false}
			w.finish_task("D5-07","light",who)
	c.model.data.five_day.injury.actor=injured_id()
	if s.lamp_fixed: s.light_seconds=maxf(0,float(s.light_seconds)-delta)
	rest.tick(delta)
	speech.tick()
	if float(c.model.data.five_day.event_seconds)>12 and not s.outside_voice:
		s.outside_voice=true; c.model.record_dialogue("卫生间门外 · 未核验的声音","伤哪儿了？开门，阿姨给你看看。",0)
		speech.queue("aunt_outside")
		for id in c.game.players: c.send_message(int(id),"门外：伤哪儿了？开门，阿姨给你看看。")
func request(id: int,value: String):
	if value.begins_with("move:"): supplies.request(id,value.trim_prefix("move:")); return
	if value=="fix_light":
		if c.model.data.five_day.event!="D5-07" or w.request_context(id,"medical_lamp").is_empty(): return
		var mounted=state().get("mounted_flashlight",{})
		if mounted.get("mounted",false):
			if mounted.token!=c.member_tokens.get(id,"!"): c.send_message(id,"这是同伴挂上的手电，等原持有者取回。"); return
			if return_mounted_flashlight(): w.commit()
			return
		if state().get("lamp_fixed",false): return # Existing cell-powered saves stay valid.
		var first=not c.model.data.five_day.done.has("light")
		if first and not w.Rules.available(c.model.data,w.Rules.find_task(c.model.data,"light")): return
		var fixed=mount_flashlight(id)
		# Preserve the original no-torch stock-lamp E path and old saves.
		if not fixed and not state().has("mounted_flashlight") and expend("battery"):
			state().lamp_fixed=true; state().light_seconds=1200.0; state()["light_method"]="fixed"; fixed=true
		if fixed:
			if first: w.finish_task("D5-07","light",w.request_context(id,"medical_lamp"))
			else: w.commit()
			return
		c.send_message(id,"先拿出已有手电并开灯，再在架上按 E 固定；挂过的手电保留剩余电量。")
		return
	if value in ["rest_ready","rest_cancel"]: rest.request(id,value=="rest_ready"); return
	if value=="handoff":
		if c.model.data.five_day.event!="D5-07" or w.request_context(id,"injured_player").is_empty(): return
		var hold=c.model.data.five_day.holds.get("dress",{})
		if hold.is_empty() or int(hold.actor)!=id: return
		hold["released"]=true; w.inputs.erase(id); w.commit(); c.send_message(id,"包扎进度已保留，同伴可在伤者身旁接着处理。"); return
	if value in ["water","position"]:
		if c.model.data.five_day.event!="D5-07" or position_context(id).is_empty(): return
		if value=="water" and Supplies.water_count(c.model.data)<1:
			c.send_message(id,"没有可用饮水。可以调整姿势。"); return
		if value=="water" and not position_work.is_empty(): end_position()
		state()["comfort_method"]=value; w.commit()
		c.send_message(id,"已选择递饮水。拿起那瓶水，再对准伤者按 E。" if value=="water" else "已选择调整姿势。对准伤者按 E，不用饮水。")
		return
	if value=="support_position":
		if c.model.data.five_day.event!="D5-07" or state().get("comfort_method","")!="position" or not position_work.is_empty() or position_context(id).is_empty(): return
		var patient_id=injured_id(); var helper=c.game.players[id]; var hurt=c.game.players[patient_id]
		if not is_instance_valid(hurt.avatar.animation) or not is_instance_valid(hurt.avatar.model) or hurt.avatar.animated_bones<=0: return
		var neutral: Transform3D=hurt.avatar.model.get_meta("equipment_rest_transform",hurt.avatar.model.transform)
		position_work={"helper":id,"patient":patient_id,"helper_token":c.member_tokens.get(id,""),"patient_token":c.member_tokens.get(patient_id,""),"helper_at":helper.global_position,"patient_at":hurt.global_position,"model_y":neutral.origin.y,"elapsed":0.0}
		state()["comfort_support"]={"patient":patient_id,"helper":id}
		hurt.avatar.play_action("seated",POSITION_SECONDS+1.2)
		if helper!=hurt: helper.avatar.play_action("offer",POSITION_SECONDS+1.2)
		w.commit(); return
	if c.model.data.five_day.event!="D5-07" or w.request_context(id,"medical_surface").is_empty(): return
	if value=="dirty": c.send_message(id,"污染帆布属于另一侧，不能放到洁净面处理伤口。改取标明密封的敷料。"); return
	if value=="battery" and state().lamp_fixed and state().light_seconds<300 and expend("battery"): state().light_seconds+=1200; w.commit()
	if value=="guidance_card": state().guidance="card"; c.model.fact("five_care_guidance","医院图示卡","护士站无法继续通话时，按已带回的图示卡处理；已完成的处理和消耗保留。"); w.commit()
func input(event: InputEvent) -> bool:
	if supplies.input(event): return true
	if c.public.five_day.event=="D5-07" and event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode if event.physical_keycode else event.keycode)==KEY_E and c.aim()=="five_patient":
		var s=c.public.five_day.world.get("medical_care",{})
		if s.get("comfort_method","")=="position" and not s.get("comfort",false) and w.Rules.available(c.public,w.Rules.find_task(c.public,"comfort")):
			c.request("five_medical","support_position"); return true
	if c.public.five_day.event=="D5-07" and event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode if event.physical_keycode else event.keycode)==KEY_E and c.aim()=="five_medical_lamp":
		if c.public.five_day.done.has("light") or w.Rules.available(c.public,w.Rules.find_task(c.public,"light")):
			c.request("five_medical","fix_light"); return true
	return false
func hint(key: String) -> String:
	if c==null: return ""
	var f=c.public.get("five_day",{})
	var mounted=f.get("world",{}).get("medical_care",{}).get("mounted_flashlight",{})
	if f.get("event","")=="D5-07" and key=="five_medical_lamp" and mounted.get("mounted",false):
		return "[ E ] 取回手电" if mounted.token==Identity.token(c,c.game.local_player.peer_id) else "同伴已固定手电"
	if f.get("event","")=="D5-07" and key=="five_medical_lamp" and f.get("done",{}).has("light") and not f.get("world",{}).get("medical_care",{}).get("lamp_fixed",false):
		return "[ E ] 固定手电"
	if f.get("event","")=="D5-07" and key=="five_patient" and comfort_ready(c.public):
		var s=f.world.get("medical_care",{})
		if s.get("comfort_method","water")=="position": return "[ E ] 扶伤者坐稳 · 不用水"
		if Supplies.water_count(c.public)<1: return "没有可用饮水"
		var p=c.game.local_player
		if int(Physical.owned(c.public,p.peer_id).get("care_water",0))>0:
			return "[ E ] 递饮水给伤者 · 用一瓶" if p.inventory.equipped=="care_water" else "[ B ] 拿出床边饮水，再递给伤者"
		var bottle=s.get("supplies",{}).get("water",{}).get("mode","")
		if bottle=="clean": return "先从洁净台面拿起饮水"
		if bottle=="held": return "床边饮水在同伴手里"
		return "先到储备架拿起床边饮水"
	return ""
func supports_panel(key: String) -> bool:
	return c!=null and c.public.get("five_day",{}).get("event","")=="D5-07" and c.Layout.base_key(key) in BINDINGS.values()+["bath"]
func panel(key: String) -> bool:
	if not supports_panel(key): return false
	key=c.Layout.base_key(key)
	var s=c.public.five_day.world.get("medical_care",{})
	if key=="five_medical_power":
		c.paragraph("剩余电力供给哪一处？")
		for task in w.Rules.tasks(c.public,"bath_power"):
			c.option("操作面照明" if task.id=="power_light" else "门外监控","five_act","D5-07/"+task.id,"bath_power")
		return true
	if key=="bath":
		c.paragraph(rest.hint()); c.option("准备休息","five_medical","rest_ready","bath"); c.option("起身继续值守","five_medical","rest_cancel","bath"); return true
	if key=="five_patient":
		var hold=c.public.five_day.holds.get("dress",{})
		if not hold.is_empty():
			c.paragraph("松手可暂停包扎。")
			if int(hold.actor)==c.game.local_player.peer_id and not hold.get("released",false): c.option("保留进度，将处理交给同伴","five_medical","handoff","injured_player")
		if s.get("comfort",false):
			c.paragraph("照料已完成："+("伤者已喝下一瓶饮水。" if s.get("water_spent",false) else "伤者已坐稳，未用饮水。")+"\n可以在卫生间确认休息。")
		elif comfort_ready(c.public):
			var bottles=Supplies.water_count(c.public)
			c.paragraph(("可用饮水 %s 瓶（含已摆到床边的饮水）。"%bottles if bottles>0 else "没有可用饮水。可以扶伤者坐稳。")+"\n当前选择："+("调整姿势" if s.get("comfort_method","water")=="position" else "递饮水" if bottles>0 else "尚未选择"))
			if bottles>0: c.option("选择递饮水（用一瓶）","five_medical","water","injured_player")
			c.option("选择调整姿势（保留饮水）","five_medical","position","injured_player")
		else: c.paragraph("先完成包扎、填写记录并分配电力，再回来照料伤者。")
	var light_status="手电还未固定" if not s.get("lamp_fixed",false) else "照明已熄灭，请补入备用电池" if float(s.get("light_seconds",0))<=0 else "手电电量偏低，可补入备用电池" if float(s.get("light_seconds",0))<300 else "手电照明稳定"
	if key=="five_medical_card" and not s.get("record",{}).is_empty():
		var r=s.record; c.paragraph("伤情记录\n受伤 %02d:%02d · %s\n已用：%s\n完成包扎，清晨交接后接受观察。"%[int(r.time)/60,int(r.time)%60,r.part,"、".join(r.used)])
	elif key in ["five_medical_surface","five_medical_card"]:
		c.paragraph("医疗包、密封敷料和剩余饮水从储物处取出，摆在洁净台面；污染帆布放另一侧。\n%s；收音机使用独立电池。\n指导来源：%s"%[light_status,"原护士站联系 / 图示卡备用" if s.get("guidance","")=="nurse" else "医院图示卡"])
		if s.get("guidance","")=="nurse": c.option("通话中断，改用已带回的图示卡","five_medical","guidance_card","medical_surface")
	if key=="five_medical_lamp": c.paragraph(light_status)
	if key in ["five_medical_surface","five_medical_lamp"] and s.get("lamp_fixed",false) and float(s.get("light_seconds",0))<300: c.option("用一节储备电池补充手电","five_medical","battery","medical_surface")
	return true
func visuals():
	if not is_instance_valid(lamp): return
	var support=c.public.five_day.world.get("medical_care",{}).get("comfort_support",{})
	for id in position_camera.keys():
		if c.public.five_day.event=="D5-07" and int(support.get("patient",0))==int(id): continue
		var p=c.game.players.get(id)
		if is_instance_valid(p) and p.local: p.camera.position.y=float(position_camera[id])
		position_camera.erase(id)
	if c.public.five_day.event=="D5-07" and not support.is_empty():
		var hurt=c.game.players.get(int(support.patient)); var helper=c.game.players.get(int(support.helper))
		if is_instance_valid(hurt):
			hurt.avatar.play_action("seated",POSITION_SECONDS+1.2)
			if hurt.local:
				if not position_camera.has(hurt.peer_id): position_camera[hurt.peer_id]=hurt.camera.position.y
				hurt.camera.position.y=1.04
		if is_instance_valid(helper) and helper!=hurt and not c.public.five_day.world.get("medical_care",{}).get("comfort",false): helper.avatar.play_action("offer",POSITION_SECONDS+1.2)
	rest.visuals()
	speech.visuals()
	var f=c.public.five_day; var s=f.world.get("medical_care",{}); var active=f.event=="D5-07"
	for key in BINDINGS.values(): c.targets[key].collision_layer=4 if active else 0
	for key in models:
		if key=="card": continue
		if key!="medical_kit" or active: models[key].visible=active
	if active:
		w.clinic.medical_card.place("care",w.root,surface+Vector3(-.20,.003,.24)); w.clinic.medical_card.update_record(s.get("record",{}))
		models.card.visible=not f.done.has("record")
	elif w.clinic.medical_card.owner=="care": models.card.hide()
	models.flashlight.visible=active and s.get("lamp_fixed",false)
	fixed_lamp_audio(active,s)
	models.dressing.visible=active and s.get("opened",false) and not s.get("consumed",false)
	if active: models.medical_kit.visible=s.get("opened",false)
	# The reliable inventory snapshot disarms the mounted owner locally too.
	# Do not let its stale F switch return through a later ordinary pose packet.
	# An explicitly equipped remaining body retains its normal personal switch.
	if active:
		var mounted=s.get("mounted_flashlight",{})
		for id in c.game.players:
			var p=c.game.players[id]
			if mounted.get("mounted",false) and Identity.token(c,int(id),c.public)==mounted.get("token","") and p.inventory.equipped!="flashlight": p.flashlight=false
			if not p.effective_flashlight() and is_instance_valid(p.lamp): p.lamp.visible=false
	var holder=lamp_holder(0,c.public) if active else 0
	lamp.visible=active and (s.get("lamp_fixed",false) and float(s.get("light_seconds",0))>0 or holder>0)
	if s.get("lamp_fixed",false) and float(s.get("light_seconds",0))>0:
		align_fixed_lamp()
	elif holder>0:
		var p=c.game.players[holder]; var yaw=p.yaw if p.local else p.target_yaw
		lamp.global_position=p.global_position+Vector3(0,1.5,0)+Vector3(.15,-.14,-.10).rotated(Vector3.UP,yaw)
		lamp.global_rotation=Vector3(p.pitch,yaw,0); lamp.spot_angle=38; lamp.spot_range=19; lamp.light_energy=2.5
	caption.visible=false
	supplies.visuals()
	for id in c.game.players:
		if int(id)!=int(f.injury.get("actor",0)): continue
		var p=c.game.players[id]; patient.global_position=p.global_position+Vector3(.18,.85,0)
		patient.set_meta("approach",w.root.to_local(p.global_position if p.local else p.global_position+Vector3(.65,0,0)))
		if is_instance_valid(models.blanket): models.blanket.global_position=p.global_position+Vector3(0,.4,0)
func restore():
	for id in position_camera:
		var p=c.game.players.get(id)
		if is_instance_valid(p) and p.local: p.camera.position.y=float(position_camera[id])
	position_camera={}; position_work={}
	rest.restore(); speech.restore(); supplies.restore(); handheld_seconds=0; lamp=null; patient=null; caption=null; models={}; lamp_audio_previous={}; lamp_support=AABB()
static func valid(s: Variant) -> bool:
	if s is Dictionary and s.has("water_owner"):
		var token=s.water_owner
		if not token is String or token.length()!=64 or not s.get("water_reserved",false) or s.get("water_spent",false): return false
		for offset in token.length():
			if token[offset] not in "0123456789abcdef": return false
	if s is Dictionary and s.has("mounted_flashlight"):
		var mounted=s.mounted_flashlight
		if not mounted is Dictionary or mounted.size()!=2 or not mounted.get("token") is String or mounted.token.length()!=64 or not mounted.get("mounted") is bool: return false
		for offset in mounted.token.length():
			if mounted.token[offset] not in "0123456789abcdef": return false
		if mounted.mounted!=s.get("lamp_fixed",false) or s.get("light_method","")!="fixed": return false
	if s is Dictionary and s.has("supplies") and not preload("res://scripts/campaign/five_day_care_supplies.gd").valid(s.supplies): return false
	if s is Dictionary and s.has("light_method") and s.light_method not in ["fixed","handheld"]: return false
	if s is Dictionary and s.has("speech_cues") and not preload("res://scripts/campaign/five_day_care_speech.gd").valid(s.speech_cues): return false
	if s is Dictionary and s.has("rotation") and not preload("res://scripts/campaign/five_day_care_rest.gd").valid(s.rotation): return false
	if s is Dictionary and s.has("comfort_method") and s.comfort_method not in ["water","position"]: return false
	if s is Dictionary and s.has("comfort_support"):
		var support=s.comfort_support
		if not support is Dictionary or support.size()!=2 or not support.has("patient") or not support.has("helper"): return false
		for id in support.values():
			if not (id is int or id is float) or not is_finite(float(id)) or id<1 or id>2147483647 or id!=floor(id): return false
		if s.get("comfort_method","")!="position": return false
	if not s is Dictionary or not s.get("record") is Dictionary or s.get("priority") not in ["","light","camera"] or s.get("guidance") not in ["nurse","card"]: return false
	for key in ["clean","dirty_separated","lamp_fixed","opened","consumed","comfort","water_spent","outside_voice","rested"]:
		if not s.get(key) is bool: return false
	var n=s.get("light_seconds")
	if not (n is int or n is float) or not is_finite(float(n)) or n<0 or n>100000: return false
	if (s.opened and (not s.clean or not s.dirty_separated or not s.lamp_fixed and s.get("light_method","")!="handheld" and not s.has("mounted_flashlight"))) or (s.consumed and not s.opened) or (s.comfort and not s.water_spent and s.get("comfort_method","")!="position"): return false
	if not s.record.is_empty():
		var r=s.record
		if not r.get("token") is String or not r.get("part") is String or not r.get("used") is Array or r.get("treated")!=true or not s.consumed: return false
		if not (r.get("time") is int or r.get("time") is float) or not is_finite(float(r.time)) or r.time<0: return false
	return true

func place_fixed_flashlight():
	var body: Node3D=models.flashlight
	# Balance the real head and tail on the existing washer top. The small
	# resting pitch is measured from the original vertices, not an added stand.
	var points=PackedVector3Array()
	for node in body.find_children("*","MeshInstance3D",true,false):
		var frame=node.transform; var parent=node.get_parent()
		while parent!=body: frame=parent.transform*frame; parent=parent.get_parent()
		for index in node.mesh.get_surface_count():
			for point in node.mesh.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]: points.append(frame*point)
	var low=0.0; var high=.35
	for iteration in 18:
		var angle=(low+high)*.5; var tilt=Basis(Vector3.RIGHT,angle); var front=INF; var tail=INF
		for point in points:
			if point.z<-.05: front=minf(front,(tilt*point).y)
			if point.z>.05: tail=minf(tail,(tilt*point).y)
		if front<tail: low=angle
		else: high=angle
	body.basis=Basis.looking_at(Vector3(-.6,0,-.8).normalized())*Basis(Vector3.RIGHT,(low+high)*.5)
	body.position=Vector3.ZERO
	var box=preload("res://scripts/asset_library.gd").new().bounds(body)
	var bottom=INF
	for point in points: bottom=minf(bottom,(body.basis*point).y)
	body.position=Vector3(lamp_support.end.x-.10,lamp_support.end.y+.001,lamp_support.end.z-.10)-Vector3(box.get_center().x,bottom,box.get_center().z)
	var target=c.targets.five_medical_lamp
	target.position=body.position+box.get_center(); target.get_child(0).shape.size=Vector3(.24,.10,.10)
func align_fixed_lamp():
	# Match the measured genuine Lens on every refresh, including after a
	# temporary companion-held fallback; preserve the medical 3m/60deg beam.
	lamp.global_transform=models.flashlight.global_transform*Props.marker_transform(models.flashlight,"Lens")
	lamp.spot_angle=60; lamp.spot_range=3; lamp.light_energy=.45
func fixed_lamp_audio(active: bool,s: Dictionary):
	var current={"active":active,"fixed":bool(s.get("lamp_fixed",false))}
	var previous=lamp_audio_previous; lamp_audio_previous=current
	if previous.is_empty() or not active or not previous.active or previous.fixed==current.fixed: return
	InteractionAudio.play(c,models.flashlight,"cargo_place" if current.fixed else "cargo_pickup")
