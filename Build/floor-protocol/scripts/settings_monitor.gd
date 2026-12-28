extends VBoxContainer
## Calibration tools and short hints sit above the animated landing. The
## material belongs to the panel surface only, never to the controls.
const Ink=preload("res://scripts/registry_skin.gd")
const Plate=preload("res://scripts/settings_skin.gd")
const Quality=preload("res://scripts/render_quality.gd")
var caption=HBoxContainer.new()
var symbol=TextureRect.new()
var copy=Label.new()
var instruments=VBoxContainer.new()
var surface=ShaderMaterial.new()
var elapsed=0.
var panel: Control
var field=false
var previous_z=0
var previous_material: Material
var game
var current=-1
var transition: Tween

func fit_panel(shell: Control,in_field: bool):
	panel=shell
	field=in_field
	previous_z=panel.z_index
	previous_material=panel.material
	recenter()
	get_viewport().size_changed.connect(recenter)
	visibility_changed.connect(recenter)
	tree_exiting.connect(restore_panel)

func restore_panel():
	if is_instance_valid(panel) and panel.material==surface:
		panel.material=previous_material
		panel.z_index=previous_z

func recenter():
	set_process(is_visible_in_tree())
	if not is_visible_in_tree():
		restore_panel()
		return
	panel.z_index=10
	panel.material=surface
	var extent=get_viewport_rect().size
	var hall=panel.get_theme_stylebox("panel")
	if hall is Plate.Landing:
		hall.width=maxf(1600.,extent.x)
		panel.queue_redraw()
	if field:
		panel.position=((extent-panel.size)*.5).round()
	else:
		# Only the title screen uses independent axis scaling. Gameplay
		# already has a square-pixel layer centered in the viewport.
		panel.pivot_offset=panel.size*.5
		panel.scale=Vector2(1440,900)/extent if game.phase in ["menu","connecting","lobby"] else Vector2.ONE
	sync_quality()

func mount(parent: Control,session):
	game=session
	name="SettingsGuide"
	surface.shader=preload("res://shaders/settings_scope.gdshader")
	custom_minimum_size.x=550
	add_theme_constant_override("separation",8)
	parent.add_child(self)
	var gap=Control.new()
	gap.size_flags_vertical=SIZE_EXPAND_FILL
	add_child(gap)
	add_child(instruments)
	add_child(caption)
	caption.add_theme_constant_override("separation",18)
	caption.custom_minimum_size.y=76
	symbol.custom_minimum_size=Vector2(40,40)
	symbol.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	symbol.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	symbol.self_modulate=Color("e43124")
	caption.add_child(symbol)
	var rule=ColorRect.new()
	rule.custom_minimum_size=Vector2(3,42)
	rule.size_flags_vertical=SIZE_SHRINK_CENTER
	rule.color=Plate.RED
	caption.add_child(rule)
	copy.size_flags_horizontal=SIZE_EXPAND_FILL
	copy.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	Ink.type(copy,Plate.bold(),23,Plate.PAPER)
	copy.add_theme_color_override("font_shadow_color",Color.BLACK)
	copy.add_theme_constant_override("shadow_offset_y",2)
	copy.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	caption.add_child(copy)

func _process(dt):
	elapsed+=dt
	surface.set_shader_parameter("elapsed",elapsed)

func grade():
	var display=game.display_settings
	surface.set_shader_parameter("grade",Vector3(game.game_brightness,display.contrast,display.saturation))

func setting(key: String):
	return Quality.value(game.graphics_quality,game.graphics_detail,key)

func sharpness(value: float):
	surface.set_shader_parameter("sharpen",value*.94)

func sync_quality():
	grade()
	var viewport=game.get_viewport()
	var forward=RenderingServer.get_current_rendering_method()=="forward_plus"
	var temporal=viewport.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2
	var spatial=viewport.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR
	surface.set_shader_parameter("render_scale",viewport.scaling_3d_scale)
	if temporal: sharpness(game.fsr2.sharpness)
	elif spatial: sharpness(1.-viewport.fsr_sharpness*.5)
	else: sharpness(0.)
	var aa=setting("aa" if forward else "msaa")
	surface.set_shader_parameter("edge_filter",.30 if temporal else [0.,.24,.40][aa])
	surface.set_shader_parameter("floor_filter",setting("filter")*.25)
	surface.set_shader_parameter("far_detail",setting("lod")*.5)
	surface.set_shader_parameter("shadow",Vector3([1.,.54,0.][game.neighborhood_shadows],[.32,.64,1.28][setting("atlas")],setting("softness")/3.))
	const EFFECTS={"ao":"occlusion","indirect":"bounce","glow":"bloom","fog":"mist"}
	for key in EFFECTS:
		surface.set_shader_parameter(EFFECTS[key],float(setting(key)) if forward else 0.)
	surface.set_shader_parameter("interference",game.horror_fx)

func page(index: int,hint: String,pages: Control):
	if current==index: return
	if current>=0:
		# Fade the ink, not the hit targets. A second switch takes over
		# immediately even if the previous stroke hasn't finished.
		if transition: transition.kill()
		transition=create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		transition.tween_property(pages,"modulate:a",1.,.17).from(.48)
		transition.tween_property(caption,"modulate:a",1.,.21).from(.32)
		game.sound.ui("tab",&"settings")
	current=index
	if index==7:
		explain("","","")
		return
	symbol.texture=Plate.Glyphs.icon(["声音","显示与亮度","操作与辅助","字幕大小","画质","街区阴影","手柄","","操作与辅助"][index])
	explain(hint,"","")

func explain(details: String,load_hint: String,subject: String):
	caption.visible=not details.is_empty()
	caption.accessibility_name=subject
	copy.text=details
	copy.accessibility_description=load_hint

func guide(control: Control,subject: String,details: String,load_hint: String=""):
	var show_hint=explain.bind(details,load_hint,subject)
	control.mouse_entered.connect(show_hint)
	control.focus_entered.connect(show_hint)
	if control.accessibility_name.is_empty(): control.accessibility_name=subject
	control.accessibility_description=details+" "+load_hint if not load_hint.is_empty() else details
	if control is OptionButton or control is HSlider:
		control.get_parent().mouse_entered.connect(show_hint)
