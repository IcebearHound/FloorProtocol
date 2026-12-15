extends Panel
## One inspection surface. Only the currently examined prop has a model,
## in its own world, using the exact meshes handed to the player's rig.
const Props=preload("res://scripts/held_prop_factory.gd")
const Text=preload("res://scripts/registry_skin.gd")
const MODELS=["flashlight","water","battery","parts","repair_pliers","powerbank","camera","radio","tester","wedge","well_bypass","portable_power","well_toolbox","evac_toolbox","fixed_alarm","strap","hatch_bar","hatch_brace","repair_stock","water_cargo","medical_kit","clinic_crate","care_kit","care_water","care_dressing","parcel","pizza","defibrillator","bandage","medicine","phone"]+preload("res://scripts/campaign/counter_meals.gd").MENU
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
	visibility_changed.connect(func():
		turning=false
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
	if is_instance_valid(rig):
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
	surface.msaa_3d=Viewport.MSAA_2X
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
	if item not in MODELS: return
	if surface==null: stage()
	var library=chapter.game.world.library
	if item=="well_bypass":
		rig=preload("res://scripts/campaign/five_day_assets.gd").instantiate("bypass_module")
		rig.get_node("ModuleID").text=("BP-%d"%number if number in [1,2,3] else "")+"\n24V"
		preload("res://scripts/campaign/five_day_bp_face.gd").install(rig)
	else:
		rig=Props.create(item,library)
	if item=="radio": retract_aerial(rig)
	if item=="phone" and chapter is Node: update_phone(chapter)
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
		"defibrillator": yaw=.21; pitch=1.13
		"repair_pliers": pitch=1.23; yaw=1.02
		"tester": pitch=1.05; yaw=.78
		"wedge": yaw=1.01
		"food","noodle_soup","curry","dumplings": yaw=.18; pitch=.8
		"bread","sandwich": yaw=.27; pitch=.54
		"phone": yaw=-.36; pitch=.16
		"radio": yaw=.34; pitch=.25
		"well_bypass": yaw=.32; pitch=.68
	pose()
	art.offset_bottom=-32
	art.texture=surface.get_texture()
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_DRAG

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

# The pack carries the radio with its telescoping antenna stowed. Alter a
# private copy of the single OBJ surface; leave the deployed radio untouched.
func retract_aerial(holder: Node3D):
	var body=holder.find_child("IndexedModel",true,false) as MeshInstance3D
	var arrays=body.mesh.surface_get_arrays(0)
	var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		if points[i].y>.14: points[i].y=.14+(points[i].y-.14)*.055
	arrays[Mesh.ARRAY_VERTEX]=points
	var folded=ArrayMesh.new()
	folded.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	body.mesh=folded

func pose():
	spin.basis=Basis(Vector3.RIGHT,pitch)*Basis(Vector3.UP,yaw)
	var projected=spin.transform*bounds
	camera.size=maxf(bounds.size.length()*.65,maxf(projected.size.y,projected.size.x*.67)*1.09)
	surface.render_target_update_mode=SubViewport.UPDATE_ONCE

func _gui_input(event: InputEvent):
	if not is_instance_valid(rig): return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		turning=event.pressed; pointer=event.position
		accept_event()
	elif turning and event is InputEventMouseMotion:
		var delta=event.position-pointer
		pointer=event.position
		yaw+=delta.x*.019; pitch=clampf(pitch+delta.y*.017,-1.5,1.5)
		pose()
		accept_event()
