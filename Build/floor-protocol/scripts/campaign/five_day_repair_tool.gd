extends RefCounted
## One cabinet tool; custody is independent of purchasable inventory.
const TOOL="five_repair_pliers"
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
	w.anchor(TOOL,"钳子",at,w.c.wardrobe.cabinets.rig(CABINET).exit_position()-w.c.ORIGIN)
	w.c.targets[TOOL].set_meta("cabinet_proxy",CABINET)
	var shape=w.c.targets[TOOL].get_child(0); shape.shape.size=Vector3(.22,.12,.20)
	w.anchor(WORKER,"周师傅",at+Vector3(0,.5,.6),at+Vector3(0,0,1))
	w.c.targets[WORKER].get_child(0).shape.size=Vector3(.41,.62,.39)
	# Warm bounce under the router shelf. The lamp belongs to the cabinet,
	# not the tool: the newly empty shelf stays legible after the pickup.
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
		f.world.repair_tool={"mode":"finished" if f.done.has("pliers") or f.event!="D1-01" else "cabinet","holder":0,"token":"","elapsed":0.0,"operator":0,"operator_token":"","requested":false}
	# Old interpolation progress cannot substitute for actual tool custody.
	f.holds.erase("pliers")
	var s=f.world.repair_tool
	if not s.has("work_line"): s.work_line=FINISHED_CUE if s.mode=="finished" else 0

func state() -> Dictionary: return w.c.model.data.five_day.world.get("repair_tool",{})
static func carrying(view: Dictionary,id: int) -> bool:
	var s=view.get("five_day",{}).get("world",{}).get("repair_tool",{})
	return s.get("mode","")=="held" and int(s.get("holder",0))==id
static func recover(view: Dictionary):
	var s=view.get("five_day",{}).get("world",{}).get("repair_tool",{})
	if s.get("mode","")=="held": s.mode="cabinet"; s.holder=0; s.token=""

func pickup(id: int):
	initialize(); var c=w.c; var s=state(); var p=c.game.players.get(id)
	if c.model.data.five_day.event!="D1-01" or not c.model.data.five_day.done.has("admit") or s.mode!="cabinet": return
	var rig=c.wardrobe.cabinets.rig(CABINET)
	if not is_instance_valid(rig) or rig.opening<.92 or not is_instance_valid(p) or p.downed or p.hidden or p.traversing: return
	if p.carrying_cargo() or not preload("res://scripts/campaign/physical_items.gd").aimed(p,c.targets[TOOL],2.2): return
	s.mode="held"; s.holder=id; s.token=c.member_tokens.get(id,"")
	w.commit()

func release(id: int,view: Dictionary={}) -> bool:
	if view.is_empty():
		if w==null: return false
		view=w.c.model.data
	if not carrying(view,id): return false
	var s=view.five_day.world.repair_tool; s.mode="cabinet"; s.holder=0; s.token=""
	return true

func handoff(id: int):
	var c=w.c; var s=state(); var p=c.game.players.get(id)
	if not carrying(c.model.data,id) or s.token!=c.member_tokens.get(id,"!"): c.send_message(id,"从弱电柜里拿起钳子，再递给周师傅。","activity"); return
	if not preload("res://scripts/campaign/physical_items.gd").held(c,id,"repair_pliers") or not preload("res://scripts/campaign/physical_items.gd").aimed(p,c.targets[WORKER],2.5):
		c.send_message(id,"对准周师傅，再按 E 递交。" if p.inventory.equipped=="repair_pliers" else "对准周师傅按 E 拿出电线钳。","activity"); return
	var actor=w.actors.get("repair")
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing or not is_instance_valid(actor): return
	var rig=c.wardrobe.cabinets.rig(CABINET)
	if not is_instance_valid(rig) or rig.opening<.92: c.send_message(id,"打开弱电柜，留出接头维修的位置。","activity"); return
	if c.model.data.five_day.world.actors.get("repair",{}).get("phase","")!="repairing" or not c.Reach.accessible(p,c.targets[WORKER],2.2): return
	s.mode="repairing"; s.holder=0; s.token=""; s.elapsed=0.0; s.work_line=0; s.operator=id; s.operator_token=c.member_tokens.get(id,"")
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
	if w==null: return "请到原弱电柜旁取钳子。"
	var s=state()
	return "" if s.get("mode","")=="repairing" and float(s.get("elapsed",0))>=SECONDS else "把柜内钳子递给周师傅，等他换好网线接头。"

func effect(task: String):
	if task=="pliers": state().mode="finished"

func tick(delta: float):
	if w==null: return
	initialize(); var c=w.c; var s=state()
	if c.model.data.five_day.event!="D1-01": return
	if not s.get("requested",false) and c.model.data.five_day.world.actors.get("repair",{}).get("phase","")=="repairing" and not c.game.players.is_empty():
		s.requested=true
		c.model.record_dialogue("周师傅",REQUEST,0,WORKER,"actor","repair")
		w.commit()
	if s.mode=="held":
		var p=c.game.players.get(int(s.holder))
		if not is_instance_valid(p) or p.downed or p.hidden or p.traversing or s.token!=c.member_tokens.get(int(s.holder),"!"): release(int(s.holder)); w.commit()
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
	if key==TOOL: return "[ E ] 取电线钳"
	if key==WORKER and carrying(w.c.public,w.c.game.multiplayer.get_unique_id()):
		return "[ E ] 递给周师傅" if w.c.game.local_player.inventory.equipped=="repair_pliers" else "[ E ] 拿出电线钳"
	return ""

func visuals():
	if not is_instance_valid(visual): return
	var c=w.c; var f=c.public.get("five_day",{}); var world=f.get("world",{}); var s=world.get("repair_tool",{})
	var active=f.get("event","")=="D1-01"; var rig=c.wardrobe.cabinets.rig(CABINET)
	shelf_light.visible=active and is_instance_valid(rig) and rig.opening>.2
	var mode=s.get("mode","cabinet")
	var ready=active and world.get("actors",{}).get("repair",{}).get("phase","")=="repairing"
	var repairing=active and mode=="repairing"
	var held=active and mode=="held"
	var online=f.get("branches",{}).get("network_repaired",false)
	visual.visible=(active and not held) or (online and mode=="finished")
	var actor=w.actors.get("repair")
	if is_instance_valid(actor):
		# Centre the interaction on his torso. The animated right hand crosses
		# the cabinet ray; it is not a second button over the empty shelf.
		c.targets[WORKER].global_position=actor.global_position+Vector3.UP*1.25
		if ready and (held or repairing) and "avatar" in actor and is_instance_valid(actor.avatar) and is_instance_valid(actor.avatar.skeleton):
			if not is_instance_valid(hands):
				hands=Hands.new()
				hands.attach(actor.avatar,bench)
	var elapsed=float(s.get("elapsed",0))*TAKE_SECONDS/SECONDS
	if is_instance_valid(hands):
		var eye=Vector3.INF
		if held or repairing:
			var person=c.game.players.get(int(s.get("holder" if held else "operator",0)))
			if is_instance_valid(person): eye=person.global_position+Vector3.UP*1.56
		var near=held and eye.is_finite() and is_instance_valid(actor) and actor.global_position.distance_to(eye)<3.15
		hands.update(ready and near,ready and repairing,elapsed,eye)
	var seat=online or (repairing and elapsed>=Hands.CONNECT_AT)
	if not repairing and (was_repairing or online!=bench.online): bench.shelve(online)
	was_repairing=repairing
	bench.signal_state(online,seat,elapsed)
	c.targets[TOOL].collision_layer=4 if active and f.done.has("admit") and s.get("mode","cabinet")=="cabinet" and is_instance_valid(rig) and rig.opening>.92 else 0
	c.targets[WORKER].collision_layer=4 if active and s.get("mode","")=="held" and is_instance_valid(actor) and world.get("actors",{}).get("repair",{}).get("phase","")=="repairing" else 0

func restore():
	if is_instance_valid(hands): hands.release(); hands.queue_free()
	if is_instance_valid(bench): bench.queue_free()
	hands=null; bench=null; visual=null; shelf_light=null; work_played=false; was_repairing=false; _world=null

static func valid(s) -> bool:
	if not s is Dictionary or s.get("mode","") not in ["cabinet","held","repairing","finished"]: return false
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
