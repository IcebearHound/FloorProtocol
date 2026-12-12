extends "res://scripts/player.gd"
## Standalone collision explorer for the map migration; no campaign save access.
var rail={}
var moving=false
func _ready():
	collision_layer=2; collision_mask=1; floor_snap_length=.35; floor_max_angle=deg_to_rad(46)
	var shape=CollisionShape3D.new(); add_child(shape); shape.position.y=.88; shape.shape=CapsuleShape3D.new(); shape.shape.radius=.27; shape.shape.height=1.72
	camera=Camera3D.new(); add_child(camera); camera.position.y=1.55; camera.current=true; camera.near=.05; camera.far=500
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
func _unhandled_input(event: InputEvent):
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		yaw-=event.relative.x*.00185; pitch=clampf(pitch-event.relative.y*.00185,-1.4,1.4); rotation.y=yaw; camera.rotation.x=pitch
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
func step_move(delta: float):
	move_with_steps(delta)
func _process(_delta: float): pass
func _physics_process(delta: float):
	if not rail.is_empty():
		var axis=(1.0 if Input.is_physical_key_pressed(KEY_W) else 0.0)-(1.0 if Input.is_physical_key_pressed(KEY_S) else 0.0)
		if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED: axis=0
		rail.distance=clampf(float(rail.distance)+axis*1.6*delta,0,float(rail.length)); global_position=rail.bottom.lerp(rail.top,float(rail.distance)/float(rail.length))
		if rail.distance<=0 or rail.distance>=rail.length:
			if axis!=0: collision_mask=1; rail={}
		return
	var input=Vector2((1.0 if Input.is_physical_key_pressed(KEY_D) else 0.0)-(1.0 if Input.is_physical_key_pressed(KEY_A) else 0.0),(1.0 if Input.is_physical_key_pressed(KEY_S) else 0.0)-(1.0 if Input.is_physical_key_pressed(KEY_W) else 0.0))
	if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED: input=Vector2.ZERO
	var speed=5.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 3.1
	var motion=basis*Vector3(input.x,0,input.y).normalized()*speed; velocity.x=motion.x; velocity.z=motion.z
	velocity.y=-.5 if has_floor_support() else velocity.y-15*delta
	if has_floor_support() and Input.is_physical_key_pressed(KEY_SPACE): velocity.y=4.5; step_supported=false
	step_move(delta)
func climb(top: Vector3,bottom: Vector3,descending: bool):
	if not rail.is_empty(): return
	rail={"top":top,"bottom":bottom,"length":top.distance_to(bottom),"distance":top.distance_to(bottom) if descending else 0.0}; collision_mask=0; velocity=Vector3.ZERO
func _exit_tree(): Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
