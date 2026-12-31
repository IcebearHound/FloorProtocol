extends RefCounted
## Every resident starts with pliers. Only the repair itself is shared.
const Physical=preload("res://scripts/campaign/physical_items.gd")
const WORKER="five_repair_worker"
const CABINET="cabinet_housea_side"
const Pace=preload("res://scripts/dialogue/dialogue_pace.gd")
const SECONDS=41.0
# The save clock runs from 0 to 41. Keep the original cue IDs so a save
# halfway through the old conversation resumes without repeating a clue.
const TAKE_SECONDS=15.0
const FINISHED_CUE=9
const REQUEST="扣子断了，卡不住了。换个头就行。钳子递我一下。"
const WORK_LINES={
	2:[1.0,false,"楼下那位阿姨说，昨晚有人来抄表。她没敢开门。"],
	3:[5.8,true,"你看清那人了吗？"],
	4:[9.1,false,"我赶下去时，楼道已经空了。"],
	8:[12.5,false,"接头卡好了。"]
}
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
const Bench=preload("res://scripts/campaign/service_router.gd")
const Hands=preload("res://scripts/campaign/service_hands.gd")
var bench
var hands
var was_repairing=false
var visual
var shelf_light: OmniLight3D
var source=Vector3.ZERO
var work_played=false

func setup(world,at: Vector3):
	_world=weakref(world); source=at
	w.anchor(WORKER,"周师傅",at+Vector3(0,.5,.6),at+Vector3(0,0,1))
	w.c.targets[WORKER].get_child(0).shape.size=Vector3(.41,.62,.39)
	shelf_light=OmniLight3D.new(); shelf_light.name="RouterShelfLight"
	shelf_light.light_color=Color("ffe6bf"); shelf_light.light_energy=.014
	shelf_light.omni_range=.37; shelf_light.omni_attenuation=1.6
	w.root.add_child(shelf_light); shelf_light.position=source+Vector3(.10,.112,0)
	bench=Bench.new()
	bench.build(w.c.wardrobe.cabinets.rig(CABINET),w.root.to_global(source))
	visual=bench.tool
	initialize(); visuals()

func initialize():
	if w==null or not w.c.game.authority: return
	var f=w.c.model.data.five_day
	if not f.has("world"): f.world={"actors":{},"cargo":{},"serial":0}
	if not f.world.has("repair_tool"):
		f.world.repair_tool={"mode":"finished" if f.done.has("pliers") or f.event!="D1-01" else "packed","holder":0,"token":"","elapsed":0.0,"operator":0,"operator_token":"","requested":false}
	recover(w.c.model.data)
	f.holds.erase("pliers")
	var s=f.world.repair_tool
	if not s.has("work_line"): s.work_line=FINISHED_CUE if s.mode=="finished" else 0

func state() -> Dictionary: return w.c.model.data.five_day.world.get("repair_tool",{})
static func recover(view: Dictionary):
	# Old saves may still have a shelf item or one carrier. Leave the
	# operator and clock of any repair already in progress intact.
	var s=view.get("five_day",{}).get("world",{}).get("repair_tool",{})
	if s.get("mode","") in ["cabinet","held"]:
		s.mode="packed"; s.holder=0; s.token=""

func handoff(id: int):
	var c=w.c; var s=state(); var p=c.game.players.get(id)
	var f=c.model.data.five_day
	if f.event!="D1-01" or not f.done.has("admit") or s.get("mode","")!="packed": return
	var actor=w.actors.get("repair")
	if not c.member_tokens.has(id) or not Physical.live(p) or not is_instance_valid(actor): return
	if not Physical.held(c,id,"repair_pliers") or not Physical.aimed(p,c.targets[WORKER],2.5):
		c.send_message(id,"对准周师傅，再按 E 递交。" if p.inventory.equipped=="repair_pliers" else "对准周师傅按 E 拿出电线钳。","activity"); return
	var rig=c.wardrobe.cabinets.rig(CABINET)
	if not is_instance_valid(rig) or rig.opening<.92: c.send_message(id,"打开弱电柜，留出接头维修的位置。","activity"); return
	if c.model.data.five_day.world.actors.get("repair",{}).get("phase","")!="repairing" or not c.Reach.accessible(p,c.targets[WORKER],2.2): return
	s.mode="repairing"; s.holder=0; s.token=""; s.elapsed=0.0; s.work_line=0; s.operator=id; s.operator_token=c.member_tokens.get(id,"")
	p.inventory.equipped="none"
	Physical.reconcile(c,id)
	var toward=c.targets.five_router.global_position-actor.global_position
	actor.rotation.y=atan2(toward.x,toward.z)
	actor.play_action("tool",3.0); work_played=true; w.commit()

func work_dialogue(s: Dictionary,actor):
	var c=w.c; var index=int(s.get("work_line",0))
	while index<FINISHED_CUE and not WORK_LINES.has(index): index+=1
	if index>=FINISHED_CUE or float(s.elapsed)*TAKE_SECONDS/SECONDS<float(WORK_LINES[index][0]): return
	var line=WORK_LINES[index]; s.work_line=index+1
	var id=int(s.operator); var player=c.game.players.get(id)
	if line[1]:
		# The voice belongs to the person who actually handed over this tool.
		# A disconnected or distant teammate is never made to speak from here.
		if s.operator_token!=c.member_tokens.get(id,"!") or not is_instance_valid(player) or player.downed or player.global_position.distance_to(actor.global_position)>4.5: return
		c.model.record_dialogue("你",str(line[2]),id,WORKER,"player",str(id))
	else:
		c.model.record_dialogue("周师傅",str(line[2]),0,WORKER,"actor","repair")
		if index!=8: actor.play_action("tool",3.0)
		else: c.game.sound.spatial("switch",c.targets.five_router.global_position,-28)
	w.commit()

func guard(task: String) -> String:
	if task!="pliers": return ""
	if w==null: return "请到弱电柜旁找周师傅。"
	var s=state()
	return "" if s.get("mode","")=="repairing" and float(s.get("elapsed",0))>=SECONDS else "把背包里的电线钳递给周师傅，等他换好网线接头。"

func effect(task: String):
	if task=="pliers":
		state().mode="finished"
		Physical.reconcile(w.c)

func tick(delta: float):
	if w==null: return
	initialize(); var c=w.c; var s=state()
	if c.model.data.five_day.event!="D1-01": return
	if not s.get("requested",false) and c.model.data.five_day.world.actors.get("repair",{}).get("phase","")=="repairing" and not c.game.players.is_empty():
		s.requested=true
		c.model.record_dialogue("周师傅",REQUEST,0,WORKER,"actor","repair")
		w.commit()
	if s.mode!="repairing": return
	var rig=c.wardrobe.cabinets.rig(CABINET)
	if not is_instance_valid(rig) or rig.opening<.92: work_played=false; return
	var actor=w.actors.get("repair")
	if not is_instance_valid(actor): return
	if not work_played:
		actor.play_action("tool",3.0); work_played=true
	# Keep the saved 0..41 work clock compatible; only wall-clock tempo changes.
	s.elapsed=minf(SECONDS,float(s.elapsed)+clampf(delta,0,.25)*Pace.SPEECH_RATE*SECONDS/TAKE_SECONDS)
	work_dialogue(s,actor)
	if s.elapsed<SECONDS: return
	var id=int(s.operator)
	if s.operator_token!=c.member_tokens.get(id,"!") or not c.game.players.has(id): id=int(c.game.players.keys()[0]) if not c.game.players.is_empty() else 0
	if id>0: w.finish_task("D1-01","pliers",{"id":id,"online":c.game.players.keys(),"station":"repairer","token":c.member_tokens.get(id,"")})

func hint(key: String) -> String:
	if w==null: return ""
	if w.c.public.five_day.event!="D1-01": return ""
	if key==WORKER and w.c.public.five_day.world.get("repair_tool",{}).get("mode","")=="packed":
		if not Physical.loose(w.c.public,w.c.game.local_player.peer_id,"repair_pliers").is_empty():
			return "电线钳在地上 · 按 E 捡回自己的那把"
		return "[ E ] 递给周师傅" if w.c.game.local_player.inventory.equipped=="repair_pliers" else "[ E ] 拿出电线钳"
	return ""

func visuals():
	if not is_instance_valid(visual): return
	var c=w.c; var f=c.public.get("five_day",{}); var world=f.get("world",{}); var s=world.get("repair_tool",{})
	var active=f.get("event","")=="D1-01"; var rig=c.wardrobe.cabinets.rig(CABINET)
	shelf_light.visible=active and is_instance_valid(rig) and rig.opening>.2
	var mode=s.get("mode","packed")
	var ready=active and world.get("actors",{}).get("repair",{}).get("phase","")=="repairing"
	var repairing=active and mode=="repairing"
	var waiting=ready and mode=="packed" and is_instance_valid(rig) and rig.opening>.92
	var online=f.get("branches",{}).get("network_repaired",false)
	var elapsed=float(s.get("elapsed",0))*TAKE_SECONDS/SECONDS
	# The service rig only draws the moving prop during Zhou's work. No
	# pickup, static model or invisible collision stays in the cabinet.
	visual.visible=repairing and elapsed<Hands.RETURN_AT
	var actor=w.actors.get("repair")
	var person=c.game.players.get(int(s.get("operator",0))) if repairing else null
	if is_instance_valid(actor):
		# Centre the interaction on his torso. The animated right hand crosses
		# the cabinet ray; it is not a second button over the empty shelf.
		c.targets[WORKER].global_position=actor.global_position+Vector3.UP*1.25
		if waiting:
			var nearest=3.15
			for resident in c.game.players.values():
				if not Physical.live(resident) or resident.inventory.equipped!="repair_pliers": continue
				var distance=actor.global_position.distance_to(resident.global_position)
				if distance<nearest: nearest=distance; person=resident
		if ready and (is_instance_valid(person) or repairing) and "avatar" in actor and is_instance_valid(actor.avatar) and is_instance_valid(actor.avatar.skeleton):
			if not is_instance_valid(hands):
				hands=Hands.new()
				hands.attach(actor.avatar,bench)
	if is_instance_valid(hands):
		var eye=person.global_position+Vector3.UP*1.56 if is_instance_valid(person) else Vector3.INF
		hands.update(waiting and eye.is_finite(),ready and repairing,elapsed,eye)
		# Only cross the two rigs on a live handoff. A restored clock or
		# another resident's camera starts directly on the worker's tool.
		if repairing and not was_repairing and elapsed<Hands.CATCH_AT and is_instance_valid(person):
			if person.local and hands.ready_to_work: person.arm_motion.pass_pliers(hands)
			if person.inventory.equipped=="none": person.held_item.release("repair_pliers")
	var seat=online or (repairing and elapsed>=Hands.CONNECT_AT)
	if not repairing and (was_repairing or online!=bench.online): bench.shelve(online)
	was_repairing=repairing
	bench.signal_state(online,seat,elapsed)
	c.targets[WORKER].collision_layer=4 if waiting and is_instance_valid(actor) else 0

func restore():
	if is_instance_valid(hands): hands.release(); hands.queue_free()
	if is_instance_valid(bench): bench.queue_free()
	hands=null; bench=null; visual=null; shelf_light=null; work_played=false; was_repairing=false; _world=null

static func valid(s) -> bool:
	if not s is Dictionary or s.get("mode","") not in ["packed","cabinet","held","repairing","finished"]: return false
	if not s.get("holder") is float and not s.get("holder") is int: return false
	if int(s.holder)<0 or (s.mode=="held")!=(int(s.holder)>0): return false
	if not s.get("elapsed") is float and not s.get("elapsed") is int: return false
	if not is_finite(float(s.elapsed)) or float(s.elapsed)<0 or float(s.elapsed)>SECONDS: return false
	for key in ["token","operator_token"]:
		if not s.get(key) is String or str(s[key]).length() not in [0,64]: return false
	if s.has("work_line"):
		var line=s.work_line
		if not (line is int or line is float) or not is_finite(float(line)) or line!=floor(float(line)) or line<0 or line>FINISHED_CUE: return false
	return (s.get("operator") is int or s.get("operator") is float) and int(s.operator)>=0 and s.get("requested",false) is bool
