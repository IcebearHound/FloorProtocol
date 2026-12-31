extends RefCounted
const Mount=preload("res://scripts/campaign/camera_mount.gd")
const RAIL_FACE=Vector3(-2.8,-6.65,-27.94)
const SOCKET=.26
var _evac: WeakRef
var e:
	get: return _evac.get_ref() if _evac else null
var rigs={}
var sessions={}
var views=[]
var pulse=0.0
var status: Label
var channels={}
func setup(evac):
	_evac=weakref(evac); sessions={}; rigs={}; views=[]
	var compact=e.Space.active(e.c)
	if not compact:
		preload("res://scripts/campaign/line_fittings.gd").gate_camera_rail(e.props,RAIL_FACE,SOCKET)
	for key in ["municipal","metro"]:
		# Pin the sight line to the closed opening. A moving leaf must
		# not drag the lens up, and compact gates do not share V6's Zs.
		var leaf=e.w.underground.gates[key]
		var goal=Vector3(-1.,-8.,leaf.position.z)
		var bracket=RAIL_FACE+Vector3.BACK*(SOCKET if key=="municipal" else -SOCKET)
		if compact:
			goal=Vector3(leaf.position.x,-10.+1.425,leaf.position.z)
			bracket=goal+Vector3(-1.6,.94,-3.05 if key=="municipal" else 3.05)
		var rig=Mount.build(e.props,bracket,e.props.to_global(goal),Vector3.RIGHT)
		rigs[key]={"model":rig,"goal":goal}
func request(id: int,action: String):
	if action=="stop": sessions.erase(id); return
	var event=e.c.model.data.five_day.event
	if event!="E-01" or action!="pulse": return
	if e.w.request_context(id,"hatch_observation").is_empty(): return
	sessions[id]={"token":e.c.member_tokens.get(id,""),"at":float(e.c.model.data.total_time),"action":action}
func observing(id: int,action: String="pulse") -> bool:
	var row=sessions.get(id,{})
	if row.get("action","")!=action or row.get("token","")!=e.c.member_tokens.get(id,"!") or float(e.c.model.data.total_time)-float(row.get("at",-10))>=.65: return false
	return not e.w.request_context(id,"hatch_observation").is_empty() and e.w.underground.state().get("metro_power",false)
func panel():
	views=[]; channels={}
	var row=HBoxContainer.new(); row.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_theme_constant_override("separation",12); e.c.panel_body.add_child(row)
	for key in ["municipal","metro"]:
		var column=Control.new()
		column.custom_minimum_size=Vector2(320,349)
		column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(column)
		var container=SubViewportContainer.new()
		container.stretch=true; container.mouse_filter=Control.MOUSE_FILTER_IGNORE
		column.add_child(container); container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var viewport=SubViewport.new(); viewport.size=Vector2i(520,349); container.add_child(viewport); viewport.world_3d=e.c.game.get_world_3d(); viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS; views.append(viewport)
		viewport.use_occlusion_culling=e.c.game.get_viewport().use_occlusion_culling
		var camera=Camera3D.new(); viewport.add_child(camera); camera.fov=78; camera.near=.08; camera.far=40
		var point=Mount.lens_position(rigs[key].model); camera.global_position=point; camera.look_at(e.props.to_global(rigs[key].goal),Vector3.UP); camera.current=true
		var optic=preload("res://scripts/campaign/gate_optic.gd").new()
		column.add_child(optic); optic.attach(camera,key)
		channels[key]=optic
		e.c.field_panel.keys[KEY_1 if key=="municipal" else KEY_2]=optic
	var foot=HBoxContainer.new(); e.c.panel_body.add_child(foot)
	status=e.c.label("",21); status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	foot.add_child(status)
	var back=preload("res://scripts/field_key.gd").new()
	back.configure("Esc","移开视线",e.c.close_panel)
	foot.add_child(back)
	e.c.field_panel.has_dock=true
	e.c.request("five_evac_observe","pulse","")
func visuals():
	var c=e.c
	var watching=c.modal_key=="five_evac_record" and e.record_key=="five_evac_view" and c.panel.visible and e.active(c.public) and c.public.five_day.event=="E-01" and not c.paused and not c.failure
	for viewport in views:
		if is_instance_valid(viewport): viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS if watching else SubViewport.UPDATE_DISABLED
	if not watching: return
	if float(c.public.total_time)>=pulse: pulse=float(c.public.total_time)+.2; c.request("five_evac_observe","pulse","")
	if is_instance_valid(status):
		var gates=c.public.five_day.world.underground.gates
		var f=c.public.five_day
		var token=e.identity(c.public,c.game.local_player.peer_id)
		var watched=float(f.world.evacuation.observations.get(token,{}).get("clear",0))
		for key in channels:
			channels[key].sync(float(gates[key])<.01,watched/3.,f.done.has("observe"))
		if f.done.has("open"): status.text="车站铁门已开，沿检修梯下去。"
		elif not f.done.has("radio"): status.text="先回蓝牌收音机旁，抄下清晨的通行信息。"
		elif gates.municipal>=.01 or gates.metro>=.01: status.text="等栅栏和铁门都落到底。"
		elif f.done.has("observe"):
			var cargo=f.world.evacuation.route.cargo
			status.text="通路净空 · 回到活地板，只开车站铁门。" if cargo.mode=="held" else "通路净空 · "+e.route.pickup_title(cargo)+"。"
		else: status.text="留意两扇闸后的动静   %.1f / 3 秒"%watched
func close():
	if e==null or views.is_empty(): return
	e.c.request("five_evac_observe","stop","")
	for viewport in views:
		if is_instance_valid(viewport): viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	views=[]; channels.clear(); status=null
