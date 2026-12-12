extends RefCounted
const Mount=preload("res://scripts/campaign/camera_mount.gd")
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
	for key in ["municipal","metro"]:
		var z=e.w.underground.GATES[key]
		var rig=Mount.build(e.props,Vector3(-2.8,-6.65,-27.94+(.26 if key=="municipal" else -.26)),e.c.ORIGIN+Vector3(-1,-8,z),Vector3.RIGHT)
		rigs[key]={"model":rig,"goal":Vector3(-1,-8,z)}
func request(id: int,action: String):
	if action=="stop": sessions.erase(id); return
	if e.c.model.data.five_day.event!="E-01" or action!="pulse" or e.w.request_context(id,"hatch_observation").is_empty(): return
	sessions[id]={"token":e.c.member_tokens.get(id,""),"at":float(e.c.model.data.total_time)}
func observing(id: int) -> bool:
	var row=sessions.get(id,{})
	return row.get("token","")==e.c.member_tokens.get(id,"!") and float(e.c.model.data.total_time)-float(row.get("at",-10))<.65 and not e.w.request_context(id,"hatch_observation").is_empty() and e.w.underground.state().get("metro_power",false)
func panel():
	views=[]; channels={}
	var row=HBoxContainer.new(); row.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_theme_constant_override("separation",12); e.c.panel_body.add_child(row)
	for key in ["municipal","metro"]:
		var column=VBoxContainer.new(); column.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(column)
		var label=e.c.label("",21)
		column.add_child(label); column.add_theme_constant_override("separation",12)
		channels[key]=label
		var container=SubViewportContainer.new(); container.custom_minimum_size=Vector2(320,262); container.size_flags_horizontal=Control.SIZE_EXPAND_FILL; container.stretch=true; container.mouse_filter=Control.MOUSE_FILTER_IGNORE; column.add_child(container)
		var viewport=SubViewport.new(); viewport.size=Vector2i(640,256); container.add_child(viewport); viewport.world_3d=e.c.game.get_world_3d(); viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS; views.append(viewport)
		var camera=Camera3D.new(); viewport.add_child(camera); camera.fov=78; camera.near=.08; camera.far=40
		var point=Mount.lens_position(rigs[key].model); camera.global_position=point; camera.look_at(e.c.ORIGIN+rigs[key].goal,Vector3.UP); camera.current=true
	status=e.c.label("",20); e.c.panel_body.add_child(status)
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
		for key in channels:
			var locked=float(gates[key])<.01
			var prefix="01    /    市政侧隔离栅" if key=="municipal" else "02    /    地铁侧分隔闸"
			var state="已闭锁" if locked else "闭锁中" if key=="municipal" else "未锁"
			channels[key].text=prefix+"      ·      "+state
			channels[key].add_theme_color_override("font_color",Color("9fdbc5") if locked else Color("ffb579"))
		var f=c.public.five_day
		if f.done.has("open"): status.text="地铁侧已放行。沿检修梯下去。"
		elif gates.municipal>=.01 or gates.metro>=.01: status.text="等两道闸都落锁。"
		elif f.done.has("observe"): status.text="通路净空。带上工具箱，到活地板旁开闸。"
		else:
			var token=e.identity(c.public,c.game.multiplayer.get_unique_id())
			var watched=float(f.world.evacuation.observations.get(token,{}).get("clear",0))
			status.text="看清铁网后面有没有人。    %d / 3 秒"%floori(watched)
func close():
	if e==null or views.is_empty(): return
	e.c.request("five_evac_observe","stop","")
	for viewport in views:
		if is_instance_valid(viewport): viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	views=[]; channels.clear(); status=null
