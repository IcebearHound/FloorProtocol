extends VBoxContainer
## Tap the existing world pass before this canvas draws its controls.
## No second camera, readback, or persistent HUD render target.
const Ink=preload("res://scripts/registry_skin.gd")
const Plate=preload("res://scripts/settings_skin.gd")
var lens=ColorRect.new()
var tag=Label.new()
var caption=HBoxContainer.new()
var subject_label=Label.new()
var copy=Label.new()
var meter=Label.new()
var instruments=VBoxContainer.new()
var elapsed=0.
var zoomed=false
var panel: Control
var field=false
var previous_z=0

func fit_panel(shell: Control,in_field: bool):
	panel=shell
	field=in_field
	previous_z=panel.z_index
	panel.z_index=10
	recenter()
	get_viewport().size_changed.connect(recenter)
	visibility_changed.connect(recenter)
	tree_exiting.connect(restore_panel)

func restore_panel():
	if is_instance_valid(panel): panel.z_index=previous_z

func recenter():
	if not is_visible_in_tree():
		restore_panel()
		return
	var extent=get_viewport_rect().size
	if field:
		panel.position=((extent-panel.size)*.5).round()
	else:
		# The legacy HUD stretches its 1440x900 canvas to fill wide screens.
		# Undo that nonuniform stretch for the receiver and its hit targets.
		panel.pivot_offset=panel.size*.5
		panel.scale=Vector2(1440,900)/extent

func mount(parent: Control):
	name="FieldMonitor"
	custom_minimum_size.x=538
	add_theme_constant_override("separation",12)
	parent.add_child(self)
	var sample=BackBufferCopy.new()
	sample.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT
	sample.z_index=-100
	add_child(sample)
	var top=HBoxContainer.new()
	# Reserve the taller FPS readout even on tabs that hide it.
	top.custom_minimum_size.y=36
	add_child(top)
	tag.text="●   实时取景"
	tag.size_flags_horizontal=SIZE_EXPAND_FILL
	Ink.type(tag,Ink.BODY,23,Plate.MINT)
	top.add_child(tag)
	Ink.type(meter,Ink.INDEX,24,Ink.INK)
	top.add_child(meter)
	lens.name="LiveView"
	lens.custom_minimum_size.y=306
	lens.material=ShaderMaterial.new()
	lens.material.shader=preload("res://shaders/settings_scope.gdshader")
	var bezel=PanelContainer.new()
	var trim=Plate.Console.new()
	trim.set_content_margin_all(14.)
	bezel.add_theme_stylebox_override("panel",trim)
	add_child(bezel)
	bezel.add_child(lens)
	var inspect=Button.new()
	inspect.name="InspectDetail"
	inspect.text="放大"
	inspect.accessibility_name="切换取景放大"
	inspect.toggle_mode=true
	Plate.button(inspect)
	inspect.add_theme_font_size_override("font_size",22)
	inspect.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	lens.add_child(inspect)
	inspect.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	inspect.offset_left=-100; inspect.offset_right=-12; inspect.offset_top=-60; inspect.offset_bottom=-12
	inspect.toggled.connect(func(on):
		zoomed=on
		inspect.text="还原" if on else "放大"
		frame())
	lens.resized.connect(frame)
	visibility_changed.connect(sync)
	sync()
	add_child(instruments)
	Ink.type(subject_label,Ink.BODY,28,Plate.AMBER)
	add_child(caption)
	subject_label.size_flags_horizontal=SIZE_EXPAND_FILL
	caption.add_child(subject_label)
	copy.size_flags_vertical=SIZE_EXPAND_FILL
	copy.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	Ink.type(copy,Ink.BODY,22,Ink.INK)
	copy.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	copy.add_theme_constant_override("line_spacing",4)
	add_child(copy)

func sync():
	set_process(is_visible_in_tree())
	if is_visible_in_tree(): frame()

func _process(dt):
	elapsed+=dt
	if elapsed>.35:
		elapsed=0.
		frame()

func frame():
	if not is_inside_tree() or lens.size.x<1: return
	var view=get_viewport()
	# With canvas_items stretch the window is the 3D output. ViewportTexture
	# size also applies the UI stretch, counting it twice at non-design sizes.
	var resolution=Vector2(view.size)
	if resolution.x<1 or resolution.y<1: return
	var aspect=(get_global_transform_with_canvas().get_scale()*lens.size).aspect()/resolution.aspect()
	var region=Vector2(minf(aspect,1.),minf(1./aspect,1.))
	lens.material.set_shader_parameter("region",region*(.32 if zoomed else 1.))
	var internal=Vector2i(resolution*view.scaling_3d_scale)
	meter.text="3D   %d × %d     /     %d FPS"%[internal.x,internal.y,Engine.get_frames_per_second()]

func page(index: int,hint: String):
	meter.visible=index in [1,4,5]
	explain(hint,"",["混音试听","亮度校准","","字幕预览","画质预设","街区阴影"][index])

func explain(details: String,load_hint: String,subject: String):
	subject_label.text=subject
	subject_label.visible=not subject.is_empty()
	copy.visible=not details.is_empty()
	tag.text="●   "+("实时取景" if load_hint.is_empty() else load_hint)
	copy.text=details

func guide(control: Control,subject: String,details: String,load_hint: String=""):
	var show_hint=explain.bind(details,load_hint,subject)
	control.mouse_entered.connect(show_hint)
	control.focus_entered.connect(show_hint)
	if control.accessibility_name.is_empty(): control.accessibility_name=subject
	control.accessibility_description=details
	if control is OptionButton or control is HSlider:
		control.get_parent().mouse_entered.connect(show_hint)
