extends Panel
## One inspection surface. Only the currently examined prop has a model,
## in its own world, using the exact meshes handed to the player's rig.
signal request_lens(enabled: bool)
const Docs=preload("res://scripts/story_document_model.gd")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const Props=preload("res://scripts/held_prop_factory.gd")
const Text=preload("res://scripts/registry_skin.gd")
# The lens is a separate 3D world. Inspection copies never own a gameplay
# body or consume a carried stack; documents keep their live printed face.
const TASKS=["window_boards","replacement_glass","dirty_sheet","cloth","alley_module","contaminated_parcel","dirty_canvas"]
const MODELS=["flashlight","water","battery","parts","repair_pliers","powerbank","camera","radio","tester","wedge","well_bypass","portable_power","well_toolbox","evac_toolbox","fixed_alarm","strap","hatch_bar","hatch_brace","repair_stock","water_cargo","medical_kit","clinic_crate","care_kit","care_water","care_dressing","parcel","pizza","defibrillator","bandage","medicine","phone"]+preload("res://scripts/campaign/counter_meals.gd").MENU+TASKS+["revival","spiderbot","aid","lure","detector","tool","fuse"]
const MAT=Color("1f3131")
var surface: SubViewport
var rig: Node3D
var spin: Node3D
var camera: Camera3D
var art=TextureRect.new()
var current=""
var turning=false
var pointer=Vector2.ZERO
var yaw=0.
var pitch=0.
var bounds: AABB
var module_number=0
var enlarged=false
var lens: Button
var toolbar=HBoxContainer.new()
var legend=HBoxContainer.new()
var item_name=Label.new()
var close_lens: Button
var more: Button
var less: Button
var power: Button
var initial_pose=Vector2.ZERO
var magnification=1.
var offset=Vector2.ZERO
var pulling=false
var moved=0.
var paper_record=[]

func _init():
	name="InventoryInspectionArt"
	clip_contents=true
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	art.name="SelectedItemArt"
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.offset_top=15; art.offset_bottom=-15
	lens=tool_button(self,"InspectItem","查看","fit",func():request_lens.emit(true))
	lens.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	lens.grow_horizontal=Control.GROW_DIRECTION_BEGIN
	lens.offset_top=9; lens.offset_right=-9; lens.offset_left=-90; lens.offset_bottom=45
	tools()
	lens.hide(); toolbar.hide(); legend.hide()
	visibility_changed.connect(func():
		turning=false; pulling=false
		if is_instance_valid(surface): surface.render_target_update_mode=SubViewport.UPDATE_ONCE if is_visible_in_tree() else SubViewport.UPDATE_DISABLED)

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),MAT)
	var grid=Color("74979023")
	for x in range(0,ceili(size.x),20): draw_line(Vector2(x,0),Vector2(x,size.y),grid)
	for y in range(0,ceili(size.y),20): draw_line(Vector2(0,y),Vector2(size.x,y),grid)
	for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.ONE]:
		var signv=Vector2.ONE-2*corner
		var a=size*corner+signv*8
		for dir in [Vector2.RIGHT,Vector2.DOWN]:
			draw_line(a,a+signv*dir*14,Color("94b8a8"),2.)
	if is_instance_valid(rig) and not enlarged:
		var base=Vector2(size.x*.5,size.y-18)
		draw_rect(Rect2(base-Vector2(51,12),Vector2(102,24)),Color("112020dd"))
		draw_arc(base-Vector2(31,0),7,-.55,4.6,20,Color("a2cebb"),1.5,true)
		draw_polyline(PackedVector2Array([base-Vector2(36,10),base-Vector2(31,7),base-Vector2(35,3)]),Color("a2cebb"),1.4,true)
		draw_string(Text.BODY,base+Vector2(-16,5),"拖动旋转",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("c1d9cb"))

func stage():
	surface=SubViewport.new()
	surface.size=Vector2i(520,344)
	surface.own_world_3d=true; surface.transparent_bg=true
	surface.render_target_update_mode=SubViewport.UPDATE_DISABLED
	preload("res://scripts/render_quality.gd").closeup(surface,Viewport.MSAA_2X)
	add_child(surface)
	camera=Camera3D.new(); surface.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.position=Vector3(0,0,3)
	var world=Environment.new()
	world.background_mode=Environment.BG_COLOR
	world.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	world.ambient_light_color=Color("d6dcdf"); world.ambient_light_energy=.64
	camera.environment=world
	for lamp in [[Vector3(-38,-30,0),Color("ffe6c8"),1.65],[Vector3(-24,152,0),Color("94dfef"),2.15]]:
		var light=DirectionalLight3D.new()
		light.rotation_degrees=lamp[0]; light.light_color=lamp[1]; light.light_energy=lamp[2]
		surface.add_child(light)
	spin=Node3D.new(); surface.add_child(spin)

func examine(chapter,item: String,texture: Texture2D,number:=0):
	if item==current and number==module_number: return
	module_number=number
	turning=false
	current=item
	if is_instance_valid(rig):
		rig.free(); rig=null
		surface.render_target_update_mode=SubViewport.UPDATE_DISABLED
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape=Control.CURSOR_ARROW
	art.offset_bottom=-15
	art.texture=texture
	queue_redraw()
	lens.visible=item in MODELS or Docs.supports(item)
	if not lens.visible: return
	if surface==null: stage()
	var library=chapter.game.world.library
	if item=="window_boards":
		var kit=preload("res://scripts/campaign/five_day_emergency_boards.gd")
		var measured=chapter.five_day.window.emergency.length if chapter is Node else chapter.board_length
		rig=kit.inspection(library,measured)
	elif item=="well_bypass":
		rig=preload("res://scripts/campaign/five_day_assets.gd").instantiate("bypass_module")
		rig.get_node("ModuleID").text=("BP-%d"%number if number in [1,2,3] else "")+"\n24V"
		preload("res://scripts/campaign/five_day_bp_face.gd").install(rig)
	else:
		rig=Props.create(item,library)
	paper_record=[]
	if Docs.supports(item) and chapter is Node: update_paper(chapter)
	if item=="phone" and chapter is Node: update_phone(chapter)
	if item=="powerbank" and chapter is Node: update_bank(chapter)
	if item=="portable_power" and chapter is Node: update_power(chapter)
	bounds=library.bounds(rig)
	rig.position-=bounds.get_center()
	bounds.position=-bounds.size*.5
	spin.add_child(rig)
	yaw=.59; pitch=.44
	match item:
		"flashlight","strap": yaw=1.15
		"parts","pizza": pitch=.95
		"parcel": yaw=.19; pitch=1.11
		"repair_stock": yaw=.38; pitch=.33
		"portable_power": yaw=PI-.36; pitch=.26
		"medical_kit","care_kit": yaw=.36; pitch=.23
		"care_dressing": yaw=.15; pitch=1.21
		"bandage": yaw=.33; pitch=.62
		"medicine": yaw=.56; pitch=.27
		"defibrillator": yaw=.21; pitch=1.13
		"repair_pliers": pitch=1.23; yaw=1.02
		"tester": pitch=1.05; yaw=.78
		"wedge": yaw=1.01
		"food","noodle_soup","curry","dumplings": yaw=.18; pitch=.8
		"bread","sandwich": yaw=.27; pitch=.54
		"powerbank": yaw=-.383; pitch=.243
		"phone": yaw=-.36; pitch=.16
		"replacement_glass": yaw=-.33; pitch=.28
		"window_boards": yaw=1.05; pitch=.67
		"dirty_sheet","cloth","dirty_canvas","aid","revival": yaw=.25; pitch=.99
		"contaminated_parcel": yaw=.53; pitch=.45
		"water_cargo": yaw=.44; pitch=.39
		"alley_module": yaw=.31; pitch=.69
		"detector","tool","lure": yaw=.19; pitch=.9
		"radio": yaw=.34; pitch=.25
		"well_bypass": yaw=.32; pitch=.68
	if Docs.supports(item): yaw=-.13; pitch=.075
	initial_pose=Vector2(yaw,pitch)
	reset_lens()
	art.offset_bottom=-32
	art.texture=surface.get_texture()
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_DRAG

func update_bank(chapter):
	if preload("res://scripts/powerbank_model.gd").readout(rig,chapter.phone_power,0):
		surface.render_target_update_mode=SubViewport.UPDATE_ONCE

func update_power(chapter):
	var face=rig.get_child(0)
	var before=face.get_meta("meter",-1)
	preload("res://scripts/campaign/five_day_charge_panel.gd").readout(face,chapter.public)
	if before!=face.get_meta("meter",-1):
		surface.render_target_update_mode=SubViewport.UPDATE_ONCE

func update_phone(chapter):
	var code=rig.get_node("PhoneItemScreen")
	var body=rig.get_node("PhoneShell")
	var clock=body.get_node("StandbyClock")
	var state=[clock.text,clock.visible,body.get_meta("battery",-1)]
	preload("res://scripts/campaign/phone_device.gd").sync_portable(code,chapter,chapter.game.multiplayer.get_unique_id(),"")
	if state!=[clock.text,clock.visible,body.get_meta("battery",-1)]:
		surface.render_target_update_mode=SubViewport.UPDATE_ONCE

func update_paper(chapter):
	var f=chapter.public.get("five_day",{})
	var fields=[f.get("codes",{}).get("section",""),f.get("items",{}).get("plate_rubbing",false)]
	if current in ["medical_card","medical_record"]: fields.append(f.get("world",{}).get("medical_care",{}).get("record",{}))
	if fields==paper_record: return
	paper_record=fields.duplicate(true)
	Docs.update(rig,chapter.public)
	surface.render_target_update_mode=SubViewport.UPDATE_ONCE

func tool_button(parent: Control,id: String,title: String,symbol: String,action: Callable) -> Button:
	var key=Button.new()
	key.name=id; key.text=title; key.accessibility_name=title
	key.custom_minimum_size=Vector2(42,36)
	key.add_theme_font_override("font",Text.BODY); key.add_theme_font_size_override("font_size",16)
	if not symbol.is_empty(): Signs.decorate(key,symbol,18)
	key.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	key.pressed.connect(action); parent.add_child(key)
	return key

func tools():
	add_child(toolbar); toolbar.name="InspectTools"
	toolbar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	toolbar.offset_top=12; toolbar.offset_left=14; toolbar.offset_right=-14
	toolbar.add_theme_constant_override("separation",9)
	close_lens=tool_button(toolbar,"InspectReturn","返回背包","",func():request_lens.emit(false))
	item_name.add_theme_font_override("font",Text.BODY)
	item_name.add_theme_font_size_override("font_size",21)
	item_name.add_theme_color_override("font_color",Color("ffda9c"))
	item_name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	item_name.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	toolbar.add_child(item_name)
	less=tool_button(toolbar,"InspectSmaller","","minus",func():zoom_by(.8))
	less.accessibility_name="缩小"
	power=tool_button(toolbar,"InspectReset","复位","",reset_lens)
	power.custom_minimum_size.x=122
	more=tool_button(toolbar,"InspectLarger","","plus",func():zoom_by(1.25))
	more.accessibility_name="放大"
	add_child(legend); legend.name="InspectLegend"
	legend.mouse_filter=MOUSE_FILTER_IGNORE
	legend.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	legend.offset_bottom=-10; legend.offset_top=-40
	legend.alignment=BoxContainer.ALIGNMENT_CENTER
	legend.add_theme_constant_override("separation",8)
	for row in [["LMB","旋转"],["RMB","放大后平移"],["滚轮","缩放"]]:
		legend.add_child(preload("res://scripts/action_ui.gd").keycap(row[0]))
		var hint=Label.new(); hint.text=row[1]; hint.add_theme_font_size_override("font_size",16)
		hint.add_theme_color_override("font_color",Color("cbe3d9")); legend.add_child(hint)
		if row[0]!="滚轮":
			var space=Control.new(); space.custom_minimum_size.x=17; legend.add_child(space)

func focus_on(value: bool,title: String):
	enlarged=value
	turning=false; pulling=false
	item_name.text=title
	lens.visible=not value; toolbar.visible=value; legend.visible=value
	art.offset_top=52 if value else 15; art.offset_bottom=-42 if value else -32
	mouse_force_pass_scroll_events=not value
	surface.size=Vector2i(1536,792) if value else Vector2i(520,344)
	reset_lens()
	if value: close_lens.grab_focus()
	else: lens.grab_focus()
	queue_redraw()

func reset_lens():
	yaw=initial_pose.x; pitch=initial_pose.y
	if enlarged and Docs.supports(current): yaw=0.; pitch=0.
	magnification=1.; offset=Vector2.ZERO
	pose()

func pose():
	spin.basis=Basis(Vector3.RIGHT,pitch)*Basis(Vector3.UP,yaw)
	var projected=spin.transform*bounds
	var aspect=float(surface.size.x)/surface.size.y
	var fit=maxf(bounds.size.length()*.65,maxf(projected.size.y,projected.size.x/aspect)*1.09)
	camera.size=fit/magnification
	var limit=maxf(0.,(fit-camera.size)*.53)
	offset=offset.clamp(Vector2(-limit,-limit),Vector2(limit,limit))
	camera.position=Vector3(offset.x,offset.y,3.)
	if enlarged:
		power.text="复位   %d%%"%roundi(magnification*100)
		less.disabled=is_equal_approx(magnification,1.)
		more.disabled=is_equal_approx(magnification,3.5)
	surface.render_target_update_mode=SubViewport.UPDATE_ONCE

func screen_delta(pixels: Vector2) -> Vector2:
	var height=minf(art.size.y,art.size.x*surface.size.y/surface.size.x)
	return Vector2(pixels.x,-pixels.y)*camera.size/maxf(1.,height)

func zoom_by(scale_by: float,delta:=Vector2.ZERO):
	var to=clampf(magnification*scale_by,1.,3.5)
	offset+=screen_delta(delta)*(1.-magnification/to)
	magnification=to
	pose()

func _gui_input(event: InputEvent):
	if not is_instance_valid(rig): return
	if event is InputEventMouseButton:
		var button=event.button_index
		if enlarged and button in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if event.pressed: zoom_by(1.25 if button==MOUSE_BUTTON_WHEEL_UP else .8,event.position-art.get_rect().get_center())
			accept_event()
		elif button==MOUSE_BUTTON_LEFT:
			var inspect=turning and not event.pressed and not enlarged and moved<6. and Rect2(Vector2.ZERO,size).has_point(event.position)
			turning=event.pressed; pointer=event.position; moved=0.
			accept_event()
			if inspect: request_lens.emit(true)
		elif enlarged and button==MOUSE_BUTTON_RIGHT:
			pulling=event.pressed; pointer=event.position
			accept_event()
	elif event is InputEventMouseMotion and (turning or pulling):
		var delta=event.position-pointer
		pointer=event.position; moved+=delta.length()
		if pulling: offset-=screen_delta(delta)
		elif moved>=6.:
			var speed=.009 if enlarged else .019
			yaw+=delta.x*speed; pitch=clampf(pitch+delta.y*speed,-1.5,1.5)
		pose()
		accept_event()
