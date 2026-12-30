extends Node3D

var game: Node
var mats = {}
var font: Font
var targets = {}
var terminals={}
var terminal_refresh=0.
var doors={}
var door_keys: Array=[]
var checkpoint
var imprint
var depth
const Airlock=preload("res://scripts/campaign/safe07_airlock.gd")
var fixtures: Array = []
var reception_npc: Node3D
var warden: Node3D
var mimic: Node3D
var screen_viewport: SubViewport
var clock = 0.0
var labels = {}
var order_labels={}
var library=load("res://scripts/asset_library.gd").new()
var dressing: Node3D
var wing: Node3D
var architecture: Node3D
var layout: Node3D

func _ready():
	visibility_changed.connect(_sync_processing)
	_sync_processing()

func _sync_processing():
	# Hiding the facility does not suspend its children's scripts or native
	# animation mixers. The menu and residential chapter never use them.
	if not is_visible_in_tree() and imprint: imprint.pressure.drives.stop()
	process_mode=Node.PROCESS_MODE_INHERIT if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED

func mat(color: String, metal: float=0.0, rough: float=.8, glow: float=0.0) -> StandardMaterial3D:
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(color)
	m.metallic=metal
	m.roughness=rough
	if glow>0:
		m.emission_enabled=true
		m.emission=Color(color)
		m.emission_energy_multiplier=glow
	return m

func box(pos: Vector3,size: Vector3,material: Material,solid: bool=false,parent: Node3D=null) -> MeshInstance3D:
	var mesh=BoxMesh.new()
	mesh.size=size
	var n=MeshInstance3D.new()
	n.mesh=mesh
	n.material_override=material
	n.position=pos
	(parent if parent else self).add_child(n)
	if solid:
		var body=StaticBody3D.new()
		body.collision_layer=1
		body.collision_mask=2
		var shape=CollisionShape3D.new()
		var s=BoxShape3D.new()
		s.size=size
		shape.shape=s
		body.add_child(shape)
		n.add_child(body)
	return n

func tube(a: Vector3,b: Vector3,radius: float,material: Material,parent: Node3D=null):
	var c=CylinderMesh.new()
	c.top_radius=radius
	c.bottom_radius=radius
	c.height=a.distance_to(b)
	c.radial_segments=10
	var n=MeshInstance3D.new()
	n.mesh=c
	n.material_override=material
	(parent if parent else self).add_child(n)
	n.position=(a+b)*.5
	var d=(b-a).normalized()
	if absf(d.dot(Vector3.UP))<.999: n.quaternion=Quaternion(Vector3.UP,d)
	return n

func text3(value: String,pos: Vector3,size: int=38,color: Color=Color("d0d0b8"),rotation_y: float=0,pixel_size: float=.006,horror: bool=false) -> Label3D:
	var label=Label3D.new()
	label.text=value
	var typography=preload("res://scripts/horror_typography.gd")
	label.font=typography.FONT if horror or typography.is_scene_sign(value,"floor") else font
	label.font_size=size
	label.pixel_size=pixel_size
	label.modulate=color
	label.outline_size=0
	label.no_depth_test=false
	label.position=pos
	label.rotation.y=rotation_y
	add_child(label)
	if typography.is_scene_sign(value,"floor"): preload("res://scripts/campaign/scene_wayfinding.gd").letter(label)
	return label

func target(key: String,pos: Vector3,title: String,size: Vector3=Vector3(.65,.7,.4)):
	var area=Area3D.new()
	area.collision_layer=4
	area.collision_mask=0
	area.set_meta("interaction",key)
	area.position=pos
	var col=CollisionShape3D.new()
	var shape=BoxShape3D.new()
	shape.size=size
	col.shape=shape
	area.add_child(col)
	add_child(area)
	targets[key]={"position":pos,"title":title,"area":area}

const Sliding=preload("res://scripts/sliding_door.gd")
var display=preload("res://scripts/campaign/section_display.gd").new()
var staged_floor: Node3D

func attach_floor():
	if is_instance_valid(staged_floor) or is_instance_valid(layout): return
	staged_floor=load("res://scenes/floor_07.tscn").instantiate()
	add_child(staged_floor)

func build():
	attach_floor()
	if is_instance_valid(staged_floor):
		staged_floor.bind(self)
		staged_floor=null

func prepare_materials():
	font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	architecture.prepare()
	mats.green=mat("2d4d7f",.08,.7)
	mats.trim=mat("74767d",.45,.45)
	mats.black=mat("202430",.12,.68)
	mats.emit=mat("fff7eb",0,.4,2.1)
	mats.warm_emit=mat("ecc686",0,.4,2.1)
	mats.red=mat("952e2a",.1,.6)
	mats.red_emit=mat("ff5d42",0,.5,2)
	mats.wood=mat("73503b",.05,.65)
	mats.brass=mat("b7a470",.65,.32)
	mats.door=mat("445a7a",.28,.5)
	mats.paper=mat("ebe3cf")
	mats.paper_dark=mat("aa9785")
	mats.folder=mat("b88d59")
	mats.ink=mat("152949")

func spawn_threat_views():
	warden=load("res://scripts/staff_avatar.gd").new(); add_child(warden)
	warden.visible=false; warden.position=Vector3(0,-100,0)
	mimic=load("res://scripts/staff_avatar.gd").new(); add_child(mimic)
	mimic.build(true,3); mimic.visible=false

func add_monitor_screen():
	screen_viewport=SubViewport.new()
	screen_viewport.size=Vector2i(600,400)
	screen_viewport.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
	add_child(screen_viewport)
	var feed=load("res://scripts/surveillance.gd").new()
	feed.game=game
	feed.channel=0
	feed.compact=true
	feed.size=Vector2(600,400)
	screen_viewport.add_child(feed)
	var screen_mat=StandardMaterial3D.new()
	screen_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	screen_mat.albedo_texture=screen_viewport.get_texture()
	var mesh=QuadMesh.new()
	# The rim is part of the surveyed pedestal. Inset the live glass
	# 2 mm in front of its black display, without covering the switches.
	mesh.size=Vector2(.481,.33)
	var face=MeshInstance3D.new()
	face.material_override=screen_mat
	face.position=Vector3(0,.056,-.064)
	targets.security.area.add_child(face)

func _physics_process(delta):
	if not is_visible_in_tree() or doors.is_empty() or game.state.is_empty(): return
	Sliding.set_locks(self,game.state)
	for door_data in doors.values():
		# A late client might not have seen the other door close. Finish
		# that stroke first; never render two open ends between snapshots.
		if door_data.opened and door_data.has("opposing") and game and not game.authority:
			if doors[door_data.opposing].amount>0.: continue
		Sliding.tick(door_data,delta,game)

func _process(delta):
	if not is_visible_in_tree() or not is_instance_valid(reception_npc): return
	clock+=delta
	display.step(game,clock,delta)
	if game and not game.state.is_empty():
		terminal_refresh-=delta
		if terminal_refresh<=0. and game.phase=="playing" and game.state.has("sequence") and is_instance_valid(game.local_player):
			terminal_refresh=.067
			for device in terminals.values():
				if device.visible: device.sync(game)
		if checkpoint: checkpoint.present(game,delta)


		var vs=game.state.get("visitor_skin","")
		if vs!="" and reception_npc.appearance!=vs: reception_npc.change_appearance(vs)
		var ms=game.state.get("mimic_skin","")
		if ms!="" and mimic.appearance!=ms: mimic.change_appearance(ms,true)
		labels.archive_box.visible=not game.state.has("double_entry") and not game.state.get("archive_done",false)
		if labels.archive_box.visible: labels.archive_box.mark(game)
		targets.archive.title="出楼档案 · 已回收" if game.state.get("archive_done",false) else "出楼档案 · 按住 E 回收"
		targets.reception.title="07 问询登记 · 已完成" if game.state.get("reception_done",false) else "07 问询登记 · 核验证件"
		if game.director.Car.called(game.state):
			targets.exit.title="电梯 · 走进轿厢" if game.state.elapsed>=game.state.elevator_ready_at else "电梯上行"
		else:
			targets.exit.title="电梯已到 · 按住 E 全员核验" if game.state.get("elevator_announced",false) else "电梯 · 按住 E 提交档案并呼叫"
		var wp=game.state.get("warden",Vector3(0,0,-14))
		warden.moving=warden.position.distance_to(wp)>.035
		warden.position=warden.position.lerp(wp,minf(1,delta*14))
		warden.rotation.y=lerp_angle(warden.rotation.y,float(game.state.get("warden_yaw",0)),minf(1,delta*7))
		mimic.visible=game.state.get("mimic_active",false) or game.state.get("mimic_execute_until",0)>game.state.get("elapsed",0)
		if mimic.visible and not game.monitoring.mimic_cloaked():
			var mp=game.state.get("mimic",Vector3(0,0,-8))
			mimic.moving=mimic.position.distance_to(mp)>.03 and not game.state.get("mimic_watched",false)
			mimic.position=mimic.position.lerp(mp,minf(1,delta*10))
			mimic.rotation.y=float(game.state.get("mimic_yaw",0))
		if game.monitoring.mimic_cloaked(): mimic.visible=false
		if game.state.get("mimic_execute_until",0)>game.state.elapsed:
			var victim=game.players.get(game.state.get("mimic_execution_target",0))
			if victim:
				mimic.moving=false
				var facing=victim.position-game.state.mimic; mimic.rotation.y=atan2(facing.x,facing.z)
				mimic.action="kill_grab"; mimic.action_until=mimic.clock+victim.death_until-game.state.elapsed
				if mimic.animation.current_animation!="motion/kill_grab": mimic.animation.play("motion/kill_grab",.035)
				mimic.animation.seek(maxf(0,game.state.elapsed-victim.death_started),true)
				mimic.weapon.sync(); mimic.weapon.execution_time(game.state.elapsed-victim.death_started)
				if victim.local: mimic.visible=false
		reception_npc.visible=not game.state.get("reception_done",false)
		if imprint:
			imprint.pressure.drives.step(game,delta)
			imprint.present(game)
		if is_instance_valid(game.local_player) and reception_npc.visible:
			var p=game.local_player.position
			if p.distance_to(reception_npc.position)<6:
				reception_npc.head.rotation.y=clampf(atan2(p.x-reception_npc.position.x,p.z-reception_npc.position.z),-.6,.6)
