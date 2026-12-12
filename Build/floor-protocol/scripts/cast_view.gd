extends SubViewportContainer

var viewport: SubViewport
var stage: Node3D
var body: Node3D
var library=load("res://scripts/asset_library.gd").new()

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	stretch=true
	size=Vector2(300,385)
	viewport=SubViewport.new()
	viewport.size=Vector2i(480,616)
	viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	stage=Node3D.new()
	viewport.add_child(stage)
	var env=WorldEnvironment.new()
	var settings=Environment.new()
	settings.background_mode=Environment.BG_COLOR
	settings.background_color=Color("141e1b")
	settings.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color=Color("bdcbc2")
	settings.ambient_light_energy=.6
	env.environment=settings
	stage.add_child(env)
	var lamp=DirectionalLight3D.new()
	lamp.rotation_degrees=Vector3(-35,-28,0)
	lamp.light_energy=1.3
	stage.add_child(lamp)
	var camera=Camera3D.new()
	camera.position=Vector3(0,1.15,3.4)
	stage.add_child(camera)
	camera.look_at(Vector3(0,.95,0))
	camera.fov=38
	camera.current=true

func show_entry(entry: Dictionary):
	if is_instance_valid(body):
		stage.remove_child(body)
		body.queue_free()
	if entry.kind=="arms":
		body=library.instantiate(entry.key)
		stage.add_child(body)
		load("res://scripts/cast.gd").fit(body,entry.key,.8)
		body.position.y+=.5
	else:
		body=load("res://scripts/staff_avatar.gd").new()
		stage.add_child(body)
		body.build(entry.kind=="threat",3,entry.key)
		body.uncanny=entry.kind=="threat"
		body.rotation.y=-.25

func _process(delta):
	if is_instance_valid(body): body.rotation.y+=delta*.13
