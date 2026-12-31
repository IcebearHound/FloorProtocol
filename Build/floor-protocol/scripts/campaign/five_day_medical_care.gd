extends RefCounted
const FieldInput=preload("res://scripts/field_mouse.gd")
## Stable, interruptible bedside work. Consumables belong to saved host state.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Supplies=preload("res://scripts/campaign/five_day_care_supplies.gd")
const BENCH=Supplies.BENCH
# Keep the original task names in saves and requests; aim at one physical tray.
const BINDINGS={"medical_surface":BENCH,"medical_lamp":BENCH,"medical_card":BENCH,"injured_player":"five_patient","bath_power":BENCH}
const DETAILS=["five_medical_lamp","five_medical_card","five_medical_power"]
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Props=preload("res://scripts/held_prop_factory.gd")
const InteractionAudio=preload("res://scripts/world_interaction_audio.gd")
const Identity=preload("res://scripts/campaign/five_day_care_identity.gd")
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var lamp: SpotLight3D
var spill: OmniLight3D
var clipboard: Vector3
var surface=Vector3.ZERO
var dirty=Vector3.ZERO
var patient: Area3D
var fittings
var models={}
var lamp_support=AABB()
var lamp_audio_previous={}
var supplies=Supplies.new()
var handheld_seconds=0.0
var position_work={}
const POSITION_SECONDS=2.0
const CELL_SECONDS=1200.0
const BLEED_GRACE=60.0
const BLEED_INTERVAL=15.0
const BLEED_DAMAGE=4.0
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
	var shaft=c.map.get_node("Entrances/A02_Bathroom").get_meta("shaft_center")
	dirty=shaft+Vector3(-.46,.20,-1.36)
	var approach=w.approach("pipe")-c.ORIGIN
	var top=Vector3(surface.x,lamp_support.end.y,surface.z)
	clipboard=top+Vector3(-.155,.010,.180)
	# Cover the washer top up to the handle, below the separate radio rack.
	w.anchor(BENCH,"急救台",top+Vector3(0,.11,0),approach)
	c.targets[BENCH].get_child(0).shape.size=Vector3(bounds.size.x,.22,bounds.size.z)
	w.anchor("five_medical_lamp","固定手电 · 独立照明",top+Vector3(.225,.04,.225),approach)
	w.anchor("five_medical_card","伤情夹板 · 医院图示卡",clipboard+Vector3.UP*.012,approach)
	w.anchor("five_medical_power","架下分电器 · 照明 / 监控",top+Vector3(-.052,.224,-.172),approach)
	# These are prop and panel anchors, not competing reticle targets.
	for key in DETAILS: c.targets[key].collision_layer=0
	# The high selector extends above the washer but opens the same bench.
	var selector_hit=CollisionShape3D.new()
	selector_hit.shape=BoxShape3D.new(); selector_hit.shape.size=Vector3(.085,.107,.239)
	selector_hit.position=c.targets.five_medical_power.position-c.targets[BENCH].position
	c.targets[BENCH].add_child(selector_hit)
	w.anchor("five_patient","伤者 · 前臂处理",approach+Vector3(0,.95,0),approach)
	patient=c.targets.five_patient
	models.medical_kit=w.preparation.reserve.kit
	for spec in [["dressing","sealed_dressing",surface+Vector3(.15,.02,.10),.10],["blanket","medical_blanket",approach+Vector3(0,.2,0),1.25],["dirty_canvas","canvas",dirty,.7]]:
		var model=preload("res://scripts/campaign/quarantine_bundle.gd").used_sheet() if spec[0]=="dirty_canvas" else w.Assets.instantiate(spec[1])
		w.root.add_child(model)
		var b=preload("res://scripts/asset_library.gd").new().bounds(model)
		if b.size.length()>.001: model.scale=Vector3.ONE*(float(spec[3])/maxf(.01,b.size.length()))
		model.position=spec[2]-Vector3(b.get_center().x,b.position.y,b.get_center().z)*model.scale; models[spec[0]]=model
	rest.fit(shaft,models.blanket)
	models.card=w.clinic.medical_card.paper
	var torch=Props.create("flashlight",preload("res://scripts/asset_library.gd").new()); w.root.add_child(torch); models.flashlight=torch
	place_fixed_flashlight()
	lamp=SpotLight3D.new(); w.root.add_child(lamp); lamp.light_color=Color("fff0cd"); lamp.light_energy=2.5; lamp.shadow_enabled=false
	align_fixed_lamp()
	spill=OmniLight3D.new()
	spill.light_color=Color("ffdda3"); spill.omni_range=3.2; spill.light_energy=.9
	spill.shadow_enabled=false; spill.visible=false
	w.root.add_child(spill); spill.position=surface+Vector3(0,.55,0)
	supplies.setup(self)
	fittings=preload("res://scripts/campaign/bedside_fittings.gd").new()
	fittings.build(self)
func initialize():
	if c.model.data.five_day.event!="D5-07":
		# Earlier dawn saves can still contain the genuine unspent care bottle.
		if c.model.data.five_day.event in ["E-01","E-02"] and c.model.data.stage=="home": supplies.return_unused_water()
		return
	if not state().is_empty():
		# A saved presentation marker cannot resume an unobserved physical action.
		if position_work.is_empty(): state().erase("comfort_support")
		supplies.prepare(); rest.initialize(); normalize_mounted_flashlight(); return
	c.model.data.five_day.world.medical_care={"clean":false,"dirty_separated":false,"lamp_fixed":false,"light_seconds":0.0,"opened":false,"consumed":false,"record":{},"comfort":false,"water_spent":false,"priority":"","outside_voice":false,"rested":false,"guidance":"nurse" if c.model.data.five_day.items.get("nurse_channel",false) else "card"}
	supplies.prepare()
	c.model.data.power=0; c.remember_members(); c.model._checkpoint()
	rest.initialize()
static func valid_mount_token(token: String) -> bool:
	if token.length()!=64: return false
	for offset in token.length():
		if token[offset] not in "0123456789abcdef": return false
	return true
func normalize_mounted_flashlight():
	var mounted=state().get("mounted_flashlight",{})
	# A remaining body may legitimately be equipped as a second torch.
	if not mounted.get("mounted",false): return
	# Reload never adjusts stock or refills the saved lamp clock.
	for id in c.game.players:
		if c.member_tokens.get(id,"!")==mounted.get("token","") and int(Physical.owned(c.model.data,id).get("flashlight",0))==0:
			var p=c.game.players[id]
			if p.inventory.equipped=="flashlight": p.inventory.equipped="none"
			p.flashlight=false
			if is_instance_valid(p.lamp): p.lamp.visible=false
func can_mount_flashlight(id: int) -> bool:
	var p=c.game.players.get(id); var s=state(); var token=str(c.member_tokens.get(id,""))
	if not Physical.live(p) or s.is_empty() or s.lamp_fixed or not valid_mount_token(token): return false
	if w.request_context(id,"medical_lamp").is_empty() or int(c.model.data.supplies.get("flashlight",0))<1 or not p.effective_flashlight() or not supplies.carried(token).is_empty(): return false
	return not c.model.data.has("physical_items") or int(c.model.data.physical_items.bags.get(token,{}).get("flashlight",0))>0
func mount_flashlight(id: int) -> bool:
	if not can_mount_flashlight(id): return false
	var s=state(); var token=str(c.member_tokens[id]); var p=c.game.players[id]
	if not c.model.spend_from("flashlight",1,token): return false
	# Older saves keep the most recently returned torch's clock in the slot.
	# A different member can use the empty clip without resetting either cell.
	var charges=s.get("returned_cells",{})
	if s.has("mounted_flashlight"): charges[s.mounted_flashlight.token]=s.light_seconds
	s.light_seconds=charges.get(token,CELL_SECONDS)
	charges.erase(token)
	if charges.is_empty(): s.erase("returned_cells")
	else: s["returned_cells"]=charges
	s["mounted_flashlight"]={"token":token,"mounted":true}; s.lamp_fixed=true; s["light_method"]="fixed"
	p.inventory.equipped="none"; p.flashlight=false
	if is_instance_valid(p.lamp): p.lamp.visible=false
	# The enclosing task/commit persists the hand and lamp together.
	c.remember_member(id,false)
	return true
func fix_light(id: int) -> bool:
	var s=state()
	if s.is_empty() or s.lamp_fixed: return false
	if mount_flashlight(id): return true
	if not expend("battery"): return false
	# The stock lamp has no personal body to return at the end of the watch.
	s.erase("mounted_flashlight")
	s.lamp_fixed=true; s.light_seconds=CELL_SECONDS; s["light_method"]="fixed"
	return true
func return_mounted_flashlight() -> bool:
	var s=state(); var mounted=s.get("mounted_flashlight",{})
	if not mounted.get("mounted",false): return false
	c.model.data.supplies["flashlight"]=int(c.model.data.supplies.get("flashlight",0))+1
	if c.model.data.has("physical_items"):
		var kit=Physical.bag(c.model.data,mounted.token)
		kit.flashlight=int(kit.get("flashlight",0))+1
	mounted.mounted=false; s.lamp_fixed=false
	# The original owner gets the torch back, not a fresh cell.
	return true
func injured_id() -> int:
	var token=str(c.model.data.five_day.injury.get("token",""))
	if token.is_empty(): return 0
	for id in c.game.players:
		if c.member_tokens.get(id,"!")==token: return int(id)
	return 0

func has_helper(patient_id: int) -> bool:
	for id in c.game.players:
		var ally=c.game.players[id]
		if int(id)!=patient_id and is_instance_valid(ally) and not ally.downed and not ally.captured: return true
	return false

# Authority only. The original sheet takes precedence over the last dresser,
# so passing it to a different helper also passes the job. Never assign the
# patient while another player is connected, even if that player is down.
func writer_id(preferred: int=0) -> int:
	var patient_id=injured_id()
	if preferred==0: preferred=int(state().get("recorder",0))
	var bags=c.model.data.get("physical_items",{}).get("bags",{})
	var next=0
	for id in c.game.players:
		var p=c.game.players[id]
		var token=str(c.member_tokens.get(id,""))
		if token.is_empty() or not Physical.live(p): continue
		if int(id)==patient_id and c.game.players.size()>1: continue
		if int(bags.get(token,{}).get("medical_card",0))>0: return int(id)
		if next==0 or id==preferred or (next!=preferred and id<next): next=int(id)
	return next

func assign_record():
	var f=c.model.data.five_day
	if not f.done.has("dress") or f.done.has("record"): return
	var writer=writer_id()
	var s=state()
	s["recorder"]=writer
	var hold=f.holds.get("record",{})
	if not hold.is_empty() and (int(hold.actor)!=writer or hold.get("token","")!=c.member_tokens.get(writer,"")):
		hold.released=true
		var old=int(hold.actor)
		if w.inputs.get(old,{}).get("task")=="record": w.inputs.erase(old)
	if writer==0: return
	# Solo -> co-op, a legacy save, or a disconnected writer whose bag went
	# back to an injured host. Move the one real sheet, never mint a spare.
	var bags=c.model.data.get("physical_items",{}).get("bags",{})
	for token in bags:
		if int(bags[token].get("medical_card",0))<=0 or token==c.member_tokens[writer]: continue
		bags[token]["medical_card"]=0
		Physical._clear_saved_hand(c.model.data,token,"medical_card")
		var owner=c.member_tokens.find_key(token)
		if owner!=null and c.game.players.has(owner):
			var p=c.game.players[owner]
			if p.inventory.equipped=="medical_card": p.inventory.equipped="none"
			c.send_message(owner,"图示卡已放回急救台，交给队友填写。")
		w.preparation.reserve.state().gear["medical_card"]=true
		w.commit()
		break

# All peers read the host's assignment, not a client-local token table.
func record_turn() -> Dictionary:
	var f=c.public.five_day; var me=c.game.local_player
	var writer=int(f.world.medical_care.get("recorder",me.peer_id if c.game.players.size()==1 else 0))
	var hold=f.holds.get("record",{})
	if writer!=me.peer_id or (c.game.players.size()>1 and me.peer_id==int(f.injury.get("actor",0))):
		var other=c.game.players.get(writer)
		var title="等队友恢复行动后填卡"
		if is_instance_valid(other) and other!=me:
			var who=str(other.name_tag).left(7)
			title=who+"正在填写伤情卡" if int(hold.get("actor",0))==writer and not hold.get("released",false) else "由"+who+"填写伤情卡"
		return {"value":"wait","title":title}
	if me.inventory.equipped!="medical_card":
		var hint=Physical.custody_hint(c.public,me.peer_id,"medical_card","图示卡")
		if not hint.is_empty(): return {"value":"wait","title":hint}
		return {"value":"card","title":"拿起图示卡"}
	return {"value":"record","title":"继续填写伤情卡" if float(hold.get("progress",0))>0 else "填写伤情卡"}

func owns_wrap(hold: Dictionary,token: String) -> bool:
	return token.length()==64 and hold.get("token","")==token

func can_keep_wrap(hold: Dictionary,token: String,patient_id: int) -> bool:
	var actor=int(hold.actor)
	return owns_wrap(hold,token) and Physical.live(c.game.players.get(actor)) and (actor!=patient_id or not has_helper(patient_id))

func release_wrap(hold: Dictionary):
	var actor=int(hold.actor)
	hold["released"]=true
	if w.inputs.get(actor,{}).get("task")=="dress": w.inputs.erase(actor)

# A reused peer number does not own the previous hand or its last pulse.
# Keep the wrap itself on the patient, including progress from older saves.
func release_stale_wrap(patient_id: int):
	var hold=c.model.data.five_day.get("holds",{}).get("dress",{})
	if hold.is_empty() or hold.get("released",false): return
	if not can_keep_wrap(hold,c.member_tokens.get(int(hold.actor),""),patient_id):
		release_wrap(hold)

func update_wound(delta: float):
	if not c.game.authority: return
	var f=c.model.data.five_day; var s=state()
	if f.event!="D5-07" or s.is_empty(): return
	var id=injured_id()
	f.injury.actor=id
	if f.injury.get("treated",false) or f.done.has("dress") or f.get("failed",false): return
	release_stale_wrap(id)
	var hurt=c.game.players.get(id)
	if not is_instance_valid(hurt) or hurt.downed or hurt.captured or delta<=0.: return
	# Only the host's live bedside time counts. Store the remainder before
	# Vitals saves damage so reloading cannot replay or reset a blood loss.
	var left=float(s.get("bleed_in",BLEED_GRACE))-delta
	if left>0.:
		s["bleed_in"]=left
		return
	s["bleed_in"]=BLEED_INTERVAL
	var amount=c.vitals.bleed(hurt,BLEED_DAMAGE)
	if amount>0.:
		c.send_message(id,"伤口还在流血，生命 −%s。"%str(snappedf(amount,.01))+("请队友帮你包扎。" if has_helper(id) else "尽快包扎前臂。"))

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
	if not rest.seated(hurt.peer_id) or not is_instance_valid(hurt.equipment) or hurt.equipment.rest_motion!=rest.poses[hurt.peer_id].motion: return false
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
		if not is_instance_valid(hurt) or injured_id()!=int(position_work.patient) or hurt.downed or hurt.hidden or hurt.traversing or hurt.captured or not rest.at_pad(hurt) or rest.state().get("active",false):
			end_position(); w.commit()
		return
	var id=int(position_work.helper); var patient_id=injured_id(); var who=position_context(id)
	if who.is_empty() or patient_id!=int(position_work.patient) or c.member_tokens.get(id,"")!=position_work.helper_token or c.member_tokens.get(patient_id,"")!=position_work.patient_token:
		end_position(); w.commit(); return
	var helper=c.game.players[id]; var hurt=c.game.players[patient_id]
	if (helper!=hurt and helper.global_position.distance_to(position_work.helper_at)>.20) or not rest.at_pad(hurt) or hurt.captured or helper.captured:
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
	if task=="surface" and not s.dirty_separated: return "把台上的帆布放进红筐。"
	if task=="light" and not ready_light() and not can_mount_flashlight(id) and preload("res://scripts/campaign/five_day_reserve.gd").total(c.model.data,"battery")<1: return "请同伴拿出手电照向台面，或用储备电池固定照明。"
	if task=="kit" and (not s.clean or not s.dirty_separated or not ready_light(id)): return "请把台面照亮，单人可将手电固定在台面边缘。"
	if task=="kit" and not supplies.ready():
		var stock=Supplies.pickup(supplies.state())
		return str(stock.title)+"，放到急救台上。" if not stock.is_empty() else "把手里的医疗用品放到急救台上。"
	if task=="kit" and not f.items.get("medical_kit",false): return "请将医院取得的密封医疗包取到操作面。"
	if task=="dress":
		var patient_id=injured_id()
		# A helper's request can arrive between a roster change and the next tick.
		release_stale_wrap(patient_id)
		if not Physical.live(c.game.players.get(id)) or str(c.member_tokens.get(id,"")).length()!=64: return "恢复行动后再接手包扎。"
		if patient_id==0: return "伤者身份不在线，请等原伤者重新连接；不会把伤势转给新队员。"
		if id==patient_id and has_helper(patient_id): return "稳住手臂，让队友靠近你，按住 E 包扎。"
		if not Physical.live(c.game.players[patient_id]): return "先让伤者恢复行动。"
		if not supplies.ready(): return "密封用品离开了洁净台面，先放回再继续处理。"
		if not ready_light(id) or not s.opened: return "照明或密封用品未就位，包扎进度暂停。"
		if c.game.players[id].global_position.distance_to(c.game.players[patient_id].global_position)>1.9: return "请靠近伤者前臂，在无遮挡处稳定处理。"
	if task=="record":
		if not s.consumed: return "完成处理后记录实际已用物品。"
		if id!=writer_id(): return "请让负责记录的队友填写伤情卡。"
	if task=="power_camera" and float(f.world.get("preparation",{}).get("backup_seconds",0))<=0: return "监控备用电源已耗尽，可选择保留独立照明。"
	if task=="comfort" and s.get("comfort_method","water")=="water" and Supplies.water_count(c.model.data)<1 and not s.water_spent: return "没水了。对准伤者按 E 扶稳，不用水。"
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
			else: fix_light(int(who.id))
		"kit":
			s.opened=true
			if s.guidance=="nurse": speech.queue("nurse_material")
		"dress":
			s.erase("bleed_in")
			s["recorder"]=writer_id(int(who.id))
			if not s.consumed:
				s.consumed=true; w.preparation.reserve.state().gear.medical_kit=false
				var used=f.injury.get("used",[]).duplicate(); used.append_array(["密封敷料","包扎用品"]); f.injury["used"]=used
				if s.guidance=="nurse": speech.queue("nurse_record")
		"record":
			s.erase("recorder")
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
				if s.get("supplies",{}).has("water"):
					supplies.release_water()
					s.supplies.water={"mode":"clean","holder":""}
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
	update_wound(delta)
	assign_record()
	if s.lamp_fixed: s.light_seconds=maxf(0,float(s.light_seconds)-delta)
	rest.tick(delta)
	speech.tick()
	var seconds=float(c.model.data.five_day.event_seconds)
	if not s.outside_voice and (seconds>18. or (s.opened and seconds>6.)):
		s.outside_voice=true; c.model.record_dialogue("卫生间门外 · 未核验的声音","伤哪儿了？开门，阿姨给你看看。",0)
		speech.queue("aunt_outside")
func request(id: int,value: String):
	if value.begins_with("move:") or value=="case":
		var item=supplies.request(id,Supplies.KEYS.medical_kit if value=="case" else value.trim_prefix("move:"),value=="case")
		if item!=null: c.equip_owned_item(id,item)
		return
	if value=="card":
		take_card(id); return
	if value in ["fix_light","take_light"]:
		if c.model.data.five_day.event!="D5-07" or w.request_context(id,"medical_lamp").is_empty(): return
		if value=="take_light":
			var mounted=state().get("mounted_flashlight",{})
			if not mounted.get("mounted",false): return
			if mounted.token!=c.member_tokens.get(id,"!"): c.send_message(id,"这是同伴挂上的手电，等原持有者取回。"); return
			if return_mounted_flashlight(): w.commit()
			return
		if state().get("lamp_fixed",false): return
		var first=not c.model.data.five_day.done.has("light")
		if first and not w.Rules.available(c.model.data,w.Rules.find_task(c.model.data,"light")): return
		if fix_light(id):
			if first: w.finish_task("D5-07","light",w.request_context(id,"medical_lamp"))
			else: w.commit()
			return
		c.send_message(id,"先拿出已有手电并开灯，再在架上按 E 固定；挂过的手电保留剩余电量。")
		return
	if value=="rise":
		if c.model.data.five_day.event!="D5-07" or position_work.is_empty() or id!=injured_id() or id!=int(position_work.patient): return
		if rest.state().get("active",false): return
		end_position()
		if rest.state().get("members",{}).get(c.member_tokens[id],{}).get("ready",false): rest.request(id,false)
		else: w.commit()
		return
	if value in ["rest_ready","rest_cancel"]: rest.request(id,value=="rest_ready"); return
	if value=="handoff":
		if c.model.data.five_day.event!="D5-07" or w.request_context(id,"injured_player").is_empty(): return
		var hold=c.model.data.five_day.holds.get("dress",{})
		if hold.is_empty() or hold.get("released",false) or int(hold.actor)!=id or not owns_wrap(hold,c.member_tokens.get(id,"")): return
		release_wrap(hold); w.commit(); return
	if value in ["water","position"]:
		if c.model.data.five_day.event!="D5-07" or position_context(id).is_empty(): return
		if value=="water" and Supplies.water_count(c.model.data)<1:
			c.send_message(id,"没有可用饮水。可以调整姿势。"); return
		if value=="water" and not position_work.is_empty(): end_position()
		state()["comfort_method"]=value; w.commit()
		c.send_message(id,"已选择递饮水。拿起那瓶水，再对准伤者按 E。" if value=="water" else "已选择调整姿势。对准伤者按 E，不用饮水。")
		return
	if value=="give_water":
		if c.model.data.five_day.event!="D5-07" or not position_work.is_empty(): return
		var who=position_context(id)
		if who.is_empty() or not Physical.held(c,id,"care_water") or Supplies.water_count(c.model.data)<1: return
		state()["comfort_method"]="water"
		w.finish_task("D5-07","comfort",who)
		return
	if value in ["settle","support_position"]:
		if c.model.data.five_day.event!="D5-07" or not position_work.is_empty() or position_context(id).is_empty(): return
		if value=="support_position" and state().get("comfort_method","")!="position": return
		var patient_id=injured_id(); var helper=c.game.players[id]; var hurt=c.game.players[patient_id]
		if not rest.at_pad(hurt):
			c.send_message(id,"走到内门旁的蓝色坐垫前再坐下。" if hurt==helper else "让伤者先走到内门旁的蓝色坐垫前。")
			return
		if not is_instance_valid(hurt.avatar.animation) or not is_instance_valid(hurt.avatar.model) or hurt.avatar.animated_bones<=0 or not is_instance_valid(hurt.equipment): return
		state()["comfort_method"]="position"
		var neutral: Transform3D=hurt.avatar.model.get_meta("equipment_rest_transform",hurt.avatar.model.transform)
		position_work={"helper":id,"patient":patient_id,"helper_token":c.member_tokens.get(id,""),"patient_token":c.member_tokens.get(patient_id,""),"helper_at":helper.global_position,"model_y":neutral.origin.y,"elapsed":0.0}
		state()["comfort_support"]={"patient":patient_id,"helper":id}
		if helper!=hurt: helper.avatar.play_action("offer",POSITION_SECONDS+1.2)
		w.commit(); return
	if c.model.data.five_day.event!="D5-07" or w.request_context(id,"medical_surface").is_empty(): return
	if value=="dirty": c.send_message(id,"污染帆布属于另一侧，不能放到洁净面处理伤口。改取标明密封的敷料。"); return
	if value=="battery" and state().lamp_fixed and state().light_seconds<300 and expend("battery"): state().light_seconds+=CELL_SECONDS; w.commit()
	if value=="guidance_card": state().guidance="card"; c.model.fact("five_care_guidance","医院图示卡","护士站无法继续通话时，按已带回的图示卡处理；已完成的处理和消耗保留。"); w.commit()
# One decision drives the prompt and the actual press. Never use the body of
# the lamp, the paper or the bottle as an invisible shortcut to another step.
func bench_action() -> Dictionary:
	var f=c.public.five_day
	var s=f.world.get("medical_care",{})
	var layout=s.get("supplies",{})
	if not s.get("dirty_separated",false):
		if layout.get("dirty_canvas",{}).get("mode")=="stock":
			return {"title":"拿起脏帆布","value":"move:five_care_canvas"}
		return {"title":"查看急救台","value":"guide"}
	if s.lamp_fixed and float(s.light_seconds)<=0:
		return {"title":"给手电换电池","value":"lamp"}
	if not f.done.has("light") or (not s.lamp_fixed and (c.game.players.size()==1 or s.get("comfort",false))):
		return {"title":"固定手电","value":"fix_light"}
	if not s.opened:
		if layout.get("medical_kit",{}).get("mode")=="clean" and layout.get("dressing",{}).get("mode")=="clean":
			return {"title":"拆开医疗包","value":"kit"}
		if not Supplies.pickup(layout).is_empty(): return {"title":"查看取物位置","value":"guide"}
	elif f.done.has("dress"):
		if not f.done.has("record"): return record_turn()
		if not f.branches.has("power_priority"): return {"title":"分配剩余电力","value":"power"}
		if not s.comfort and layout.get("water",{}).get("mode")=="clean" and Supplies.water_available(c.public,s):
			return {"title":"拿起饮水","value":"move:five_care_water"}
	return {"title":"查看急救台","value":"guide"}

func bench_hint() -> String:
	var action=bench_action()
	if action.value=="wait": return action.title
	return ("[ 按住 E ] " if action.value=="record" else "[ E ] ")+str(action.title)

func use_bench(value: String):
	match value:
		"wait": return
		"guide": c.open_panel(BENCH)
		"lamp": c.open_panel("five_medical_lamp")
		"power": c.open_panel("five_medical_power")
		"kit": c.request("five_act","D5-07/kit","medical_surface")
		_: c.request("five_medical",value)

func input(event: InputEvent) -> bool:
	if supplies.input(event): return true
	if c.public.five_day.event!="D5-07": return false
	var code=FieldInput.pressed(event)
	if code==KEY_NONE: return false
	if code not in [KEY_E,MOUSE_BUTTON_LEFT]: return false
	var key=c.aim()
	if code==KEY_E and key=="bath" and comfort_ready(c.public):
		c.request("five_medical","settle"); return true
	if code==KEY_E and key==BENCH:
		var value=bench_action().value
		if value=="record": return false # Standard aimed hold, including release and retry.
		use_bench(value); return true
	if code==KEY_E and key=="five_medical_card" and wants_card():
		c.request("five_medical","card"); return true
	if key=="five_patient" and c.public.five_day.done.has("kit") and not c.public.five_day.done.has("dress"):
		var turn=dressing_turn()
		if code==MOUSE_BUTTON_LEFT and turn.handoff:
			# Stop local E pulses before the release, even with E still down.
			w.local_hold=""; w.hold_event=""; w.clear_hold_attempt()
			c.request("five_medical","handoff"); return true
		if code==KEY_E and (turn.needs_helper or turn.waiting or not turn.near): return true
	if key=="five_patient" and comfort_ready(c.public):
		if code==KEY_E and bottle_in_hand():
			c.request("five_medical","give_water"); return true
		c.request("five_medical","settle"); return true
	if code==KEY_E and key=="five_medical_lamp":
		if c.public.five_day.done.has("light") or w.Rules.available(c.public,w.Rules.find_task(c.public,"light")):
			var mounted=c.public.five_day.world.medical_care.get("mounted_flashlight",{})
			c.request("five_medical","take_light" if mounted.get("mounted",false) else "fix_light"); return true
	return false
# The hospital sheet is already on the washer. Take the same one as the
# reserve drawer, without creating an extra copy in a second player's bag.
func wants_card() -> bool:
	var done=c.public.five_day.done
	return done.has("dress") and not done.has("record") and record_turn().value=="card"

func take_card(id: int):
	var f=c.model.data.five_day
	if f.event!="D5-07" or not f.done.has("dress") or f.done.has("record"): return
	if id!=writer_id(): c.send_message(id,"把图示卡留给负责记录的队友。"); return
	var p=c.game.players.get(id); var token=str(c.member_tokens.get(id,""))
	if not is_instance_valid(p) or token.length()!=64 or w.request_context(id,"medical_card").is_empty(): return
	if not Physical.aimed(p,c.targets[BENCH]) or p.inventory.busy(p): return
	var bags=c.model.data.physical_items.bags
	for other in bags:
		if other!=token and int(bags[other].get("medical_card",0))>0:
			c.send_message(id,"卡在同伴手里，让他来填。"); return
	var gear=w.preparation.reserve.state().gear
	if gear.get("medical_card",false):
		gear.erase("medical_card")
		# Dot assignment creates a StringName for a newly retrieved card.
		# Inventory keys must already be Strings before a JSON round trip.
		Physical.bag(c.model.data,token)["medical_card"]=1
		Physical.reconcile(c,id)
		w.commit()
	if int(Physical.owned(c.model.data,id).get("medical_card",0))>0:
		c.equip_owned_item(id,"medical_card")

func preparation_step(f: Dictionary,layout: Dictionary,carrying: String) -> Dictionary:
	# Suggest jobs, don't lock them. Picking up the other job immediately
	# swaps roles. The last free pair of hands always goes to the canvas.
	var me=c.game.local_player.peer_id
	var free=[]
	var canvas=layout.dirty_canvas.mode=="held"
	for id in c.game.players:
		var peer=c.game.players[id]
		if not Physical.live(peer): continue
		if supplies.carried(Identity.token(c,id),layout).is_empty(): free.append(id)
	free.sort()
	if not carrying.is_empty():
		if not canvas and free.is_empty():
			return {"key":Supplies.KEYS[carrying],"title":"先放回"+Supplies.NAMES[carrying]+"，腾手收帆布"}
		return {"key":"","title":"等同伴把帆布扔进红筐"}
	if not canvas and not free.is_empty():
		var patient_id=int(f.injury.get("actor",0))
		# The patient starts by the case. In solo play they clear the washer first.
		var cleaner=free[1] if free.size()>1 and free[0]==patient_id else free[0]
		if me==cleaner: return {"key":BENCH,"title":"拿开洗衣机上的脏帆布"}
		free.erase(cleaner)
	var stock=Supplies.pickup(layout)
	if not stock.is_empty() and not free.is_empty() and me==free[0]: return stock
	return {"key":BENCH,"title":"到急救台准备照明"}

func dressing_turn() -> Dictionary:
	var f=c.public.five_day; var me=c.game.local_player
	var hold=f.holds.get("dress",{}); var id=int(hold.get("actor",0))
	var owner=c.game.players.get(id)
	var patient_id=int(f.injury.get("actor",0)); var hurt=c.game.players.get(patient_id)
	var needs_helper=hurt==me and has_helper(me.peer_id)
	var token=Identity.token(c,id)
	var mine=id==me.peer_id and owns_wrap(hold,token)
	var released=hold.get("released",false) or (id!=0 and not can_keep_wrap(hold,token,patient_id))
	var waiting=id!=0 and not mine and not released
	var near=Physical.live(hurt) and me.global_position.distance_to(hurt.global_position)<=1.9
	var pass_to=false
	if near and mine and not released and float(hold.get("progress",0))>0:
		for ally in c.game.players.values():
			if ally!=me and ally!=hurt and Physical.live(ally) and ally.global_position.distance_to(hurt.global_position)<=1.9:
				pass_to=true; break
	var who=str(owner.name_tag).left(7) if waiting else ""
	return {"waiting":waiting,"offered":released,"mine":mine,"handoff":pass_to,"who":who,"near":near,"patient":hurt==me,"needs_helper":needs_helper}

func dress_hint() -> String:
	var turn=dressing_turn()
	if turn.waiting or turn.needs_helper or not turn.near: return ""
	if turn.offered: return "[ 按住 E ] "+("收回绷带" if turn.mine else "接手包扎")
	if float(c.public.five_day.holds.get("dress",{}).get("progress",0))>0.: return "[ 按住 E ] 继续包扎"
	return "[ 按住 E ] "+("包扎右前臂" if turn.patient else "替队友包扎右前臂")

func dress_feedback(data: Dictionary):
	var turn=dressing_turn()
	data.wrap=turn
	var arm=w.wound_visuals.forearm
	if turn.near and not turn.needs_helper and is_instance_valid(arm) and arm.is_visible_in_tree() and not turn.waiting:
		var mark=arm.get_node("Wound")
		var lens=c.game.local_player.camera
		if mark.is_visible_in_tree() and lens.is_position_in_frustum(mark.global_position):
			var at=lens.unproject_position(mark.global_position)
			turn.focus=at
			turn.radius=at.distance_to(lens.unproject_position(mark.global_position+lens.global_basis.x*.057))
	if turn.needs_helper and not turn.waiting:
		data.status="blocked"; data.tip="稳住手臂，等队友包扎"; return
	if turn.waiting: data.status="waiting"
	elif data.status=="waiting": data.status="paused" # disconnected operator
	if not turn.near and not turn.waiting:
		data.status="blocked"; data.tip="再靠近一点" if c.game.players.has(int(c.public.five_day.injury.get("actor",0))) else "等伤者回来"

# A glance down is independent of compass direction. Direct room props
# still win until a self-wrap has actually begun. Never acquire a teammate
# through this fallback or bypass the host's assignment and supply gates.
func looking_down(p) -> bool:
	var f=c.public.five_day
	if not f.done.has("kit") or f.done.has("dress") or int(f.injury.get("actor",0))!=p.peer_id: return false
	if p.dev_third_person or p.inventory.equipped!="none" or not Physical.live(p): return false
	return p.camera.global_basis.z.y>.69 and not has_helper(p.peer_id) and is_instance_valid(patient) and c.Reach.accessible(p,patient)

func at_wrist(p) -> bool:
	# The old waist-level station is still valid, including for self care.
	# Also accept the actual moving sleeve, without extending reach through walls.
	var f=c.public.five_day
	if not f.get("done",{}).has("kit") or f.done.has("comfort"): return false
	if f.done.has("dress") and not comfort_ready(c.public): return false
	var hurt=c.game.players.get(int(f.injury.get("actor",0)))
	if hurt==p: return w.local_hold=="dress" and w.holding_task() and looking_down(p)
	if not Physical.live(hurt) or not is_instance_valid(patient): return false
	var arm=w.wound_visuals.forearm
	if not is_instance_valid(arm) or not arm.is_visible_in_tree() or not c.Reach.accessible(p,patient): return false
	var eye=p.camera.global_position; var facing=-p.camera.global_basis.z
	var delta=arm.global_position-eye; var along=facing.dot(delta)
	if along<=0. or (delta-facing*along).length()>.20: return false
	var q=PhysicsRayQueryParameters3D.create(eye,arm.global_position,9)
	q.exclude=[p.get_rid(),hurt.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func next_step() -> Dictionary:
	var f=c.public.five_day; var s=f.world.get("medical_care",{})
	if f.event!="D5-07" or not s.has("supplies"): return {}
	var p=c.game.local_player; var layout=s.supplies
	var carrying=supplies.carried(Identity.token(c,p.peer_id),layout)
	if carrying=="dirty_canvas": return {"key":"five_care_dirty","title":"把帆布扔进红筐"}
	if not s.dirty_separated: return preparation_step(f,layout,carrying)
	if carrying!="" and not (carrying=="water" and comfort_ready(c.public)):
		return {"key":BENCH,"title":"把用品放到绿灯下的急救台"}
	if s.lamp_fixed and float(s.light_seconds)<=0: return {"key":BENCH,"title":"到急救台给手电换电池"}
	if not f.done.has("light") or (not s.lamp_fixed and not s.consumed and c.game.players.size()==1):
		return {"key":BENCH,"title":"在急救台固定手电"}
	if not s.consumed:
		var stock=Supplies.pickup(layout)
		if not stock.is_empty(): return stock
		for item in ["medical_kit","dressing"]:
			if layout[item].mode=="held": return {"key":"","title":"等同伴放下"+Supplies.NAMES[item]}
		if not s.opened: return {"key":BENCH,"title":"在急救台拆开医疗包"}
		if not c.game.players.has(int(f.injury.get("actor",0))): return {"key":"","title":"等伤者回来"}
		var turn=dressing_turn()
		if turn.needs_helper: return {"key":"","title":"稳住手臂，等队友包扎" if not turn.waiting else turn.who+"正在帮你包扎"}
		if turn.waiting: return {"key":"","title":"保持手臂不动" if turn.patient else turn.who+"在照看伤者"}
		if turn.patient: return {"key":"","title":"低头看自己的右前臂，按住 E "+("继续包扎" if turn.offered else "包扎")}
		if turn.offered: return {"key":"five_patient","title":"等同伴接手，或继续包扎" if turn.mine else "接过绷带，继续包扎"}
		return {"key":"five_patient","title":"靠近队友，对准右前臂按住 E 包扎"}
	if not f.done.has("record"):
		var job=record_turn()
		if job.value=="wait": return {"key":"","title":job.title}
		return {"key":BENCH,"title":"从急救台拿起图示卡" if job.value=="card" else "对准急救台，按住 E "+job.title}
	if not f.branches.has("power_priority"): return {"key":BENCH,"title":"在急救台选择照明或监控"}
	if not s.comfort:
		var mine=int(f.injury.get("actor",0))==p.peer_id
		if not s.get("comfort_support",{}).is_empty(): return {"key":"","title":"坐稳，缓一口气" if mine else "扶稳伤者，等他缓过来"}
		if bottle_in_hand(): return {"key":"five_patient","title":"低头喝水" if mine else "把水递给伤者"}
		if not mine and rest.at_pad(c.game.players.get(int(f.injury.get("actor",0)))): return {"key":"five_patient","title":"扶伤者坐稳"}
		var step="到内门旁的蓝垫坐稳" if mine else "陪伤者到内门旁的蓝垫坐稳"
		if Supplies.water_count(c.public)>0: step+="，或喝水" if mine else "，或递水"
		return {"key":"bath","title":step}
	if s.lamp_fixed and float(s.light_seconds)>0: return rest.watch_goal(s.get("rotation",{}))
	return {"key":BENCH,"title":"在急救台固定手电"}

func bottle_in_hand() -> bool:
	var p=c.game.local_player
	return p.inventory.equipped=="care_water" and int(Physical.owned(c.public,p.peer_id).get("care_water",0))>0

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
		var self_care=int(f.injury.get("actor",0))==c.game.local_player.peer_id
		var sit="靠墙坐稳" if self_care else "扶伤者坐稳"
		if not s.get("comfort_support",{}).is_empty(): return "[ 空格 ] 起身" if self_care else ""
		if bottle_in_hand(): return "[ E ] 喝水" if self_care else "[ E ] 递水"
		if is_instance_valid(rest.pad) and not rest.at_pad(c.game.players.get(int(f.injury.get("actor",0)))):
			return "靠近内门旁的蓝垫" if self_care else "等伤者到蓝垫旁"
		return "[ E ] "+sit
	return ""
func supports_panel(key: String) -> bool:
	return c!=null and c.public.get("five_day",{}).get("event","")=="D5-07" and c.Layout.base_key(key) in DETAILS+[BENCH,"five_patient","bath"]
func panel(key: String) -> bool:
	if not supports_panel(key): return false
	if not c.actions.gathering:
		preload("res://scripts/campaign/care_face.gd").new().open(self,c.Layout.base_key(key))
	return true

func visuals():
	if not is_instance_valid(lamp): return
	var support=c.public.five_day.world.get("medical_care",{}).get("comfort_support",{})
	if c.public.five_day.event=="D5-07" and not support.is_empty():
		var hurt=c.game.players.get(int(support.patient)); var helper=c.game.players.get(int(support.helper))
		if is_instance_valid(helper) and helper!=hurt and not c.public.five_day.world.get("medical_care",{}).get("comfort",false): helper.avatar.play_action("offer",POSITION_SECONDS+1.2)
	rest.visuals()
	speech.visuals()
	var f=c.public.five_day; var s=f.world.get("medical_care",{}); var active=f.event=="D5-07"
	c.targets[BENCH].collision_layer=4 if active else 0
	patient.collision_layer=4 if active and ((f.done.has("kit") and not f.done.has("dress")) or comfort_ready(c.public)) else 0
	for key in models:
		if key in ["card","blanket"]: continue
		if key!="medical_kit" or active: models[key].visible=active
	if active:
		w.clinic.medical_card.place("care",w.root,clipboard)
		models.card.rotation.y=PI*.5
		w.clinic.medical_card.update_record(s.get("record",{}))
		models.card.visible=not f.done.has("record") and f.world.get("reserve",{}).get("gear",{}).get("medical_card",false)
	elif w.clinic.medical_card.owner=="care": models.card.hide()
	models.flashlight.visible=active and s.get("lamp_fixed",false)
	spill.visible=active and s.get("lamp_fixed",false) and float(s.get("light_seconds",0))>0
	spill.light_energy=.56 if s.get("priority","")=="light" else .105
	if models.flashlight.visible:
		preload("res://scripts/campaign/inspection_light.gd").indicate(models.flashlight,spill.visible,float(s.get("light_seconds",0)))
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
	supplies.visuals()
	fittings.sync(self,f,s)
	for id in c.game.players:
		if int(id)!=int(f.injury.get("actor",0)): continue
		var p=c.game.players[id]
		var offset:=Vector3(.18,.85,0)
		if p.local and f.done.has("kit") and not f.done.has("dress"):
			var forward: Vector3=-p.camera.global_basis.z
			offset=Vector3.UP*.85+forward.slide(Vector3.UP).normalized()*.16
		patient.global_position=p.global_position+offset
		patient.set_meta("approach",w.root.to_local(p.global_position if p.local else p.global_position+Vector3(.65,0,0)))
func restore():
	position_work={}
	if is_instance_valid(fittings): fittings.restore()
	rest.restore(); speech.restore(); supplies.restore(); handheld_seconds=0; spill=null; lamp=null; patient=null; fittings=null; models={}; lamp_audio_previous={}; lamp_support=AABB()
static func valid(s: Variant) -> bool:
	if s is Dictionary and s.has("recorder"):
		var id=s.recorder
		if not (id is int or id is float) or not is_finite(float(id)) or id<0 or id>2147483647 or id!=floor(id): return false
	if s is Dictionary and s.has("bleed_in"):
		var left=s.bleed_in
		if not (left is int or left is float) or not is_finite(float(left)) or left<0. or left>BLEED_GRACE: return false
	if s is Dictionary and s.has("water_owner"):
		var token=s.water_owner
		if not token is String or token.length()!=64 or not s.get("water_reserved",false) or s.get("water_spent",false): return false
		for offset in token.length():
			if token[offset] not in "0123456789abcdef": return false
	if s is Dictionary and s.has("mounted_flashlight"):
		var mounted=s.mounted_flashlight
		if not mounted is Dictionary or mounted.size()!=2 or not mounted.get("token") is String or not valid_mount_token(mounted.token) or not mounted.get("mounted") is bool: return false
		if mounted.mounted!=s.get("lamp_fixed",false) or s.get("light_method","")!="fixed": return false
	if s is Dictionary and s.has("returned_cells"):
		var charges=s.returned_cells
		if not charges is Dictionary or charges.size()>64: return false
		for token in charges:
			if not token is String or not valid_mount_token(token) or token==s.get("mounted_flashlight",{}).get("token",""): return false
			var seconds=charges[token]
			if not (seconds is int or seconds is float) or not is_finite(float(seconds)) or seconds<0 or seconds>100000: return false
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
