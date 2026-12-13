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
var wall_ledger: Node3D
var clock_model: Node3D
var clock_second=-1
var clock_text=""
var exit_glow: Light3D
var desk_lamp: Light3D
var drawer_reading_light: Light3D
var entry_tween: Tween
var tv_gallery: Node
var navigation=preload("res://scripts/menu_navigation.gd").new()
const GOLD=Color("e8e2dc")
const RENDER_LAYER=1<<18
const MUTED=Color("aaa4a3")
const SUBTITLE="上一位值班员，签的是你的名字。"
const DESK_LIGHT_ENERGY=preload("res://scripts/menu_lighting.gd").DESK_ENERGY
var lighting=preload("res://scripts/menu_lighting.gd").new()
var props: Node
var pointer_mode=true
var transition_busy=false
var menu_epoch=0
var feedback_until=0.0
var feedback=""
var object_title: Label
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
const PRIMARY=["new","continue","network","identity","modes","settings","exit"]
const LABEL_OFFSETS={"new":Vector2(-42,54),"continue":Vector2(4,112),"network":Vector2(62,53),"identity":Vector2(-48,28),"modes":Vector2(55,65),"settings":Vector2(-22,-50),"exit":Vector2(20,65),"notice":Vector2(145,72),"desk":Vector2(0,22),"clock":Vector2(32,0)}
var base_camera=Vector3(0,2.12,4.65)
var focus=Vector3(-.35,1.32,-1.1)
func build(owner):
	_build_room(owner)
	_build_props()
	_build_anomalies()
	_finish_build()

func build_async(owner,loader):
	_build_room(owner)
	await loader.step("正在启动 · 准备值班室物件",90)
	_build_props()
	await loader.step("正在启动 · 准备值班室光影",91)
	_build_anomalies()
	await loader.step("正在启动 · 完成值班室布置",92)
	_finish_build()

func _build_room(owner):
	game=owner; name="MenuStage"; position=Vector3(-180,0,0)
	scene=load("res://scenes/night_registry_menu.tscn").instantiate(); add_child(scene)
	camera=game.preview_camera
	camera.environment=lighting.build(scene)
	camera.h_offset=0.0
	scene.get_node("Baked_Label3D_4").text="本 层 须 知"
	scene.get_node("Baked_Label3D_4").font=preload("res://scripts/horror_typography.gd").FONT
	scene.get_node("Baked_Label3D_4").font_size=54
	scene.get_node("Baked_Label3D_5").text="F L O O R   P R O T O C O L"
	scene.get_node("Baked_Label3D_6").text=SUBTITLE
	scene.get_node("Baked_Label3D_3").hide()
	# Open navigation replaces the wall title with the desk's physical sign;
	# exploring restores the original lettering instead of stacking two titles.
	wall_ledger=Node3D.new(); wall_ledger.name="RegistryDeskSign"; scene.add_child(wall_ledger)
	wall_ledger.position=scene.get_node("Baked_Label3D_4").position+Vector3(0,-.10,.012)
	var look=preload("res://scripts/registry_skin.gd")
	wall_type("07",Vector2(-1.28,-.13),look.INDEX,134,Color("#a19b90"))
	wall_type("NIGHT   REGISTRY",Vector2(-.38,.22),look.INDEX,28,Color("#b1a497"))
	wall_type("夜间来访登记",Vector2(-.39,-.07),look.DISPLAY,48,Color("#c1b9a9"))
	wall_type("先核验，再相信。",Vector2(-.38,-.38),look.BODY,23,Color("#afa99f"))
	wall_ledger.hide()
	for index in [5,6]: scene.get_node("Baked_Label3D_"+str(index)).font=preload("res://scripts/horror_typography.gd").FONT
	preload("res://scripts/horror_typography.gd").apply_scene_signs(scene,"registry")
	for index in [4,5,6]: scene.get_node("Baked_Label3D_"+str(index)).hide()
	for node in scene.get_children():
		if node.has_meta("menu_key"): choices[node.get_meta("menu_key")]=node
	for key in choices: scene.get_node("Caption_"+key).hide()
	clock_model=scene.get_node("office_wall_clock/IndexedModel")
	exit_glow=scene.get_node("ExitGlow")
	desk_lamp=scene.get_node("DeskLamp")
	drawer_reading_light=scene.get_node("DrawerReadingLight")

func wall_type(value: String,at: Vector2,face: Font,px: int,tint: Color):
	var lettering=Label3D.new(); lettering.text=value; lettering.font=face; lettering.font_size=px
	lettering.pixel_size=.0044; lettering.outline_size=0; lettering.modulate=tint
	lettering.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	lettering.position=Vector3(at.x,at.y,0); lettering.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall_ledger.add_child(lettering)

func _build_props():
	var dust=preload("res://scripts/menu_dust.gd").new(); scene.add_child(dust)
	props=preload("res://scripts/menu_props.gd").new(); add_child(props); props.build(self)
	tv_gallery=preload("res://scripts/menu_tv_gallery.gd").new(); add_child(tv_gallery); tv_gallery.build(self)

func _build_anomalies():
	anomalies=preload("res://scripts/menu_anomalies.gd").new(); scene.add_child(anomalies); anomalies.build(scene)
	exit_flicker.configure()
	anomalies.visitor_pass.configure(exit_flicker.session_seed)
	horror_audio=preload("res://scripts/menu_horror_audio.gd").new(); add_child(horror_audio)
	horror_audio.build()
	var sign_mesh=props.items.sign.meshes[0]
	if sign_mesh.material_override is ShaderMaterial:
		exit_sign_material=sign_mesh.material_override.duplicate()
		exit_sign_material.set_shader_parameter("alarm_texture",preload("res://assets/menu_registry/ExitAnomaly/Exit_Anomaly_Red.png"))
		sign_mesh.material_override=exit_sign_material

func _finish_build():
	update_exit_light()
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
	anomalies.reset_window()
	menu_epoch+=1; transition_busy=false
	page=""; buttons.clear(); room_buttons.clear(); hover=""; hint=null; clock_label=null; object_title=null
	object_labels.reset_layout()
	props.reset_motion()
	props.set_drawer_open(drawer_inspecting,false)
	if is_instance_valid(entry_tween): entry_tween.kill()
	_backdrop(hud.menu_controls)
	if game.phase!="menu":
		lobby(hud)
		return
	preload("res://scripts/bloodlines_menu.gd").present(self,hud)

func _label(parent: Control,text: String,at: Vector2,font_size: int,color: Color) -> Label:
	var label=Label.new(); label.text=text; label.position=at
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",font_size); label.add_theme_color_override("font_color",color)
	label.add_theme_font_override("font",preload("res://scripts/registry_skin.gd").BODY)
	parent.add_child(label); return label

func _backdrop(parent: Control):
	var veil=ColorRect.new(); veil.size=Vector2(1440,900); veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var material=ShaderMaterial.new(); material.shader=preload("res://shaders/menu_atmosphere.gdshader"); veil.material=material
	parent.add_child(veil)
	atmosphere=preload("res://scripts/menu_atmosphere.gd").new(); parent.add_child(atmosphere)

func select(key: String):
	if hover==key and props.selected==key: return
	hover=key; props.highlight(key)
	if key!="": game.sound.ui("hover")

func choose(key: String,hud):
	if not room_interactive(): return
	if key=="window":
		if anomalies.flash_window(time):
			update_exit_light(time)
			horror_audio.advance(time,exit_state,anomalies.window_event)
		feedback="灯光一闪。玻璃后面，似乎一直站着什么。"; feedback_until=time+3.0
		return
	if not props.activate(key): return
	select(key)
	game.sound.ui("confirm")
	match key:
		"tv":
			hud.open_modal("cg")
			return
		"cabinet":
			set_drawer_inspection(not drawer_inspecting)
			feedback="第一层抽屉。两份文件，都是为你准备的。" if drawer_inspecting else "抽屉合上了。"
		"lamp": feedback="灯亮了。继续今晚的值守。" if props.lamp_on else "灯灭了，月光仍照着登记簿。"
		"mug": feedback="杯沿还是温的。上一位值班员已经失踪三天了。"
		"pen": feedback="笔尖划过纸面：先核验，再相信。"
		"clock": feedback=preload("res://scripts/menu_clock.gd").display_at(time)+"。末班车已经驶离，值班室的灯还亮着。"
		"desk": feedback="叩、叩。木桌的回声在空房间里散开。"; shake=.22
		"sign": feedback="灯指向这面墙。可登记簿上，昨晚有人从这里离开。"; sign_flash=1.1
		_:
			transition_busy=true
			var epoch=menu_epoch
			await get_tree().create_timer(.30).timeout
			if epoch!=menu_epoch or game.phase!="menu" or hud.modal!="": transition_busy=false; return
			transition_busy=false
			props.highlight(""); Input.set_default_cursor_shape(Input.CURSOR_ARROW)
			match key:
				"new","chair": hud.request_new_campaign(func(): game.campaign_loading.begin())
				"continue": game.campaign_loading.begin(true)
				"settings": hud.open_modal("settings")
				_: dialog(key,hud)
			return
	feedback_until=time+3.5

func room_interactive() -> bool:
	return game.pointer.owns_focus() and navigation_enabled() and not navigation.moving()

func navigation_enabled() -> bool:
	return game.phase=="menu" and page=="" and game.hud.modal=="" and not transition_busy and not tv_gallery.active and not drawer_returning and not game.campaign_loading.busy and not game.campaign_loading.foreground_claimed

func pointer_target(screen: Vector2) -> String:
	# Sidebar controls take priority over scene picking.
	for bank in [buttons,room_buttons]:
		for key in bank:
			var button=bank[key]
			if is_instance_valid(button) and button.is_visible_in_tree() and button.get_global_rect().has_point(screen): return key
	if navigation_contains(screen): return ""
	if anomalies.window_contains(screen,camera): return "window"
	return props.pick(screen)

func navigation_contains(screen: Vector2) -> bool:
	return navigation.contains(screen)

func _layout_objects(delta: float=1.0/60.0):
	# Hidden room markers must not chase projections from the television view.
	if tv_gallery.active: return
	if drawer_returning:
		if drawer_blend>.005:
			for key in buttons:
				if key not in PRIMARY: buttons[key].hide()
			for button in room_buttons.values(): button.hide()
			return
		drawer_returning=false; object_labels.reset_layout()
	for key in props.items:
		if key in object_labels.MARKERS: continue # Surface anchors own diamond placement and visibility.
		var primary=key in PRIMARY
		var button=room_buttons.get(key) if primary else buttons.get(key)
		if not is_instance_valid(button): continue
		var center=props.center(key)
		var point=camera.unproject_position(center)/game.hud.canvas.scale
		var left=40.0 if navigation.exploring else 500.0
		button.visible=not camera.is_position_behind(center) and point.x>left and point.y>100 and point.y<710 and not navigation.moving() and (not primary or navigation.exploring) and (not key in ["identity","modes"] or (props.drawer_open and hover==key))
		var offset=LABEL_OFFSETS.get(key,Vector2(0,-22))
		if drawer_inspecting and key in ["identity","modes"]: offset=Vector2(0,45)
		button.position=(point+offset-button.size*.5).clamp(Vector2(left,115),Vector2(1402,710)-button.size)
	object_labels.arrange(self,delta)
	# In navigation mode show nearby object markers rather than a wall of diamonds.
	var mouse=game.hud.canvas.get_local_mouse_position()
	for key in object_labels.MARKERS:
		var marker=buttons.get(key)
		if not is_instance_valid(marker): continue
		var distance=marker.get_rect().get_center().distance_to(mouse)
		marker.modulate.a=1.0 if navigation.exploring or marker.has_focus() else 1.0-smoothstep(50,155,distance)

func clear_desk(hud):
	navigation.detach(); wall_ledger.hide()
	for index in [4,5,6]: scene.get_node("Baked_Label3D_"+str(index)).hide()
	for child in hud.menu_controls.get_children(): child.queue_free()
	menu_epoch+=1; props.highlight("")
	buttons.clear(); room_buttons.clear(); hover=""; hint=null; clock_label=null; object_title=null
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	_backdrop(hud.menu_controls)

func sheet(hud,title: String,subtitle: String) -> Control:
	clear_desk(hud)
	var panel=Panel.new(); panel.position=Vector2(390,168); panel.size=Vector2(660,595)
	panel.add_theme_stylebox_override("panel",hud.Adwit.box("panel")); hud.menu_controls.add_child(panel)
	var heading=Label.new(); heading.text=title; heading.position=Vector2(36,25); heading.add_theme_font_size_override("font_size",31); heading.add_theme_color_override("font_color",Color("e8e2dc")); panel.add_child(heading); preload("res://scripts/horror_typography.gd").apply(heading)
	var sub=Label.new(); sub.text=subtitle; sub.position=Vector2(36,76); sub.add_theme_font_size_override("font_size",16); sub.add_theme_color_override("font_color",Color("aaa4a3")); panel.add_child(sub)
	panel.theme=hud.theme
	return panel

func dialog(key: String,hud):
	page=key
	if key=="network":
		present_network(hud)
		return
	var title={"network":"夜 间 联 络 单","identity":"住 户 身 份 档 案","modes":"特 别 值 班 安 排","notice":"本 层 须 知","cabinet":"往 日 值 班 档 案","exit":"结 束 本 次 值 守"}[key]
	var panel=sheet(hud,title,"夜间值守    /    请确认后签收")
	match key:
		"identity":
			var name_field=hud.field(panel,Rect2(36,126,588,48),"登记姓名",game.display_name); name_field.max_length=16; name_field.text_changed.connect(func(value): game.display_name=value if value!="" else "夜班员工")
			var roles=OptionButton.new(); roles.position=Vector2(36,199); roles.size=Vector2(588,50)
			for role in game.ROLES: roles.add_item("岗位 / "+role)
			roles.select(game.selected_role); roles.item_selected.connect(func(i): game.selected_role=i); panel.add_child(roles)
			hud.button(panel,Rect2(36,278,588,54),"选择员工外观",func(): hud.open_modal("cast"))
		"modes":
			hud.button(panel,Rect2(36,130,588,54),"设施夜班 · 独自值守",game.start_solo)
			hud.button(panel,Rect2(36,211,588,54),"末班列车 · 快速体验",game.start_metro_demo)
			var difficulty=OptionButton.new(); difficulty.position=Vector2(36,312); difficulty.size=Vector2(588,50)
			for value in ["实习 / 18 分钟 · 2 项检修","正式 / 15 分钟 · 4—6 项检修","封楼 / 12 分钟 · 6 项检修"]: difficulty.add_item(value)
			difficulty.select(game.selected_difficulty); difficulty.item_selected.connect(func(i): game.selected_difficulty=i); panel.add_child(difficulty)
		"notice":
			_label(panel,"01  先登记，再进入。\n\n点击桌上左侧的登记簿，开始你的调查。\n\n02  先核验，再相信。\n\n留意房间里的物品，也留意它们的变化。\n\n03  别独自承担所有事。\n\n拿起电话，与同事一同值守。",Vector2(36,124),20,Color("e8e2dc"))
		"cabinet":
			_label(panel,"旧档案按照日期整齐码放。\n最近的那一份，还夹着你的书签。",Vector2(36,136),21,Color("e8e2dc"))
			hud.button(panel,Rect2(36,284,588,54),"取出最近的档案 · 继续调查",func(): game.campaign_loading.begin(true),true)
		"exit":
			_label(panel,"要结束今晚的值守吗？",Vector2(36,150),25,Color("e8e2dc"))
			hud.button(panel,Rect2(36,300,588,54),"关门离开 · 退出游戏",game.request_quit,true)

	hud.button(panel,Rect2(36,511,588,48),"返回主菜单",hud.show_menu)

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
		anomalies.reset_window()
		return
	active=game.phase in ["menu","lobby","connecting"]; visible=active
	props.set_active(active)
	horror_audio.set_active(active and game.hud.modal!="cg")
	if not active:
		tv_gallery.close(false)
		props.highlight("")
		anomalies.reset_window()
		return
	time+=delta; camera.current=true
	update_clock(time)
	var owns_focus=game.pointer.owns_focus()
	var pointer=get_viewport().get_mouse_position()
	navigation.update(delta,pointer,navigation_enabled() and owns_focus and not drawer_inspecting)
	var mouse=game.get_viewport().get_mouse_position()/game.get_viewport().get_visible_rect().size-Vector2(.5,.5)
	# Hold the viewing angle while reading a sheet or activating an object.
	if not owns_focus or page!="" or game.hud.modal!="" or transition_busy or navigation_contains(pointer) or (navigation.exploring and pointer.x/game.hud.canvas.scale.x<24): mouse=view_pointer
	if not owns_focus: select("")
	update_view(delta,mouse)
	anomalies.sync_view(camera)
	shake=maxf(0.0,shake-delta); sign_flash=maxf(0.0,sign_flash-delta)
	if shake>0: camera.position.y+=sin(time*85)*shake*.015
	if page=="" and game.phase=="menu":
		_layout_objects(delta)
		if room_interactive():
			if pointer_mode:
				var mouse_position=game.get_viewport().get_mouse_position()
				select(pointer_target(mouse_position))
			Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hover!="" else Input.CURSOR_ARROW)
		else:
			props.highlight("")
			if not tv_gallery.active: Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		if is_instance_valid(object_title):
			object_title.text="值班室侧窗" if hover=="window" else props.items[hover].title if props.items.has(hover) else SUBTITLE if navigation.exploring else ""
			hint.text=feedback if time<feedback_until else "对面的窗，刚才有人吗？" if hover=="window" else props.items[hover].hint if props.items.has(hover) else "点击文件查看 · 单击抽屉外返回主场景" if drawer_inspecting else navigation.instruction()
			var center=lerpf(510.0,300.0,1.0-navigation.openness)
			object_title.position.x=center; hint.position.x=center
	var lamp=desk_lamp; lamp.light_energy=lerpf(lamp.light_energy,DESK_LIGHT_ENERGY*(1-.045*sin(time*1.7)) if props.lamp_on else 0.0,1-exp(-delta*9))
	lighting.update(lamp.light_energy)
	update_exit_light(time,sign_flash)
	horror_audio.advance(time,exit_state,anomalies.window_event)

func update_view(delta: float,normalized_pointer: Vector2):
	if tv_gallery.active:
		tv_gallery.apply_camera(delta)
		return
	# Translation plus a wider look target gives true foreground/background
	# parallax. Exponential damping remains consistent across frame rates.
	var bounded=normalized_pointer.clamp(Vector2(-.5,-.5),Vector2(.5,.5))
	view_pointer=view_pointer.lerp(bounded,1.0-exp(-minf(delta,.05)*4.5))
	var drift=Vector3(sin(time*.14)*.045,sin(time*.19)*.015,0)
	drawer_blend=lerpf(drawer_blend,1.0 if drawer_inspecting else 0.0,1.0-exp(-minf(delta,.05)*5.5))
	var normal_position=base_camera+Vector3(view_pointer.x*.70,-view_pointer.y*.30,-.22*navigation.room_emphasis)+drift
	camera.position=to_global(normal_position.lerp(Vector3(-2.95,2.18,.55),drawer_blend))
	var aim=(focus+Vector3.LEFT*(1.25*navigation.openness)+Vector3(view_pointer.x*1.65,-view_pointer.y*.85,0)).lerp(Vector3(-2.95,.83,-.43),drawer_blend)
	camera.fov=lerpf(57.0-8.0*navigation.room_emphasis,38.0,drawer_blend)
	drawer_reading_light.light_energy=.55*drawer_blend
	camera.look_at(to_global(aim))
	camera.rotate_object_local(Vector3.FORWARD,-view_pointer.x*.008)

func set_drawer_inspection(value: bool):
	drawer_inspecting=value
	drawer_returning=not value and drawer_blend>.005
	props.set_drawer_open(value)
	select("")
	if value: navigation.set_exploring(true)

func finish_drawer_return():
	drawer_inspecting=false; drawer_returning=false; drawer_blend=0.0
	props.set_drawer_open(false,false)
	update_view(0,view_pointer)
	object_labels.reset_layout(); _layout_objects(0)

func input(event: InputEvent) -> bool:
	if not game.pointer.owns_focus(): return false
	if game.phase not in ["menu","lobby","connecting"]: return false
	if event is InputEventMouseMotion: pointer_mode=true
	if game.hud.modal!="" and event.is_action_pressed("pause"):
		game.hud.close_modal(); return true
	if tv_gallery.active: return tv_gallery.input(event)
	if page=="" and game.hud.modal=="" and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		if drawer_inspecting and drawer_blend<.995:
			set_drawer_inspection(false); game.sound.effect("door",-19.0); return true
		if drawer_returning:
			finish_drawer_return(); return true
	if game.phase in ["lobby","connecting"] and event.is_action_pressed("pause"):
		var panel=game.hud.menu_controls.get_node_or_null("NetworkPanel")
		if is_instance_valid(panel): panel.leave()
		else: game.return_menu()
		return true
	if drawer_inspecting and page=="" and game.hud.modal=="" and event.is_action_pressed("pause"):
		set_drawer_inspection(false); game.sound.effect("door",-19.0); return true
	if drawer_inspecting and page=="" and game.hud.modal=="" and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var on_document_name=false
		for key in ["identity","modes"]:
			var button=room_buttons.get(key)
			if is_instance_valid(button) and button.is_visible_in_tree() and button.get_global_rect().has_point(event.position): on_document_name=true
		if not on_document_name and not props.drawer_contains(event.position):
			set_drawer_inspection(false); game.sound.effect("door",-19.0); return true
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
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		for bank in [buttons,room_buttons]:
			for key in bank:
				if bank[key].is_visible_in_tree() and bank[key].get_global_rect().has_point(event.position): return false
		if navigation_contains(event.position): return false
		var key=pointer_target(event.position)
		if key!="": choose(key,game.hud); return true
		if not navigation.exploring:
			navigation.set_exploring(true); return true
	return false
