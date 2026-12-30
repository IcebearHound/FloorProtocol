extends TextureRect
## Independent, on-demand photo booth. Never borrow a live parked car or a
## player's camera; a paused phone with no input submits no new 3D work.
const Vehicle=preload("res://scripts/campaign/duty_vehicle.gd")
const Cars=preload("res://scripts/campaign/road_models.gd")
const Paint=preload("res://scripts/campaign/ride_paint.gd")
var view: SubViewport
var camera: Camera3D
var actor: Node3D
var pivot=Vector3.ZERO
var diagonal=0.
var height=0.
var yaw=-2.225
var tilt=.264
var model=""

func setup(code: String,paint: Dictionary):
	model=code
	name="PaintPreview"
	expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	custom_minimum_size.y=158
	add_to_group(&"phone_drag_target")
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_DRAG
	accessibility_name="涂装预览 · 拖动旋转车型"
	if DisplayServer.get_name()=="headless": return
	view=SubViewport.new()
	view.own_world_3d=true
	view.transparent_bg=true
	view.size=Vector2i(768,346)
	view.msaa_3d=Viewport.MSAA_2X
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(view)
	texture=view.get_texture()
	var env=Environment.new()
	env.background_mode=Environment.BG_CLEAR_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("eef6ff"); env.ambient_light_energy=.86
	camera=Camera3D.new(); view.add_child(camera)
	camera.environment=env; camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	for setup in [[Vector3(3.,4.,-2.),2.23,Color("fff4db")],[Vector3(-2.,1.,2.),2.6,Color("cae5ff")],[Vector3(1.,1.,2.),.66,Color("ffe9c9")]]:
		var lamp=DirectionalLight3D.new(); view.add_child(lamp)
		lamp.position=setup[0]; lamp.light_energy=setup[1]; lamp.light_color=setup[2]
		lamp.look_at(Vector3.ZERO)
	if model in ["board","motorcycle"]:
		var kit=load(Vehicle.kit_path()).instantiate()
		actor=kit.get_node("Board" if model=="board" else "Motorcycle")
		kit.remove_child(actor); kit.free()
		diagonal=.77 if model=="board" else 2.47
		height=.29 if model=="board" else 1.275
		pivot.y=.148 if model=="board" else .645
		if model=="board": yaw=-2.63; tilt=.5
	else:
		actor=load(Cars.path_for(model)).instantiate()
		var size_m=Cars.size_for(model)
		pivot=Vector3(0.,Cars.roof(model)*.49,Cars.MODELS[model].hull.y)
		diagonal=Vector2(size_m.z,size_m.x).length()
		height=size_m.y
	view.add_child(actor)
	actor.visible=true
	set_coat(paint)
	orbit(0.)

func orbit(delta: float):
	yaw=wrapf(yaw+delta,-PI,PI)
	if not camera: return
	# Keep the wheels and bumpers in frame even looking down the length
	# of the car. Use the diagonal so yaw doesn't make the model pump.
	camera.size=maxf(.49*diagonal,height*cos(tilt)+diagonal*sin(tilt)+.036)
	camera.position=pivot+Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-tilt)*Vector3.BACK*7.
	camera.look_at(pivot)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE

func set_coat(paint: Dictionary):
	if not actor: return
	Paint.apply(model,actor,paint)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE

func _gui_input(event: InputEvent):
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		tilt=clampf(tilt+event.relative.y*.006,.082,.66)
		orbit(-event.relative.x*.012)
		accept_event()
	if event is InputEventScreenDrag:
		tilt=clampf(tilt+event.relative.y*.006,.082,.66)
		orbit(-event.relative.x*.012)
		accept_event()
