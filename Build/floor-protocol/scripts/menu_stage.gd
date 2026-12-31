extends Node3D
var game
var scene: Node3D
var camera: Camera3D
var choices={}
var buttons={}
var room_buttons={}
var hover=""
var hint: Label
var time=0.0
var active=false
var page=""
var atmosphere: Control
var clock_label: Label
const Office=preload("res://scripts/menu_office.gd")
var office: Node3D
var door: Node3D
var passage: Node3D
var listening: Node3D
var desk=preload("res://scripts/registry_desk.gd").new()
var clock_model: Node3D
var clock_second=-1
var clock_text=""
var exit_glow: Light3D
var desk_lamp: Light3D
var drawer_reading_light: Light3D
var entry_tween: Tween
var tv_gallery: Node
var navigation=preload("res://scripts/menu_navigation.gd").new()
const RENDER_LAYER=1<<18
const SUBTITLE="上一位值班员，签的是你的名字。"
const DESK_LIGHT_ENERGY=preload("res://scripts/menu_lighting.gd").DESK_ENERGY
var lighting=preload("res://scripts/menu_lighting.gd").new()
var props: Node
var pointer_mode=true
var cursor=Vector2(-1,-1)
var pending_action=""
var transition_busy: bool:
	get: return not pending_action.is_empty()
var menu_epoch=0
var feedback_until=0.0
var feedback=""
var message_motion: Tween
var shake=0.0
var sign_flash=0.0
var exit_sign_material: ShaderMaterial
var view_pointer=Vector2.ZERO
var drawer_inspecting=false
var drawer_returning=false
var drawer_blend=0.0
var anomalies: Node3D
var exit_flicker=preload("res://scripts/menu_exit_flicker.gd").new()
var exit_state={}
var horror_audio: Node3D
var object_labels=preload("res://scripts/menu_object_labels.gd").new()
const PRIMARY=["new","network","identity","modes","achievements","settings","exit"]
var base_camera=Vector3(.405,2.103,4.92)
var focus=Vector3(-.123,1.378,-1.1)
# Keep the tool/editor entry and the live menu in precisely the same order.
# On a cold driver, a single room + prop build used to miss many draws.
func build_steps() -> Array:
	return office.build_steps(scene)+[_place_passage,_place_door,_place_desk,_build_props,_dress_props,_build_anomalies,_finish_build]

func build(owner):
	_build_room(owner)
	for step in build_steps(): step.call()

func build_async(owner,loader):
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("office")
	_build_room(owner)
	trace.mark("room")
	var steps=build_steps()
	var slice_start=0
	for i in steps.size():
		if Time.get_ticks_usec()-slice_start>=5000:
			await loader.step("布置值班室" if i<steps.size()-3 else "点亮值班室",89.+3.*(i+1)/steps.size())
			slice_start=Time.get_ticks_usec()
		steps[i].call()
		trace.mark(steps[i].get_method())

func _build_room(owner):
	game=owner; name="MenuStage"; position=Vector3(-180,0,0)
	scene=load("res://scenes/night_registry_menu.tscn").instantiate(); add_child(scene)
	camera=game.preview_camera
	camera.environment=lighting.build(scene)
	camera.h_offset=0.0
	office=Office.new(); scene.add_child(office)

func _place_passage():
	passage=preload("res://scripts/registry_passage.gd").new()
	scene.add_child(passage); passage.build()

func _place_door():
	door=preload("res://scripts/menu_door.gd").new()
	scene.add_child(door); door.build(office)
	for surface in [passage,door]:
		surface.struck.connect(_struck.bind(surface))

func _place_desk():
	desk.place(scene)
	preload("res://scripts/horror_typography.gd").apply_scene_signs(scene,"registry")
	for node in scene.get_children():
		if node.has_meta("menu_key"): choices[node.get_meta("menu_key")]=node
	for key in choices: scene.get_node("Caption_"+key).hide()
	clock_model=scene.get_node("office_wall_clock/IndexedModel")
	exit_glow=scene.get_node("ExitGlow")
	desk_lamp=scene.get_node("DeskLamp")
	drawer_reading_light=scene.get_node("DrawerReadingLight")

func _struck(uv: Vector2,answering: bool,extra: bool,surface: Node3D):
	var point=surface.point_at(uv)
	if extra:
		if surface==door:
			door.rattle(time)
			horror_audio.rattle(door.point_at(Vector2(.92,.52)))
		if surface.response:
			game.hud.achievements.ledger.desk("door" if surface==door else "glass",props.lamp_on)
			point=to_local(camera.global_position+camera.global_basis.z*.7+camera.global_basis.x*.83)
	horror_audio.strike(point,answering,extra,surface==passage)

func _build_props():
	var dust=preload("res://scripts/menu_dust.gd").new(); scene.add_child(dust)
	props=preload("res://scripts/menu_props.gd").new(); add_child(props); props.build(self)

func _dress_props():
	desk.dress(scene,props)
	props.add_fixture("glass",passage,passage.pane,AABB(Vector3(-1.978,-1.098,-.012),Vector3(3.956,2.21,.024)),"七楼连廊","轻敲玻璃")
	props.add_fixture("door",door,door.face,AABB(Vector3(-.619,.03,-.09),Vector3(1.24,2.41,.222)),"07 号门","敲门")
	props.add_fixture("keys",office.rack,office.hooks,AABB(Vector3(-.37,-.425,-.055),Vector3(.74,.85,.124)),"钥匙板","拨动红牌")
	desk.fit_hardware(scene,props,office)
	tv_gallery=preload("res://scripts/menu_tv_gallery.gd").new(); add_child(tv_gallery); tv_gallery.build(self)

func _build_anomalies():
	anomalies=preload("res://scripts/menu_anomalies.gd").new(); scene.add_child(anomalies); anomalies.build(scene)
	exit_flicker.configure()

	horror_audio=preload("res://scripts/menu_horror_audio.gd").new(); add_child(horror_audio)
	horror_audio.build()
	var sign_mesh=props.items.sign.meshes[0]
	if sign_mesh.material_override is ShaderMaterial:
		exit_sign_material=sign_mesh.material_override.duplicate()
		exit_sign_material.set_shader_parameter("alarm_texture",preload("res://assets/menu_registry/ExitAnomaly/Exit_Anomaly_Red.png"))
		sign_mesh.material_override=exit_sign_material

func _finish_build():
	update_exit_light()
	get_window().mouse_exited.connect(func(): cursor=Vector2(-1,-1))
	get_viewport().size_changed.connect(func(): cursor=get_viewport().get_mouse_position())
	cursor=get_viewport().get_mouse_position()
	# Keep the room independent of the neighborhood while it is assembled in
	# its final World3D. Physics picking keeps its existing collision layer.
	for visual in find_children("*","VisualInstance3D",true,false):
		if visual.get_viewport()==get_viewport(): visual.layers=RENDER_LAYER
	for light in find_children("*","Light3D",true,false):
		if light.get_viewport()==get_viewport(): light.light_cull_mask=RENDER_LAYER
	camera.cull_mask=RENDER_LAYER

func update_exit_light(at: float=0.0, _inspected: float=0.0):
	exit_state=exit_flicker.sample(at)
	var power=float(exit_state.power)
	var alarm=float(exit_state.alarm)
	if exit_sign_material:
		exit_sign_material.set_shader_parameter("power",power)
		exit_sign_material.set_shader_parameter("alarm",alarm)
		exit_sign_material.set_shader_parameter("sign_phase",at)
	var glow=exit_glow
	glow.light_color=Color("ed0903") if alarm>0 else Color("779079")
	glow.light_energy=(1.8 if alarm>0 else .28)*pow(power,1.25)
	anomalies.update_at(at,exit_state)

func update_clock(at: float):
	var second=floori(at)
	if second!=clock_second:
		preload("res://scripts/menu_clock.gd").update(clock_model,at)
		clock_text=preload("res://scripts/menu_clock.gd").display_at(at)+"   /   值守中"
		clock_second=second
	if is_instance_valid(clock_label) and clock_label.text!=clock_text: clock_label.text=clock_text

func present(hud):
	tv_gallery.close(false)
	tv_gallery.warmup(hud)
	navigation.detach()
	_silence()
	feedback_until=0.
	menu_epoch+=1; pending_action=""
	page=""; buttons.clear(); room_buttons.clear(); hover=""; hint=null; clock_label=null
	object_labels.reset_layout()
	props.reset_motion()
	props.set_drawer_open(drawer_inspecting,false)
	if is_instance_valid(entry_tween): entry_tween.kill()
	_backdrop(hud.menu_controls)
	if game.phase!="menu":
		lobby(hud)
		return
	# Returning to the office retires the previous launch attempt, even
	# if its ledger animation had not reached the 650 ms debounce.
	props.rearm_entry()
	preload("res://scripts/bloodlines_menu.gd").present(self,hud)

func _label(parent: Control,text: String,at: Vector2,font_size: int,color: Color) -> Label:
	var label=Label.new(); label.text=text; label.position=at
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",font_size); label.add_theme_color_override("font_color",color)
	label.add_theme_font_override("font",preload("res://scripts/registry_skin.gd").BODY)
	parent.add_child(label); return label

func _backdrop(parent: Control):
	atmosphere=preload("res://scripts/menu_atmosphere.gd").new(); parent.add_child(atmosphere)

func select(key: String,audible:=true):
	if hover==key and props.selected==key: return
	hover=key; props.highlight(key)
	navigation.follow(key)
	if audible and key!="": game.sound.ui("hover")

func choose(key: String,hud):
	if not room_interactive(): return
	if key=="achievements":
		hud.open_modal(key)
		return
	if key in ["glass","door"]:
		_knock(passage if key=="glass" else door,Vector2(.5,.48))
		return
	if not props.activate(key): return
	select(key,false)
	if key in PRIMARY: game.sound.ui("confirm")
	match key:
		"tape":
			hud.open_modal("tape")
			return
		"tv":
			hud.open_modal("cg")
			return
		"cabinet":
			set_drawer_inspection(not drawer_inspecting)
			feedback="第一层抽屉。两份文件，都是为你准备的。" if drawer_inspecting else "抽屉合上了。"
		"lamp": feedback="灯亮了。她又退回去了。" if props.lamp_on else "灯灭了。那把伞近了。"
		"keys":
			door.rattle(time); horror_audio.rattle(Office.RACK_AT,true)
			feedback="709 的牌子还在。钥匙呢？"
		"mug":
			hud.achievements.ledger.desk("cup",props.lamp_on)
			feedback="杯沿还是温的。上一位值班员已经失踪三天了。"
		"pen":
			desk.sign_log(game.display_name)
			hud.achievements.ledger.desk("pen",props.lamp_on)
			feedback="你没握笔。纸上却多了你的签名。"
		"clock": feedback=preload("res://scripts/menu_clock.gd").display_at(time)+"。末班车已经驶离，值班室的灯还亮着。"
		"desk":
			feedback="叩、叩。木桌的回声在空房间里散开。"
			if game.horror_fx:
				shake=.22
				desk.knock(time)
		"sign": feedback="灯还亮着。登记簿上，离岗那一栏却是空的。"; sign_flash=1.1
		_:
			pending_action=key
			if key in ["settings","exit"]: game.campaign_loading.pause_desk_readers()
			var epoch=menu_epoch
			await get_tree().create_timer(.30).timeout
			if epoch!=menu_epoch: return
			pending_action=""
			if game.phase!="menu" or hud.modal!="": return
			props.highlight(""); Input.set_default_cursor_shape(Input.CURSOR_ARROW)
			match key:
				"new","continue","chair": hud.request_campaign()
				"settings": hud.open_modal("settings")
				_: dialog(key,hud)
			return
	feedback_until=time+3.5

func _knock(surface: Node3D,uv: Vector2):
	feedback_until=0.
	if listening!=surface:
		if listening:
			listening.cancel()
			horror_audio.hush_knocks()
		listening=surface
	surface.knock(time,uv)

func _silence():
	listening=null
	door.cancel(); passage.cancel()
	horror_audio.hush_knocks()

func room_interactive() -> bool:
	return game.pointer.owns_focus() and navigation_enabled() and not navigation.moving()

func navigation_enabled() -> bool:
	return game.phase=="menu" and page=="" and game.hud.modal=="" and not transition_busy and not tv_gallery.active and not drawer_returning and not game.campaign_loading.busy and not game.campaign_loading.foreground_claimed

func pointer_target(screen: Vector2) -> String:
	# Sidebar controls take priority over scene picking.
	var label=_control_at(screen)
	if label!="": return label
	if navigation.on_stamp(screen): return "notice"
	if navigation_contains(screen) or screen.y>game.hud.canvas.scale.y*790.: return ""
	var item=props.pick(screen)
	if drawer_inspecting and item not in ["identity","modes"]: return ""
	return item

func _control_at(screen: Vector2) -> String:
	for key in PRIMARY:
		var primary=buttons.get(key)
		if is_instance_valid(primary) and primary.is_visible_in_tree() and primary.get_global_rect().has_point(screen): return key
	var current=object_labels.entries.get(hover)
	if is_instance_valid(current) and current.contains(screen): return hover
	for key in object_labels.entries:
		var tag=object_labels.entries[key]
		if is_instance_valid(tag) and tag.contains(screen): return key
	return ""

func navigation_contains(screen: Vector2) -> bool:
	return navigation.contains(screen)

func _layout_objects(delta: float=1.0/60.0):
	# Hidden room markers must not chase projections from the television view.
	if tv_gallery.active: return
	if navigation.moving() or (drawer_returning and drawer_blend>.005):
		for key in buttons:
			if key not in PRIMARY: buttons[key].hide()
		for button in room_buttons.values(): button.hide()
		return
	if drawer_returning:
		drawer_returning=false; object_labels.reset_layout()
	object_labels.arrange(self,delta)

func clear_desk(hud):
	navigation.detach(); _silence()
	for child in hud.menu_controls.get_children(): child.queue_free()
	menu_epoch+=1; pending_action=""; props.highlight("")
	object_labels.reset_layout()
	buttons.clear(); room_buttons.clear(); hover=""; hint=null; clock_label=null
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	_backdrop(hud.menu_controls)

func dialog(key: String,hud):
	page=key
	if key=="network":
		present_network(hud)
		return
	clear_desk(hud)
	var form=preload("res://scripts/registry_sheet.gd").new()
	hud.menu_controls.add_child(form); form.build(game,key)

func lobby(hud):
	page="lobby"
	present_network(hud)

func present_network(hud,entry_mode: String=""):
	if game.phase=="menu": page="network" if entry_mode.is_empty() else "network_"+entry_mode
	hud.ip_field=null
	var existing=hud.menu_controls.get_node_or_null("NetworkPanel")
	if is_instance_valid(existing):
		hud.menu_controls.remove_child(existing); existing.queue_free()
	clear_desk(hud)
	var panel=preload("res://scripts/network_panel.gd").new()
	hud.menu_controls.add_child(panel); panel.build(game,entry_mode)

func _process(delta: float):
	# The opaque loading screen covers this room completely.
	if is_instance_valid(game.campaign_loading) and (game.campaign_loading.busy or game.campaign_loading.foreground_claimed):
		horror_audio.set_active(false)
		_silence()
		return
	active=game.phase in ["menu","lobby","connecting"]; visible=active
	props.set_active(active)
	horror_audio.set_active(active and game.hud.modal not in ["cg","tape"])
	if not active:
		tv_gallery.close(false)
		props.highlight("")
		_silence()
		return
	time+=delta; camera.current=true
	update_clock(time)
	var owns_focus=game.pointer.owns_focus()
	var pointer=cursor
	navigation.update(delta,pointer,navigation_enabled() and owns_focus and not drawer_inspecting)
	var visible_rect=get_viewport().get_visible_rect()
	var mouse=pointer/visible_rect.size-Vector2(.5,.5) if visible_rect.has_point(pointer) else Vector2.ZERO
	# Don't slide a small target out from under the player during a click.
	if navigation.moving() or not pointer_mode: mouse=Vector2.ZERO
	elif not owns_focus or page!="" or game.hud.modal!="" or transition_busy or navigation_contains(pointer) or _control_at(pointer)!="" or (navigation.exploring and pointer.x/game.hud.canvas.scale.x<24): mouse=view_pointer
	if not owns_focus: select("")
	update_view(delta,mouse)
	shake=maxf(0.0,shake-delta); sign_flash=maxf(0.0,sign_flash-delta)
	if shake>0: camera.position.y+=sin(time*85)*shake*.015
	if page=="" and game.phase=="menu":
		if room_interactive():
			if pointer_mode: select(pointer_target(pointer) if visible_rect.has_point(pointer) else "")
			var clickable=hover!="" and not buttons[hover].disabled
			Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if clickable else Input.CURSOR_ARROW)
		else:
			props.highlight("")
			if not tv_gallery.active: Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		_layout_objects(delta)
		if room_interactive() and not pointer_mode: navigation.focus_room()
	update_exit_light(time,sign_flash)
	var open_floor=owns_focus and navigation_enabled() and not drawer_inspecting
	if not open_floor:
		_silence()
	passage.finger=Vector2(-1,-1)
	if open_floor and pointer_mode and hover=="glass" and not navigation.moving() and _control_at(pointer)=="":
		var uv=passage.under(camera,pointer)
		if passage.on_glass(uv): passage.finger=uv
	passage.advance(time,delta,camera,exit_state,props.lamp_on,game.horror_fx)
	door.advance(time,delta,exit_state,props.lamp_on,game.horror_fx,open_floor)
	var voltage=minf(passage.tube,door.tube)
	office.update(time,voltage,door.impulse)
	if not open_floor: horror_audio.rain_db=-35.
	elif listening and (not listening.taps.is_empty() or listening.reply_age<1.2): horror_audio.rain_db=-30.
	else: horror_audio.rain_db=-22. if hover=="glass" else -25.
	if is_instance_valid(hint) and game.hud.modal=="": _describe(pointer)
	var lamp=desk_lamp
	lamp.light_energy=lerpf(lamp.light_energy,DESK_LIGHT_ENERGY*(1-.045*sin(time*1.7)) if props.lamp_on else 0.0,1-exp(-delta*9))
	lighting.update(lamp.light_energy,voltage)
	desk.update(time,lamp.light_energy/DESK_LIGHT_ENERGY,open_floor and hover=="network")
	horror_audio.advance(time,exit_state,door.glimpse)

func _describe(pointer: Vector2):
	var message=""
	var local_glint=pointer_mode and hover in ["desk","chair","cabinet","exit","door"]
	props.highlights.set_shader_parameter("cursor_uv",pointer/get_viewport().get_visible_rect().size if local_glint else Vector2(-1,-1))
	if time<feedback_until:
		message=feedback
	elif listening and (not listening.taps.is_empty() or listening.reply_age<4.2):
		message=listening.hint()
	elif not navigation.exploring and hover in PRIMARY and (not pointer_mode or navigation_contains(pointer)):
		message=buttons[hover].description
	elif drawer_inspecting and hover=="":
		message="选择档案，或点抽屉外收起。"
	if hint.text!=message:
		hint.text=message
		if is_instance_valid(message_motion): message_motion.kill()
		if not message.is_empty():
			message_motion=hint.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			message_motion.tween_property(hint,"modulate:a",1.,.16).from(.24)
	clock_label.visible=not game.campaign_loading.preloading
	if is_instance_valid(navigation.panel):
		var echo=1.-smoothstep(2.5,5.0,listening.reply_age) if listening and listening.response else 0.
		navigation.panel.ink.set_shader_parameter("echo",echo)
	var stretch=game.hud.canvas.scale.y/game.hud.canvas.scale.x
	var middle=lerpf(720.,925.,navigation.openness)
	hint.scale.x=stretch
	hint.position.x=middle-hint.size.x*.5*stretch
	clock_label.scale.x=stretch
	clock_label.position.x=1360.-clock_label.size.x*stretch

func update_view(delta: float,normalized_pointer: Vector2):
	if tv_gallery.active:
		tv_gallery.apply_camera(delta)
		return
	# Translation plus a wider look target gives true foreground/background
	# parallax. Exponential damping remains consistent across frame rates.
	var bounded=normalized_pointer.clamp(Vector2(-.5,-.5),Vector2(.5,.5))
	var dt=minf(delta,.05)
	# Limit extreme reversals as well as damping small motions. Even the
	# closest pins can then follow the lens without crossing other props.
	view_pointer=view_pointer.move_toward(view_pointer.lerp(bounded,1.-exp(-dt*5.)),dt*1.26)
	var drift=Vector3(sin(time*.14)*.045,sin(time*.19)*.015,0)
	drawer_blend=lerpf(drawer_blend,1.0 if drawer_inspecting else 0.0,1.0-exp(-minf(delta,.05)*5.5))
	# The angle across the desk opens to the full room without a camera cut.
	var close=navigation.openness
	var lean=Vector3(view_pointer.x,-view_pointer.y,0)
	var wide=base_camera+lean*Vector3(.45,.24,0)
	var near_eye=Vector3(-.045,1.771,2.943)+lean*Vector3(.26,.146,0)+Vector3.FORWARD*.12*navigation.room_emphasis
	var eye=wide.lerp(near_eye,close)+drift*lerpf(1.,.54,close)
	camera.position=to_global(eye.lerp(Office.DRAWERS+Vector3(0,2.18,1.45),drawer_blend))
	var wide_aim=focus+lean*Vector3(1.08,.71,0)
	var near_aim=Vector3(-1.829,1.175,-1.665)+lean*Vector3(.48,.25,0)
	var aim=wide_aim.lerp(near_aim,close).lerp(Office.DRAWERS+Vector3(0,.83,.47),drawer_blend)
	camera.fov=lerpf(lerpf(49.0,47.0-navigation.room_emphasis,close),38.0,drawer_blend)
	var aspect=get_viewport().get_visible_rect().size.aspect()
	if aspect<1.6 and drawer_blend<1.:
		var framed=rad_to_deg(2.*atan(tan(deg_to_rad(camera.fov)*.5)*1.6/aspect))
		camera.fov=lerpf(framed,camera.fov,drawer_blend)
	drawer_reading_light.light_energy=.55*drawer_blend
	camera.look_at(to_global(aim))
	camera.rotate_object_local(Vector3.FORWARD,-view_pointer.x*.008)

func set_drawer_inspection(value: bool):
	drawer_inspecting=value
	drawer_returning=not value and drawer_blend>.005
	atmosphere.drawer(value)
	props.set_drawer_open(value)
	select("")
	if value: navigation.set_exploring(true)
	if not pointer_mode: navigation.pending_focus="identity" if value else "cabinet"

func finish_drawer_return():
	drawer_inspecting=false; drawer_returning=false; drawer_blend=0.0
	props.set_drawer_open(false,false)
	update_view(0,view_pointer)
	object_labels.reset_layout(); _layout_objects(0)

func input(event: InputEvent) -> bool:
	if not game.pointer.owns_focus(): return false
	if game.phase not in ["menu","lobby","connecting"]: return false
	# Mouse events and the 3D ray must use the same viewport coordinates,
	# including touch emulation and windows stretched to a different size.
	if event is InputEventMouse:
		cursor=event.position
		if event is InputEventMouseMotion:
			pointer_mode=true; navigation.pending_focus=""
	if game.hud.modal!="" and event.is_action_pressed("pause"):
		var return_to_settings=game.hud.modal=="settings" and not event.has_meta(&"field_pad")
		game.hud.close_modal()
		# Esc switches back to keyboard navigation. Enter must not activate
		# whatever happened to be under the pointer behind the settings panel.
		if return_to_settings and navigation_enabled():
			pointer_mode=false
			if navigation.exploring: navigation.pending_focus="settings"
			else: buttons.settings.grab_focus()
		return true
	if game.hud.modal=="tape": return game.hud.modal_controls.get_node("ListeningRoom").shortcut(event)
	if tv_gallery.active: return tv_gallery.input(event)
	if page=="" and game.hud.modal=="" and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		if drawer_inspecting and drawer_blend<.995:
			set_drawer_inspection(false); return true
		if drawer_returning:
			finish_drawer_return(); return true
	if game.phase in ["lobby","connecting"] and event.is_action_pressed("pause"):
		var panel=game.hud.menu_controls.get_node_or_null("NetworkPanel")
		if is_instance_valid(panel): panel.leave()
		else: game.return_menu()
		return true
	if drawer_inspecting and page=="" and game.hud.modal=="" and (event.is_action_pressed("pause") or event.is_action_pressed("verify") or event.is_action_pressed("ui_focus_next")):
		set_drawer_inspection(false); return true
	if drawer_inspecting and page=="" and game.hud.modal=="" and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var on_document_name=false
		for key in ["identity","modes"]:
			var button=room_buttons.get(key)
			if is_instance_valid(button) and button.contains(event.position): on_document_name=true
		if not on_document_name and not props.drawer_contains(event.position):
			set_drawer_inspection(false); return true
	if game.phase=="menu" and page!="" and game.hud.modal=="" and event.is_action_pressed("pause"):
		game.sound.ui("cancel")
		if page in ["network_join","network_host"]:
			game.network_error=""; present_network(game.hud)
		else: game.hud.show_menu()
		return true
	if navigation_enabled() and navigation.exploring and (event.is_action_pressed("pause") or event.is_action_pressed("ui_focus_next")):
		pointer_mode=false; navigation.set_exploring(false,true); return true
	if navigation_enabled() and navigation.moving() and (event is InputEventMouseButton or event is InputEventKey): return true
	if not room_interactive(): return false
	if navigation.keyboard(event): return true
	if not drawer_inspecting and event.is_action_pressed("verify"):
		pointer_mode=false; navigation.set_exploring(not navigation.exploring,true); return true
	if not drawer_inspecting and event.is_action_pressed("interact"):
		_knock(door if navigation.exploring and hover=="door" else passage,Vector2(.47,.5)); return true
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		if navigation_contains(event.position): return false
		var key=pointer_target(event.position)
		# Buttons may paint outside their base square. Route all room clicks
		# through the same hit geometry as hover, exactly once on mouse-down.
		if key in ["glass","door"] and _control_at(event.position)=="":
			var surface=passage if key=="glass" else door
			_knock(surface,surface.under(camera,event.position)); return true
		if key!="": choose(key,game.hud); return true
		if not navigation.exploring:
			navigation.set_exploring(true); return true
	return false
