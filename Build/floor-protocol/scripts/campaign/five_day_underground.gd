extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
## Existing house access and sewer branch; separate physical gates own their state.
const CABINET="cabinet_housea_tools"
const Ironwork=preload("res://scripts/campaign/drain_ironwork.gd")
const SHAFT="A02_Bathroom"
const DESCENT="access_"+SHAFT+"_down"
const FLOOR=-10.07639
const BINDINGS={"blue_folder":CABINET,"bypass_indicator":"five_bypass_indicator","hatch":"five_hatch"}
# Keep both faces of the metro guides in the straight bore. At -31.2
# the near guide and the moving edges projected into the branch mouth.
const GATES={"metro":-31.6,"municipal":-24.0}
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var props: Node3D
var gates={}
var gate_labels={}
var fittings: Node3D
var archive: Node3D
var cover: Node3D
var iron: Ironwork
var lock_anchors=[]
var lock_fittings: Array[Node3D]=[]
var focus_sessions={}
var page_open=false
var next_pulse=0.0
var original_access_layer=4
var descent_layers={}
var well=preload("res://scripts/campaign/five_day_well_geometry.gd").new()
var repair=preload("res://scripts/campaign/five_day_well_repair.gd").new()
var aid=preload("res://scripts/campaign/five_day_well_aid.gd").new()
var tools_line=preload("res://scripts/campaign/five_day_well_tools.gd").new()
var brace=preload("res://scripts/campaign/five_day_hatch_brace.gd").new()

func setup_base(world):
	_world=weakref(world); c=w.c
	props=Node3D.new(); props.name="FiveDayUnderground"; w.root.add_child(props)
	var cabinet=c.wardrobe.cabinets.rig(CABINET)
	# This original small cabinet owns a real story document, rather than
	# ordinary player storage. Restore its physical interaction after policy.
	cabinet.set_meta("story_archive",true)
	if cabinet.has_meta("interaction_policy"): cabinet.remove_meta("interaction_policy")
	preload("res://scripts/campaign/cabinet_policy.gd").apply(cabinet)
	cabinet.set_meta("selected_drawer",0)
	c.wardrobe.cabinets.invalidate()
	archive=w.Assets.instantiate("blue_folder"); props.add_child(archive)
	archive.global_transform=cabinet.global_transform*Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3(.021,.214,-.025))
	archive.reparent(cabinet.drawers[0].node,true)
	var entry=c.map.get_node("Entrances/"+SHAFT); cover=c.map.get_node(entry.get_meta("cover_path"))
	original_access_layer=c.targets[DESCENT].collision_layer
	# Only the bathroom can reopen. Disable interaction areas, never the
	# solid covers, map markers or return ladders. Keep the exact map nodes.
	for key in c.targets:
		if not key.begins_with("access_") or not key.ends_with("_down"): continue
		var area=c.targets[key]
		descent_layers[area]=area.collision_layer
		area.collision_layer=0
	var at=entry.get_meta("shaft_center")
	w.anchor("five_hatch","一楼卫生间 · 原木活地板门",at+Vector3(-.30,.15,.32),entry.get_meta("surface_position"))
	w.anchor("five_bypass_indicator","车站铁门指示窗",Space.point(c,"A02",Vector3(-10.97,1.82,-29.2)),Space.point(c,"A02",Vector3(-11.7,.57,-29.2)))
	setup_hatch_fittings(entry)
	iron=Ironwork.new()
	iron.fit(c.map,entry,cover)
	fittings=preload("res://scripts/campaign/survey_fittings.gd").new()
	props.add_child(fittings); fittings.build(self,cabinet)
	for key in GATES: build_gate(key,(-34.0 if key=="metro" else -20.0) if Space.active(c) else float(GATES[key]))

func setup_hatch_fittings(entry: Node3D):
	var at: Vector3=entry.get_meta("shaft_center")
	# Keep the original three inspection volumes; attach only the metal
	# housings to the wooden leaf so opening the lid also opens its fittings.
	var plank: MeshInstance3D=cover.get_node("WoodenPanelThickness")
	var leaf_top=(plank.transform*plank.mesh.get_aabb()).end.y
	# The authored close clip ends at zero rotation. Use that rest frame
	# even if the hinge is currently animated or a warm scene is reused.
	var closed_frame: Transform3D=cover.get_parent().global_transform*Transform3D(Basis.from_scale(cover.scale),cover.position)
	for i in 3:
		var point=at+Vector3([-.43,-.43,.35][i],.08,[-.37,.37,0.0][i])
		var key="five_hatch_lock_"+str(i); lock_anchors.append(key)
		w.anchor(key,["活地板固定点一","活地板固定点二","活地板旧锁座 · 腐蚀"][i],point,entry.get_meta("surface_position"))
		var fitting=w.Assets.instantiate("hatch_lock_corroded" if i==2 else "hatch_lock")
		fitting.name="HatchFitting"+str(i)
		var on_leaf: Vector3=closed_frame.affine_inverse()*c.map.to_global(point)
		on_leaf.y=leaf_top+.007
		cover.add_child(fitting)
		fitting.transform=Transform3D(Basis(Vector3.RIGHT,-PI/2),on_leaf)
		lock_fittings.append(fitting)

func setup_tail_steps() -> Array:
	return [repair.setup.bind(w),aid.setup.bind(w),tools_line.setup.bind(w),brace.setup.bind(w)]

func setup(world):
	setup_base(world)
	well.setup(w)
	for step in setup_tail_steps(): step.call()

func setup_async(world,loading,ticket: int) -> bool:
	setup_base(world)
	await c.get_tree().process_frame
	if ticket!=loading.generation: return false
	well.setup(w)
	for step in setup_tail_steps():
		await c.get_tree().process_frame
		if ticket!=loading.generation: return false
		step.call()
	return ticket==loading.generation

func build_gate(key: String,z: float):
	var body=AnimatableBody3D.new(); body.name="MetroSupplyGate" if key=="metro" else "MunicipalIsolationGate"; body.sync_to_physics=false; body.collision_layer=1; body.collision_mask=2; props.add_child(body)
	var library=preload("res://scripts/asset_library.gd").new()
	var width=3.2 if Space.active(c) else 6.8
	var height=2.85 if Space.active(c) else 4.5
	var x=-9.0 if Space.active(c) else 0.0
	for i in 4:
		var piece=w.Assets.instantiate("isolation_grid"); body.add_child(piece); var bounds=library.bounds(piece)
		piece.scale=Vector3(width/4/bounds.size.x,height/bounds.size.y,.14/bounds.size.z)
		piece.position=Vector3(-width/2+i*width/4,0,0)-bounds.position*piece.scale
	var collision=CollisionShape3D.new(); collision.shape=BoxShape3D.new(); body.add_child(collision)
	collision.shape.size=Vector3(width,height,.16 if Space.active(c) else .266)
	collision.position=Vector3(0,height/2,0. if Space.active(c) else .07)
	body.position=Vector3(x,-10.0 if Space.active(c) else FLOOR+.02,z); gates[key]=body
	const Fittings=preload("res://scripts/campaign/line_fittings.gd")
	Fittings.crossing(body,width,height,key=="metro")
	if not Space.active(c): Fittings.lift_pocket(props,body.position,key=="metro")
	var lintel=body.position+Vector3.UP*(2.59 if Space.active(c) else 3.42)
	gate_labels[key]=preload("res://scripts/campaign/scene_wayfinding.gd").passage(props,lintel,width,key=="metro")
	for side in [-1,1]:
		var name="five_gate_"+key+("_near" if side==1 else "_far")
		w.anchor(name,"通往车站的铁门" if key=="metro" else "排水道铁栅栏",Vector3(x-.8,-8.9 if Space.active(c) else FLOOR+2.0,z+side*.25),Vector3(x-.8,-10.0 if Space.active(c) else -9.305532,z+side*1.1))

func initialize():
	var f=c.model.data.five_day
	aid.c=c; aid._world=weakref(w); aid.initialize()
	tools_line.c=c; tools_line._world=weakref(w); tools_line.initialize()
	brace.c=c; brace._world=weakref(w); brace.initialize()
	if not f.world.has("underground"):
		f.world["underground"]={"metro_power":false,"metro_latched":false,"gates":{"metro":.15,"municipal":1.0},"locks":[],"route_read":{}}
	repair.c=c; repair.initialize()
	if f.event=="D5-02" and not f.world.underground.get("notice_sent",false):
		f.world.underground["notice_sent"]=true
		# Keep the activity hint for handoffs without the original SMS.
		# Never file the same directions a second time on a normal crossing.
		if not f.done.has("folder") and not f.get("messages",[]).any(func(msg): return msg.get("message_id","")=="D5-02/community_blue_folder"):
			c.model.record_activity("社区值守 · 最后确认消息","地下检修道通地铁站。\n旧图纸在一楼车库红柜的下层抽屉。\n先核对路线，等接应通知再去车站。",0)

func state() -> Dictionary: return c.model.data.five_day.world.get("underground",{})

func restore():
	if iron: iron.restore()
	iron=null
	brace.restore()
	tools_line.restore()
	aid.restore()
	repair.restore()
	well.restore()
	if is_instance_valid(archive): archive.queue_free()
	fittings=null
	for fitting in lock_fittings:
		if is_instance_valid(fitting): fitting.queue_free()
	lock_fittings.clear()
	if is_instance_valid(c):
		var cabinet=c.wardrobe.cabinets.rig(CABINET)
		if is_instance_valid(cabinet) and cabinet.has_meta("selected_drawer"): cabinet.remove_meta("selected_drawer")
		c.wardrobe.cabinets.invalidate()
	for area in descent_layers:
		if is_instance_valid(area): area.collision_layer=descent_layers[area]
	descent_layers.clear()
	props=null; gates={}; gate_labels={}; archive=null; cover=null; lock_anchors=[]; focus_sessions={}; page_open=false

func drawer_ready() -> bool:
	var cabinet=c.wardrobe.cabinets.rig(CABINET)
	if not is_instance_valid(cabinet) or cabinet.opening<.9: return false
	for leaf in cabinet.leaves:
		if absf(leaf.node.rotation.y)<1.35: return false
	return true

func reader() -> String:
	return c.public.get("physical_items",{}).get("members",{}).get(str(c.game.multiplayer.get_unique_id()),"")

func read_seconds() -> float:
	return float(c.public.five_day.world.get("underground",{}).get("route_read",{}).get(reader(),0.))

func traced() -> bool:
	return reader() in c.public.five_day.world.get("underground",{}).get("traced",[])

func knows_route() -> bool:
	return traced() or read_seconds()>=5.

func field_hint(key: String) -> String:
	var f=c.public.five_day
	if f.event=="D5-03" and key=="five_hatch":
		if not hatch_open(f): return "[ E ] 扣好活板门"
		return c.access.hint(DESCENT,"沿梯道下行 · W / S 攀爬")
	if key==CABINET:
		if f.items.get("blueprint",false): return "[ E ] 展开蓝图"
		if drawer_ready():
			return "[ E ] 拿走蓝图   [ 左键 ] 推回去" if f.event=="D5-02" else "[ E ] 合上抽屉"
		return "[ E ] 拉开下层抽屉"
	if f.event!="D5-02": return ""
	if key=="five_bypass_indicator":
		if not f.done.has("folder"): return ""
		return "[ R ] 展开蓝图" if f.done.has("indicator") else "看看墙上两格小窗写着什么"
	if key=="five_hatch" and f.done.has("indicator"):
		if f.done.has("route"): return "[ E ] 确认锁扣" if f.world.underground.locks.size()==3 else "[ R ] 看锁扣位置"
		return "[ E ] 对照入口   [ R ] 蓝图" if knows_route() else "[ E ] 对照蓝图"
	if key in lock_anchors:
		var index=lock_anchors.find(key)
		if index in f.world.underground.locks: return "锁销滑出来了" if index==2 else "扣紧了"
		return "[ E ] 试试锁座" if index==2 else "[ E ] 扳一下"
	return ""

func field_input(key: String,code: int) -> bool:
	if code not in [KEY_E,MOUSE_BUTTON_LEFT,KEY_R]: return false
	var f=c.public.five_day
	if f.event=="D5-03" and key in ["five_hatch",DESCENT] and code==KEY_E:
		if not hatch_open(f): c.request("five_act","D5-03/return","hatch")
		elif c.game.authority: c.access.request(1,DESCENT)
		else: c._access_request.rpc_id(1,DESCENT)
		return true
	if key==CABINET and code in [KEY_E,MOUSE_BUTTON_LEFT]:
		if code==MOUSE_BUTTON_LEFT and (f.items.get("blueprint",false) or not drawer_ready() or f.event!="D5-02"): return false
		if f.items.get("blueprint",false): open_archive()
		elif not drawer_ready(): c.request("cabinet","archive_open",CABINET)
		elif code==MOUSE_BUTTON_LEFT or f.event!="D5-02": c.request("cabinet","toggle",CABINET)
		else: c.request("five_act","D5-02/folder","blue_folder")
		return true
	if f.event!="D5-02" or not f.items.get("blueprint",false): return false
	if code==KEY_R and (key in ["five_bypass_indicator","five_hatch"] or key in lock_anchors):
		open_archive(); return true
	if code==KEY_E and key=="five_hatch" and f.done.has("indicator") and not f.done.has("route") and not knows_route():
		open_archive(); return true
	if key in lock_anchors and code==KEY_E:
		c.request("five_archive","lock_"+str(lock_anchors.find(key)),"")
		return true
	return false

func open_archive():
	if not c.public.five_day.items.get("blueprint",false): return
	c.close_panel()
	c.open_panel("five_archive")

func panel(key: String) -> bool:
	if key!="five_archive": return false
	if not c.public.five_day.items.get("blueprint",false):
		c.close_panel(); return true
	var diagram=preload("res://scripts/campaign/five_day_blueprint.gd").new()
	c.panel_body.add_child(diagram)
	diagram.legend(c)
	page_open=true; next_pulse=0.
	c.request("five_archive","read",""); return true

func request(id: int,action: String):
	if action=="stop": focus_sessions.erase(id); return
	var p=c.game.players.get(id)
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing: return
	if not c.model.data.five_day.items.get("blueprint",false): return
	var token=c.member_tokens.get(id,"")
	if token.is_empty(): return
	var now=float(c.model.data.total_time)
	if action=="read":
		focus_sessions[id]={"token":token,"at":now}
		return
	if action in ["pulse","hatch","metro","municipal"]:
		var session=focus_sessions.get(id,{})
		if session.get("token","")!=token or now-float(session.at)>.65: return
		if action=="pulse": session.at=now; return
		# A marked entrance and exit are an alternative to following the
		# automatic trace. Never credit an invented duration to route_read.
		var s=state()
		if c.model.data.five_day.event!="D5-02" or token in s.get("traced",[]) or float(s.route_read.get(token,0.))>=5.: return
		if action=="hatch": session["start"]=true
		elif action=="municipal": session.erase("start")
		elif session.get("start",false):
			if not s.has("traced"): s.traced=[]
			if s.traced.size()>=128: return
			s.traced.append(token); w.commit()
		return
	if action.begins_with("lock_"):
		if not c.model.data.five_day.done.has("route"): return
		if not action.trim_prefix("lock_").is_valid_int(): return
		var index=int(action.trim_prefix("lock_"))
		if index<0 or index>2 or w.request_context(id,lock_anchors[index]).is_empty() or c.model.data.five_day.event!="D5-02": return
		if index in state().locks: return
		state().locks.append(index)
		if state().locks.size()==3:
			# The last physical fitting, not a second click in empty space,
			# is the confirmation. A legacy save may still await E at the lid.
			var who=w.request_context(id,"hatch")
			if not who.is_empty():
				w.finish_task("D5-02","lock",who)
				return
		w.commit()

func guard(task: String,id: int) -> String:
	var s=state()
	if task=="folder":
		if not drawer_ready(): return "拉开下层抽屉。"
		if not c.Reach.accessible(c.game.players[id],c.targets[CABINET],2.): return "靠近抽屉。"
	if task=="indicator" and (s.metro_power or not is_instance_valid(gates.get("metro"))): return "看看墙上的指示窗，确认车站铁门有没有电。"
	if task=="route":
		var token=c.member_tokens.get(id,"")
		if token not in s.get("traced",[]) and float(s.route_read.get(token,0))<5: return "展开蓝图，先点「5 活地板」，再点「1 去地铁」。"
	if task=="lock" and s.locks.size()<3: return w.Rules.Survey.lock_hint(s.locks)+"。"
	return ""

func tick(delta: float):
	repair.tick(delta)
	aid.tick(delta)
	tools_line.tick(delta)
	brace.tick()
	var s=state()
	if s.is_empty(): return
	for id in focus_sessions.keys():
		var session=focus_sessions[id]; var p=c.game.players.get(id)
		if not is_instance_valid(p) or p.downed or p.hidden or p.traversing or session.token!=c.member_tokens.get(id,"!") or float(c.model.data.total_time)-float(session.at)>.65: focus_sessions.erase(id); continue
		s.route_read[session.token]=minf(5,float(s.route_read.get(session.token,0))+clampf(delta,0,.25))

func hatch_open(f: Dictionary) -> bool:
	if f.event=="D5-03": return not f.done.has("rubbing") or not repair.all_up()
	if f.event=="D5-05": return f.world.get("false_platform",{}).get("opened",false)
	if f.event not in ["E-01","E-02"] or f.world.get("evacuation",{}).get("departed",false): return false
	return f.event=="E-02" or f.done.has("open")

func access_reason(key: String) -> String:
	if not key.ends_with("_down"): return ""
	if key!=DESCENT: return "当前地下检修通道尚未开放；请按已核实的检修任务使用指定入口。"
	if hatch_open(c.model.data.five_day): return ""
	if c.model.data.five_day.event=="E-01": return w.evacuation.lane.before_open(c.model.data.five_day)
	return "这块盖板先别开。检查好锁扣，等接应通知。"

func visuals(delta: float=0.):
	# The original ladder's surface approach is in the hall. Once the team
	# locks the bathroom, operate the lid from its reachable interior side.
	var entry=c.map.get_node("Entrances/"+SHAFT)
	var hatch_approach=entry.get_meta("surface_position")
	if c.public.five_day.event in ["D5-05","D5-06","D5-07","E-01"]:
		hatch_approach=entry.get_meta("shaft_center")+Vector3(.60,.10,-.60)
	# This real floor space is beside the conserved toolbox. Waiting on the
	# old point climbed its raised lid before the radio correction arrived.
	if c.public.five_day.event in ["D5-03","D5-05"]:
		hatch_approach=entry.get_meta("shaft_center")+Vector3(-.08,.10,-.70)
	c.targets.five_hatch.set_meta("approach",hatch_approach)
	# Until the replicated route opens, the fittings and story latch own E.
	var access=c.targets[DESCENT]
	var layer=original_access_layer if hatch_open(c.public.five_day) else 0
	if access.collision_layer!=layer: access.collision_layer=layer
	repair.visuals()
	aid.visuals()
	tools_line.visuals()
	brace.visuals(delta)
	var s=c.public.five_day.world.get("underground",{})
	if s.is_empty(): return
	archive.visible=not c.public.five_day.items.get("blueprint",false)
	fittings.sync(self,s)
	var compact=Space.active(c)
	for key in gates:
		# Compare at transform precision; the resting heights are fractional.
		var gate: AnimatableBody3D=gates[key]
		var at=gate.position
		at.y=(-10.0 if compact else FLOOR+.02)+float(s.gates[key])*(3.0 if compact else 4.7)
		if gate.position!=at: gate.position=at
	for key in lock_anchors: c.targets[key].collision_layer=4 if c.public.five_day.event=="D5-02" and c.public.five_day.done.has("route") else 0
	var inspecting=c.public.five_day.event=="D5-02" and c.public.five_day.done.has("route") and s.locks.size()<3
	var struggling=c.public.five_day.event=="D5-06" and not c.public.five_day.done.has("release")
	c.targets.five_hatch.collision_layer=0 if inspecting or struggling else 4
	if c.modal_key=="five_archive" and c.panel.visible:
		if float(c.public.total_time)>=next_pulse: next_pulse=float(c.public.total_time)+.2; c.request("five_archive","pulse","")
	elif page_open: page_open=false; c.request("five_archive","stop","")

static func valid(value: Variant) -> bool:
	if not value is Dictionary or not value.get("metro_power") is bool or not value.get("metro_latched") is bool: return false
	if value.has("notice_sent") and not value.notice_sent is bool: return false
	if not value.get("gates") is Dictionary or value.gates.size()!=2: return false
	for key in GATES:
		var opening=value.gates.get(key)
		if not (opening is float or opening is int) or not is_finite(float(opening)) or opening<0 or opening>1: return false
	if not value.get("locks") is Array or value.locks.size()>3: return false
	var seen=[]
	for index in value.locks:
		if not (index is float or index is int) or index!=floor(index) or index<0 or index>2 or index in seen: return false
		seen.append(index)
	var marked=value.get("traced",[])
	if not marked is Array or marked.size()>128: return false
	for token in marked:
		if not token is String or token.is_empty() or token.length()>64 or marked.count(token)!=1: return false
	if not value.get("route_read") is Dictionary or value.route_read.size()>128: return false
	for token in value.route_read:
		var duration=value.route_read[token]
		if not token is String or token.is_empty() or token.length()>64 or not (duration is float or duration is int) or not is_finite(float(duration)) or duration<0 or duration>5: return false
	return true
