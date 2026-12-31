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
	_evac=weakref(evac); sessions={}; rigs={}; views=[]; channels={}; status=null; pulse=0.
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

static func available(f: Dictionary) -> bool:
	return f.get("event","")=="E-01" and f.done.has("radio") and not f.done.has("open")

# The repaired gate circuit has its own short-range link. It needs the
# handset's Wi-Fi, not the house router or a working cellular subscription.
func connected(view: Dictionary,id: int) -> bool:
	if e==null or not e.active(view) or not available(view.five_day): return false
	var c=e.c
	if not view.five_day.world.underground.metro_power or not c.phone_power.can_operate(id): return false
	var player=c.game.players[id]
	var relay=c.targets.get("five_bypass_indicator")
	return not player.captured and not player.traversing and is_instance_valid(relay) and c.phone_power.device_link(relay.global_position,25.,id)

func request(id: int,action: String):
	if action=="stop": sessions.erase(id); return
	if action!="pulse" or not connected(e.c.model.data,id): return
	var token=e.c.member_tokens.get(id,"")
	if not token.is_empty(): sessions[id]={"token":token,"at":float(e.c.model.data.total_time)}

func observing(id: int) -> bool:
	var row=sessions.get(id,{})
	return not row.is_empty() and row.token==e.c.member_tokens.get(id,"") and float(e.c.model.data.total_time)-float(row.at)<.65 and connected(e.c.model.data,id)

func key_input(event: InputEvent) -> bool:
	var code=preload("res://scripts/field_mouse.gd").pressed(event)
	if code not in [KEY_1,KEY_2]: return false
	var channel=channels.get("municipal" if code==KEY_1 else "metro")
	if not is_instance_valid(channel) or not channel.is_visible_in_tree(): return false
	channel.focus_lens()
	return true

func panel(phone):
	if not phone.device_online("gate_monitor"):
		phone.line("双闸监控未连接",23)
		phone.line("在屋内关闭飞行模式并打开 Wi-Fi。手机直连闸门，不需要外网。")
		e.c.panel_body.add_child(phone.button("网络设置",phone.settings.navigate.bind("network")))
		return
	pulse=0.
	var row=HBoxContainer.new(); row.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_theme_constant_override("separation",12); e.c.panel_body.add_child(row)
	for key in ["municipal","metro"]:
		var column=Control.new()
		column.custom_minimum_size=Vector2(320,clampf(e.c.panel.size.y-206.,280.,e.c.panel.size.x*.35))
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
	status=phone.line("",20)

func visuals():
	var c=e.c
	if c.modal_key!="handbook" or c.handbook.page!="gate_monitor" or not c.panel.visible:
		close()
		return
	if not e.active(c.public) or not available(c.public.five_day):
		c.close_panel()
		return
	if views.is_empty(): return
	var watching=not c.paused and not c.failure and is_instance_valid(status) and status.is_visible_in_tree() and connected(c.public,c.game.multiplayer.get_unique_id())
	for viewport in views:
		if is_instance_valid(viewport): viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS if watching else SubViewport.UPDATE_DISABLED
	if not watching: return
	if not c.public.five_day.done.has("observe") and float(c.public.total_time)>=pulse:
		pulse=float(c.public.total_time)+.2
		c.request("five_evac_observe","pulse","")
	if is_instance_valid(status):
		var gates=c.public.five_day.world.underground.gates
		var f=c.public.five_day
		var token=e.identity(c.public,c.game.multiplayer.get_unique_id())
		var watched=float(f.world.evacuation.observations.get(token,{}).get("clear",0))
		for key in channels:
			channels[key].sync(float(gates[key])<.01,watched/3.,f.done.has("observe"))
		if gates.municipal>=.01 or gates.metro>=.01: status.text="等栅栏和铁门都落到底。"
		elif f.done.has("observe"):
			var cargo=f.world.evacuation.route.cargo
			status.text="通路净空 · 到活地板前，只开车站铁门。" if cargo.mode=="held" else "通路净空 · "+e.route.pickup_title(cargo)+"。"
		else: status.text="查看两边闸后有没有人   %.1f / 3 秒"%watched

func close(teardown: bool=false):
	if views.is_empty(): return
	if not teardown and e!=null: e.c.request("five_evac_observe","stop","")
	for viewport in views:
		if is_instance_valid(viewport): viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	views=[]; channels.clear(); status=null
