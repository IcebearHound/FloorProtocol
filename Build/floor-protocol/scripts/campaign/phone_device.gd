extends Control
## A lit, three-dimensional handset behind native Controls (keeps IME, focus and drag/drop).
const HANDSET="res://assets/prepared/handset.scn"
const SIZE=Vector2(580,880)
const SCREEN=Rect2(54,130,472,652)
var phone
var panel: Control
var screen_background: Panel
var raised=false
var motion: Tween
var status: Label
var clock_label: Label
var signal_label: Control
var clock_tap: Button
var network_tap: Button
var battery_tap: Button
var island: Control
var viewport: SubViewport
var handset: Node3D
var rest=Vector2.ZERO
var lift=1.0
var last_bounds=Vector2.ZERO

func _draw():
	var shade=StyleBoxFlat.new(); shade.bg_color=Color("000000bb")
	shade.set_corner_radius_all(59); shade.shadow_size=30; shade.shadow_color=Color("00000096")
	draw_style_box(shade,Rect2(37,32,506,824))

func setup(owner_phone):
	phone=owner_phone; panel=phone.c.panel; name="PhysicalPhone"
	mouse_filter=Control.MOUSE_FILTER_IGNORE; size=SIZE; pivot_offset=SIZE*.5
	var render=SubViewportContainer.new(); render.mouse_filter=Control.MOUSE_FILTER_IGNORE; render.size=SIZE; add_child(render)
	viewport=SubViewport.new(); viewport.size=Vector2i(SIZE); preload("res://scripts/render_quality.gd").closeup(viewport,Viewport.MSAA_2X); viewport.own_world_3d=true; viewport.transparent_bg=true; viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED; render.add_child(viewport)
	handset=Node3D.new(); handset.name="HandsetBody"; viewport.add_child(handset)
	build_handset(handset)
	var camera=Camera3D.new(); camera.projection=Camera3D.PROJECTION_ORTHOGONAL; camera.size=8.8; camera.position=Vector3(0,0,12); viewport.add_child(camera)
	var environment=Environment.new(); environment.background_mode=Environment.BG_COLOR; environment.background_color=Color(0,0,0,0); environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; environment.ambient_light_color=Color("bac7df"); environment.ambient_light_energy=.65; camera.environment=environment
	var light=DirectionalLight3D.new(); light.rotation_degrees=Vector3(-25,-35,0); light.light_energy=1.5; viewport.add_child(light)
	# Native 2D surface shares the app's exact color and brightness; the
	# handset's prebuilt 3D glass remains below it during the pickup animation.
	screen_background=Panel.new(); screen_background.name="PhoneScreenBackground"; screen_background.position=Vector2(48,45); screen_background.size=Vector2(484,790); screen_background.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var screen_style=StyleBoxFlat.new(); screen_style.bg_color=preload("res://scripts/campaign/phone_glass_theme.gd").BACKGROUND; screen_style.set_corner_radius_all(32); screen_style.anti_aliasing=true
	screen_background.add_theme_stylebox_override("panel",screen_style); add_child(screen_background)
	clock_label=Label.new(); clock_label.position=Vector2(88,74); clock_label.size=Vector2(84,26); clock_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; add_child(clock_label)
	signal_label=preload("res://scripts/campaign/phone_status.gd").new(); signal_label.phone=phone; signal_label.position=Vector2(390,74); add_child(signal_label)
	island=preload("res://scripts/campaign/phone_island.gd").new(); island.phone=phone; island.position=Vector2(192,68); island.z_index=3; add_child(island)
	var time_font=SystemFont.new(); time_font.font_names=PackedStringArray(["Arial"]); time_font.font_weight=600; clock_label.add_theme_font_override("font",time_font)
	clock_label.add_theme_font_size_override("font_size",18); clock_label.add_theme_color_override("font_color",Color("e8f4ff")); clock_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	clock_tap=status_key("PhoneClock",76,85,clock_pressed)
	network_tap=status_key("PhoneSignal",380,75,phone.settings.navigate.bind("network"))
	battery_tap=status_key("PhoneBattery",456,50,phone.settings.navigate.bind("battery"))
	for key in [network_tap,battery_tap]:
		key.mouse_entered.connect(func():
			key.tooltip_text=("电池设置" if key==battery_tap else "网络与连接")+"\n"+signal_label.tooltip_text)
	var home=Button.new(); home.name="PhoneHomeGesture"; home.position=Vector2(215,790); home.size=Vector2(150,32); home.flat=true; home.tooltip_text="返回主屏幕"; home.pressed.connect(func(): phone.open("home")); add_child(home)
	var gesture=StyleBoxFlat.new(); gesture.bg_color=Color("e1e3e6"); gesture.set_corner_radius_all(3)
	home.draw.connect(func():home.draw_style_box(gesture,Rect2(9,15,132,5)))
	var power=Button.new(); power.position=Vector2(548,200); power.size=Vector2(25,90); power.flat=true; power.tooltip_text="收起手机 · Tab / Esc"; power.pressed.connect(phone.c.close_panel); add_child(power)
	hide()

func status_key(id: String,x: int,width: int,action: Callable) -> Button:
	var key=Button.new()
	key.name=id
	key.position=Vector2(x,64)
	key.size=Vector2(width,44)
	key.focus_mode=Control.FOCUS_NONE
	key.flat=true
	key.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var hover=StyleBoxFlat.new()
	hover.bg_color=Color("a2d7ff18"); hover.set_corner_radius_all(18)
	key.add_theme_stylebox_override("hover",hover)
	key.add_theme_stylebox_override("pressed",hover)
	key.accessibility_name="电池设置" if id=="PhoneBattery" else "网络与连接" if id=="PhoneSignal" else "回到顶部"
	key.pressed.connect(func():
		if raised and phone.c.modal_key=="handbook" and phone.c.panel.visible: action.call())
	add_child(key)
	return key

func clock_pressed():
	if phone.c.handbook.page=="home":
		phone.open("notifications")
		return
	var scroll=phone.c.panel_body.get_parent()
	if phone.c.handbook.page=="juxin":
		if phone.juxin.close_tools(): return
		if is_instance_valid(phone.apps.chat_body):
			scroll=phone.apps.chat_scroll
			if scroll.scroll_vertical>0: phone.apps.jump.show()
	elif phone.c.handbook.page=="shop" and is_instance_valid(phone.apps.market_shelf):
		phone.apps.market_shelf.viewport.scroll_vertical=0
	scroll.scroll_vertical=0

static func material(color: Color,metallic: float=0.0) -> StandardMaterial3D:
	var mat=StandardMaterial3D.new(); mat.albedo_color=color; mat.metallic=metallic; mat.roughness=.28; return mat

static func block(parent: Node3D,at: Vector3,dimensions: Vector3,mat: Material) -> MeshInstance3D:
	var node=MeshInstance3D.new(); var mesh=BoxMesh.new(); mesh.size=dimensions; node.mesh=mesh; node.material_override=mat; node.position=at; parent.add_child(node); return node

static func rounded(parent: Node3D,dimensions: Vector3,radius: float,at: Vector3,mat: Material):
	var ring=PackedVector2Array()
	for corner in range(4):
		var center=Vector2(1 if corner in [0,3] else -1,1 if corner in [0,1] else -1)*(Vector2(dimensions.x,dimensions.y)*.5-Vector2.ONE*radius)
		for step in range(9):
			var angle=(float(corner)*90+float(step)*90/8)*PI/180
			ring.append(center+Vector2(cos(angle),sin(angle))*radius)
	var surface=SurfaceTool.new(); surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(ring.size()):
		var a=ring[i]; var b=ring[(i+1)%ring.size()]
		for vertex in [Vector3(0,0,dimensions.z*.5),Vector3(a.x,a.y,dimensions.z*.5),Vector3(b.x,b.y,dimensions.z*.5),Vector3(a.x,a.y,-dimensions.z*.5),Vector3(b.x,b.y,dimensions.z*.5),Vector3(a.x,a.y,dimensions.z*.5),Vector3(a.x,a.y,-dimensions.z*.5),Vector3(b.x,b.y,-dimensions.z*.5),Vector3(b.x,b.y,dimensions.z*.5)]: surface.add_vertex(vertex)
	surface.generate_normals(); var node=MeshInstance3D.new(); node.mesh=surface.commit(); node.material_override=mat; node.position=at; parent.add_child(node)

static func build_handset(parent: Node3D):
	if ResourceLoader.exists(HANDSET):
		var packed=load(HANDSET).instantiate()
		for child in packed.get_children():
			child.owner=null; packed.remove_child(child); parent.add_child(child)
		packed.free(); return
	generate_handset(parent)

static func generate_handset(parent: Node3D):
	preload("res://scripts/campaign/handset_mesh.gd").new().build(parent)

enum Display { SLEEP, STANDBY, CODE, CHARGE, WORK_ORDER, CALL, HOME, TETHER }
const BODY_SCALE=.028

static func set_display(body: Node3D,mode: int,level: float=0.):
	var pixels=body.get_node("HandsetOLED") as MeshInstance3D
	var surface=pixels.material_override as ShaderMaterial
	surface.set_shader_parameter("mode",mode)
	if mode in [Display.STANDBY,Display.HOME,Display.CALL]:
		surface.set_shader_parameter("courtyard",preload("res://assets/last_landing/courtyard.png"))
		surface.set_shader_parameter("upstairs",preload("res://assets/last_landing/upstairs.png"))
	surface.set_shader_parameter("charge",clampf(level*.01,0.,1.))

static func build_portable(holder: Node3D,code_name: String) -> MeshInstance3D:
	var body=Node3D.new(); body.name="PhoneShell"
	body.scale=Vector3.ONE*BODY_SCALE; holder.add_child(body)
	build_handset(body)
	var clock=Label3D.new(); clock.name="StandbyClock"
	clock.font=preload("res://scripts/registry_skin.gd").INDEX
	clock.font_size=120; clock.outline_size=0; clock.pixel_size=.0081
	clock.position=Vector3(0,2.28,.264)
	clock.double_sided=false; clock.modulate=Color("fff5e9")
	body.add_child(clock)
	# Keep the scanner's optical bounds. No QR means no extra square of
	# geometry in front of the actual lock screen.
	var code=MeshInstance3D.new(); code.name=code_name
	var quad=QuadMesh.new(); quad.size=Vector2(.118,.118)
	code.mesh=quad; code.position=Vector3(0,.025,.0085)
	var ink=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	code.material_override=ink; code.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	code.hide(); holder.add_child(code)
	return code

# Same little print in the hand, the open phone and the bag. Count the
# nights from the replicated day, not the local clock or the number of loads.
static func sync_print(body: Node3D,view: Dictionary) -> bool:
	var floors=0 if view.get("five_day",{}).is_empty() else clampi(int(view.get("day",1))-1,0,4)
	if body.get_meta("dark_floors",-1)==floors: return false
	body.set_meta("dark_floors",floors)
	body.get_node("HandsetOLED").material_override.set_shader_parameter("dark_floors",floors)
	return true

enum Link { OFFLINE, LOCAL, WIFI, CELL }
static func wireless_state(power,id: int) -> int:
	if power.wifi_online(id): return Link.WIFI
	if power.cellular_online(id): return Link.CELL
	return Link.LOCAL if power.wifi_connected(id) else Link.OFFLINE

# Portable phones can be seen in more than one rig. Avoid querying house
# coverage for every handset every frame. Power and the clock stay immediate.
static func sync_status(body: Node3D,power,id: int,force: bool) -> bool:
	var now=Time.get_ticks_msec()
	if not force and body.get_meta("signal_at",0)>now: return false
	body.set_meta("signal_at",now+225)
	var wireless=wireless_state(power,id)
	var source=power.state(id).get("source","")
	var stage=2 if not source.is_empty() else (1 if power.preference("low_power",id) else 0)
	var status=Vector2i(wireless,stage)
	if body.get_meta("phone_status",Vector2i(-1,-1))==status: return false
	body.set_meta("phone_status",status)
	var ink=body.get_node("HandsetOLED").material_override
	ink.set_shader_parameter("wireless",wireless)
	ink.set_shader_parameter("power_stage",stage)
	return true

static func sync_portable(code: MeshInstance3D,chapter,id: int,payload: String) -> bool:
	var body=code.get_parent().get_node("PhoneShell")
	var clock=body.get_node("StandbyClock") as Label3D
	var level=chapter.phone_power.shown_percent(id)
	var mode=Display.CODE if not payload.is_empty() else (Display.STANDBY if level>0 else Display.SLEEP)
	var dirty=body.get_meta("mode",-1)!=mode or body.get_meta("battery",-1)!=level
	if dirty:
		body.set_meta("mode",mode); body.set_meta("battery",level)
		clock.visible=mode==Display.STANDBY
		set_display(body,mode,level)
	if mode==Display.STANDBY:
		var now=chapter.handbook.phone.time_text()
		if clock.text!=now:
			clock.text=now
			dirty=true
		if sync_print(body,chapter.public): dirty=true
		if sync_status(body,chapter.phone_power,id,dirty): dirty=true
	if code.get_meta("payload","")!=payload:
		code.set_meta("payload",payload)
		code.material_override.albedo_texture=chapter.social.QR.texture(payload) if not payload.is_empty() else null
		code.visible=not payload.is_empty()
		dirty=true
	return dirty

func present(animate: bool):
	# A new page, a message, or an authoritative power update can repaint
	# the native app before the hand stops. Do not finish the pickup early.
	var ongoing=motion and motion.is_running()
	var refresh=not animate and raised and ongoing
	var start=lift if ongoing and visible else 0.0
	if motion and not refresh: motion.kill()
	var home=phone.c.handbook.page=="home" and phone.c.phone_power.level()>0
	network_tap.visible=home; battery_tap.visible=home
	clock_tap.visible=phone.c.handbook.page not in ["lock","setup","call","scan"] and phone.c.phone_power.level()>0
	clock_tap.tooltip_text="通知中心" if home else "回到顶部"
	clock_tap.accessibility_name=clock_tap.tooltip_text
	set_display(handset,Display.HOME if home else Display.SLEEP)
	var background=screen_background.get_theme_stylebox("panel")
	background.bg_color=Color(0,0,0,.08) if home else preload("res://scripts/campaign/phone_glass_theme.gd").BACKGROUND
	if home:
		sync_print(handset,phone.c.public)
		var clear=panel.get_theme_stylebox("panel").duplicate()
		clear.bg_color=Color.TRANSPARENT
		panel.add_theme_stylebox_override("panel",clear)
	raised=true; modulate.a=1; show()
	if refresh:
		place_on_glass(lift)
		return
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS if animate else SubViewport.UPDATE_ONCE
	place_on_glass(start if animate else 1.0)
	if animate:
		var raise_time=preload("res://scripts/held_item_state.gd").LOWER_TIME+preload("res://scripts/held_item_state.gd").RAISE_TIME
		motion=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		motion.tween_method(place_on_glass,start,1.0,raise_time*(1.-start))
		motion.tween_callback(func(): viewport.render_target_update_mode=SubViewport.UPDATE_ONCE)

# Tweens run after _process. The handset and the sibling native app must
# move in a single step, even on a long frame or when reopening mid-stow.
func place_on_glass(amount: float):
	lift=amount
	last_bounds=get_parent().size
	var factor=minf(1.0,minf((last_bounds.y-12.)/SIZE.y,(last_bounds.x-20.)/SIZE.x))
	scale=Vector2.ONE*factor
	rest=(last_bounds-SIZE*factor)*.5
	# Leave room for the live caption beside a call.
	if phone.c.handbook.page=="call": rest.x=maxf(10.,last_bounds.x-SIZE.x*factor-52.)
	var remaining=1.-amount
	position=rest-pivot_offset*(1.-factor)+Vector2(90,last_bounds.y*.85)*remaining
	rotation=.14*remaining
	handset.rotation.y=-.08*remaining
	if raised: sync_panel()

func dismiss(animate: bool=true):
	if not raised:
		# A field action may replace a handset halfway through stowing it.
		if not animate and visible:
			if motion: motion.kill()
			hide(); viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
		return
	raised=false; panel.scale=Vector2.ONE; panel.rotation=0
	if motion: motion.kill()
	if not animate: hide(); viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED; return
	# Reverse from the hand's actual position. During stow the shared
	# panel can already belong to another interaction.
	motion=create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	motion.tween_method(place_on_glass,lift,0.,.22*lift)
	motion.tween_callback(func(): hide(); viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED)

func sync_panel():
	screen_background.modulate=panel.modulate
	panel.scale=scale; panel.rotation=rotation; panel.pivot_offset=Vector2.ZERO
	panel.position=get_transform()*SCREEN.position; panel.size=SCREEN.size; panel.custom_minimum_size=Vector2.ZERO

func _process(_delta):
	if raised:
		if last_bounds!=get_parent().size: place_on_glass(lift)
		else: screen_background.modulate=panel.modulate
		clock_label.text=phone.time_text()
