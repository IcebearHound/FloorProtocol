extends Node3D
## Walk-through harness for the new map while campaign anchors are migrated.
class Walker extends CharacterBody3D:
	var hidden=false
	var lift_riding=false
	var lift_offset=Vector3.ZERO
	var target_pos=Vector3.ZERO
	var grounded=false
	var yaw=0.0
	var motion_guard={"air_since":-1}
	var last_safe=Vector3.ZERO
var player: Walker
var camera: Camera3D
var hint: Label
var pitch=0.0
var engaged=false
var target: Node
var lift=preload("res://scripts/world/neighborhood_preview_lift.gd").new()
var lift_panel: PanelContainer
var target_key=""
func _ready():
	# Direct playtests skip the game's small Windows boot surface.
	if OS.get_name()=="Windows" and get_tree().current_scene==self:
		preload("res://scripts/display_settings.gd").new().apply(get_window())
	player=Walker.new(); player.collision_layer=2; player.collision_mask=1; player.floor_snap_length=.3; add_child(player)
	var shape=CollisionShape3D.new(); shape.shape=CapsuleShape3D.new(); shape.shape.radius=.26; shape.shape.height=1.68; shape.position.y=.87; player.add_child(shape)
	camera=Camera3D.new(); camera.position.y=1.57; camera.far=300; player.add_child(camera); camera.current=true
	player.position=$SonganNeighborhood/Spawn.position
	var canvas=CanvasLayer.new(); add_child(canvas)
	hint=Label.new(); hint.position=Vector2(28,25); hint.add_theme_font_override("font",load("res://assets/fonts/NotoSansCJKsc-Regular.otf")); hint.add_theme_font_size_override("font_size",18); canvas.add_child(hint)
	lift.setup($SonganNeighborhood,player)
	lift_panel=PanelContainer.new(); lift_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER); lift_panel.position=Vector2(520,300); lift_panel.custom_minimum_size=Vector2(360,180); canvas.add_child(lift_panel)
	var buttons=VBoxContainer.new(); lift_panel.add_child(buttons)
	for i in lift.controller.heights().size():
		var button=Button.new(); button.text=lift.controller.labels()[i]; button.custom_minimum_size.y=54; button.add_theme_font_override("font",load("res://assets/fonts/NotoSansCJKsc-Regular.otf")); buttons.add_child(button)
		button.pressed.connect(func():lift.controller.request(1,str(i),"lift_control"); close_lift_panel())
	var close=Button.new(); close.text="关闭"; close.add_theme_font_override("font",load("res://assets/fonts/NotoSansCJKsc-Regular.otf")); buttons.add_child(close); close.pressed.connect(close_lift_panel)
	lift_panel.hide()
	release_pointer()
	get_window().focus_exited.connect(release_pointer)
func close_lift_panel():
	lift_panel.hide(); release_pointer()
func release_pointer():
	engaged=false; Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
func can_capture_pointer() -> bool:
	var window=get_window()
	var args=OS.get_cmdline_args()
	return DisplayServer.get_name()!="headless" and not args.has("--script") and not args.has("-s") and window.visible and not window.unfocusable and window.has_focus() and window.mode!=Window.MODE_MINIMIZED and DisplayServer.window_is_focused(window.get_window_id())
func _exit_tree():
	release_pointer(); lift.dispose()
func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT: release_pointer()
func _unhandled_input(event):
	if not can_capture_pointer(): release_pointer(); return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if not lift_panel.visible: engaged=true; Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			if lift_panel.visible: close_lift_panel(); return
			engaged=false; Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		if event.keycode==KEY_E and engaged:
			if target_key=="lift_control": lift_panel.show(); engaged=false; Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
			elif target_key.begins_with("lift_call_"): lift.controller.request(1,target_key.trim_prefix("lift_call_"),target_key)
			elif is_instance_valid(target) and target.has_method("interact"): target.interact()
	if event is InputEventMouseMotion and engaged:
		player.rotation.y-=event.relative.x*.0022; pitch=clampf(pitch-event.relative.y*.0022,-1.48,1.48); camera.rotation.x=pitch
func _physics_process(delta):
	if engaged and not can_capture_pointer(): release_pointer()
	var axis=Vector2.ZERO
	if engaged:
		axis=Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))).normalized()
	var movement=player.basis*Vector3(axis.x,0,axis.y)*(5.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 3.2)
	player.yaw=player.rotation.y; lift.controller.tick(delta)
	if player.lift_riding: lift.controller.move_passenger(player,axis,delta)
	else:
		player.velocity.x=movement.x; player.velocity.z=movement.z; player.velocity.y-=18*delta
		if player.is_on_floor(): player.velocity.y=-.2
		player.move_and_slide()
	if player.position.y< -8: player.position=$SonganNeighborhood/Spawn.position
	target=null; target_key=""
	var ray=PhysicsRayQueryParameters3D.create(camera.global_position,camera.global_position-camera.global_basis.z*2.5,5)
	ray.collide_with_areas=true; ray.exclude=[player.get_rid()]
	var hit=get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		var n=hit.collider
		target_key=str(n.get_meta("campaign_target",""))
		if target_key.begins_with("lift_"): target=n
		while n!=null:
			if n.has_meta("world_interactable"): target=n; break
			n=n.get_parent()
	hint.text="松安里 · 地图步行检查\nWASD 移动 · Shift 快走 · E 开关门 · Esc 释放鼠标" if engaged else "鼠标已释放 · 点击画面继续"
	if is_instance_valid(target): hint.text+="\n"+("E · 开 / 关门" if target.has_method("interact") else str(target.get_meta("display_name","社区住户")))
	if target_key.begins_with("lift_"): hint.text+="\nE · "+("选择电梯楼层" if target_key=="lift_control" else "呼叫电梯")
	if not lift.reply.is_empty(): hint.text+="\n"+lift.reply
