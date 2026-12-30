extends Node3D
var map: Node3D
var player: CharacterBody3D
var status: Label
var doors=[]
var hinges=[]
var map_ready=false
var open_cover={}
func _ready():
	var layer=CanvasLayer.new(); add_child(layer); status=Label.new(); layer.add_child(status); status.position=Vector2(25,20)
	status.add_theme_font_override("font",load("res://assets/fonts/NotoSansCJKsc-Regular.otf")); status.add_theme_font_size_override("font_size",20)
	status.text="正在读取 v8 街区 · 原生地图迁移预览"
	await get_tree().process_frame
	map=load("res://scenes/neighborhood/huaiyin_v8.scn").instantiate(); add_child(map)
	# The standalone preview doesn't run the campaign's counter preparation.
	preload("res://scripts/campaign/five_day_fuel.gd")._stage_counter_display(map)
	preload("res://scripts/campaign/neighborhood_preparation.gd").restore_fuel_monitor_glass(map)
	for job in preload("res://scripts/campaign/street_fittings.gd").steps(map): job.call()
	preload("res://scripts/campaign/parked_saloons.gd").install(map)
	preload("res://scripts/campaign/delivery_bodies.gd").fit_mail(map)
	var environment=WorldEnvironment.new(); add_child(environment); environment.environment=Environment.new(); environment.environment.background_mode=Environment.BG_COLOR; environment.environment.background_color=Color("7990a0"); environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; environment.environment.ambient_light_color=Color("cfdae0"); environment.environment.ambient_light_energy=.75
	var sun=DirectionalLight3D.new(); add_child(sun); sun.rotation_degrees=Vector3(-48,-24,0); sun.light_energy=.85
	player=preload("res://scripts/world/v8_preview_player.gd").new(); add_child(player); player.position=Vector3(-9,.12,35)
	for n in map.find_children("*","Node3D",true,false):
		if n.get_meta("hinge",false): hinges.append(n)
	map_ready=true
func nearby_portal() -> Dictionary:
	var result={}; var distance=2.0
	for n in map.get_node("Entrances").get_children():
		if str(n.name) not in ["H","N","P","A02_Bathroom"] or not n.has_meta("surface_position") or not n.has_meta("cover_path"): continue
		for down in [true,false]:
			var at: Vector3=n.get_meta("surface_position" if down else "tunnel_position")
			var d=player.position.distance_to(at)
			if d<distance: distance=d; result={"entry":n,"down":down}
	return result
func _unhandled_input(event: InputEvent):
	if not map_ready or not event is InputEventKey or not event.pressed or event.echo or event.physical_keycode!=KEY_F: return
	var p=nearby_portal()
	if not p.is_empty() and player.rail.is_empty():
		var entry=p.entry; var cover=map.get_node(entry.get_meta("cover_path")); var anim=cover.get_node_or_null("CoverAnimation")
		if anim: anim.play("open"); anim.seek(.7,true); anim.pause()
		open_cover={"node":cover,"layers":{},"anim":anim}
		for body in cover.find_children("*","StaticBody3D",true,false): open_cover.layers[body]=body.collision_layer; body.collision_layer=0
		player.climb(entry.get_meta("surface_position"),entry.get_meta("tunnel_position"),p.down); return
	var nearest=null; var distance=3.0
	for n in hinges:
		var d=player.global_position.distance_to(n.global_position)
		if d<distance: distance=d; nearest=n
	if nearest:
		var goal=0.0 if nearest.get_meta("preview_open",false) else float(nearest.get_meta("open_angle",PI*.5)); nearest.set_meta("preview_open",not nearest.get_meta("preview_open",false)); doors.append({"pivot":nearest,"goal":goal})
func _physics_process(delta: float):
	if not map_ready: return
	if not open_cover.is_empty() and player.rail.is_empty():
		if open_cover.anim: open_cover.anim.play("close"); open_cover.anim.seek(.7,true); open_cover.anim.pause()
		for body in open_cover.layers: body.collision_layer=open_cover.layers[body]
		open_cover={}
	for row in doors.duplicate():
		row.pivot.rotation.y=move_toward(row.pivot.rotation.y,float(row.goal),delta*1.5)
		if is_equal_approx(row.pivot.rotation.y,float(row.goal)): doors.erase(row)
	var p=nearby_portal()
	status.text="v8 街区迁移预览 · WASD 行走 / Shift 快走 / 空格跳跃 / Esc 鼠标\n%s\n坐标 X %.1f  Y %.1f  Z %.1f\n剧情迁移及部分建筑场地、地铁连接仍在完善。"%["梯道：W 上 / S 下，松键停留" if not player.rail.is_empty() else "F 使用附近梯口" if not p.is_empty() else "F 开关附近原模型门",player.position.x,player.position.y,player.position.z]
