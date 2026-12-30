extends Node3D

var game: Node
var mats = {}
var font: Font
var targets = {}
var terminals={}
var terminal_refresh=0.
var doors = {}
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

func wall(pos: Vector3,size: Vector3):
	var material=architecture.surface_at(pos) if architecture else mats.wall
	box(pos,size,material,true)
	box(Vector3(pos.x,.43,pos.z),Vector3(size.x+.014,.85,size.z+.014),mats.green)
	box(Vector3(pos.x,.08,pos.z),Vector3(size.x+.03,.15,size.z+.03),mats.trim)


func floor_room(center: Vector2,size: Vector2):
	box(Vector3(center.x,-.13,center.y),Vector3(size.x,.26,size.y),architecture.surface_at(Vector3(center.x,0,center.y),true) if architecture else mats.floor,true)
	box(Vector3(center.x,3.28,center.y),Vector3(size.x,.18,size.y),mats.ceiling,true)
	for z in range(int(center.y-size.y/2)+1,int(center.y+size.y/2),2):
		box(Vector3(center.x,3.15,z),Vector3(size.x,.045,.035),mats.trim)

func fixture(pos: Vector3,warm: bool=false,energy: float=1.0):
	library.place(self,"haunted/tube_light",pos+Vector3(0,-.11,0),1.25,-1,PI/2)
	box(pos+Vector3(0,-.17,0),Vector3(.85,.015,.09),mats.warm_emit if warm else mats.emit)
	var light=OmniLight3D.new()
	light.position=pos+Vector3(0,-.27,0)
	light.light_color=Color("d7b178") if warm else Color("b6bca3")
	light.light_energy=energy
	light.omni_range=5.8
	light.omni_attenuation=1.35
	var compatibility=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	light.shadow_enabled=fixtures.size() in ([0,6] if compatibility else [0,3,6,12,20,26])
	light.omni_shadow_mode=OmniLight3D.SHADOW_CUBE if compatibility else OmniLight3D.SHADOW_DUAL_PARABOLOID
	light.shadow_bias=.055
	light.distance_fade_enabled=true
	light.distance_fade_begin=25; light.distance_fade_length=8
	add_child(light)
	fixtures.append({"light":light,"base":energy,"pos":pos,"color":light.light_color})


func door(key: String,x: float,z: float,angle: float=0.0,title: String="区域门"):
	load("res://scripts/sliding_door.gd").build(self,key,x,z,angle,title)

func desk(pos: Vector3,rot: float=0.0):
	return library.place(self,"office/desk1_weathered",pos,.88,1,rot,true)

func chair(pos: Vector3,rot: float=0.0):
	return library.place(self,"office/office_chair_grey",pos,1.02,1,rot,false)

func shelf(pos: Vector3,rot: float=0.0):
	var root=library.place(self,"haunted/rack",pos,1.9,1,rot,true)
	# Heights measured from the imported three-tier rack's top faces.
	for y in [.432,1.139,1.847]:
		for i in range(4):
			library.place(root,["office/file_binder","office/file_binder_alt2","office/file_binder_alt4","office/books"][i],Vector3(-.45+i*.29,y,0),.29,1)
	return root

func poster(pos: Vector3,rot: float,title: String,subtitle: String):
	if title=="保持员工仪态" and ResourceLoader.exists("res://assets/textures/employee-conduct-poster.png"):
		var art=StandardMaterial3D.new()
		art.albedo_texture=load("res://assets/textures/employee-conduct-poster.png")
		art.roughness=.9
		var panel=MeshInstance3D.new()
		var quad=QuadMesh.new()
		quad.size=Vector2(1.05,1.575)
		panel.mesh=quad
		panel.material_override=art
		panel.position=pos
		panel.rotation.y=rot
		add_child(panel)
		return
	var n=Node3D.new()
	n.position=pos
	n.rotation.y=rot
	add_child(n)
	box(Vector3.ZERO,Vector3(1.06,1.36,.025),mats.paper,false,n)
	var label=text3(title,pos+Basis(Vector3.UP,rot)*Vector3(0,.42,.02),34,Color("303b52"),rot,.005,true)
	label.text=title
	text3(subtitle,pos+Basis(Vector3.UP,rot)*Vector3(0,-.41,.02),22,Color("454a57"),rot,.004,true)
	var disk=SphereMesh.new()
	disk.radius=.12
	disk.height=.24
	var face=MeshInstance3D.new()
	face.mesh=disk
	face.material_override=mats.ink
	face.position=Vector3(0,.14,.045)
	face.scale.z=.12
	n.add_child(face)
	box(Vector3(0,-.12,.04),Vector3(.14,.34,.012),mats.ink,false,n)
	for side in [-1,1]:
		var arm=box(Vector3(side*.12,-.08,.04),Vector3(.065,.29,.013),mats.ink,false,n)
		arm.rotation.z=side*.24
		box(Vector3(side*.053,-.30,.04),Vector3(.06,.19,.013),mats.ink,false,n)

# Keep staged geometry under the hidden World so leaving the last load
# step cannot leak an orphan. The regular build path can still run at once.
var staged_floor: Node3D
func attach_floor():
	if is_instance_valid(staged_floor) or OS.has_environment("FLOOR_BAKE_MAP"): return
	if not ResourceLoader.exists("res://scenes/floor_07.tscn"): return
	staged_floor=load("res://scenes/floor_07.tscn").instantiate()
	add_child(staged_floor)

func build():
	attach_floor()
	if is_instance_valid(staged_floor):
		staged_floor.bind(self)
		staged_floor=null
		return
	font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	mats.wall=mat("bebdaf")
	mats.wall.albedo_texture=load("res://assets/textures/plaster.jpg")
	mats.wall.normal_enabled=true
	mats.wall.normal_texture=load("res://assets/textures/plaster_normal.jpg")
	mats.wall.normal_scale=.32
	mats.wall.roughness_texture=load("res://assets/textures/plaster_rough.jpg")
	mats.wall.uv1_triplanar=true
	mats.wall.uv1_scale=Vector3(.33,.33,.33)
	mats.green=mat("2d4d7f",.08,.7)
	mats.trim=mat("74767d",.45,.45)
	mats.black=mat("202430",.12,.68)
	mats.floor=mat("bdb8b2",.13,.43)
	mats.floor.albedo_texture=load("res://assets/textures/institutional_tile.png")
	mats.floor.uv1_triplanar=true
	mats.floor.uv1_scale=Vector3(.24,.24,.24)
	mats.ceiling=mat("d2d0ca")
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
	architecture=load("res://scripts/horror_architecture.gd").new()
	architecture.world=self
	add_child(architecture)
	architecture.prepare()
	var env=WorldEnvironment.new()
	var e=Environment.new()
	e.background_mode=Environment.BG_COLOR
	e.background_color=Color("11100e")
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("a49a86")
	e.ambient_light_energy=.115
	e.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure=1.06
	e.fog_enabled=true
	e.fog_light_color=Color("39332b")
	e.fog_light_energy=.55
	e.fog_density=.019
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		e.ssao_enabled=true
		e.ssao_radius=1.1
		e.ssao_intensity=1.7
		e.ssao_light_affect=.18
		e.glow_enabled=true
		e.glow_intensity=.65
		e.glow_bloom=.055
		e.volumetric_fog_enabled=true
		e.volumetric_fog_density=.022
		e.volumetric_fog_albedo=Color("a79a7f")
		e.volumetric_fog_ambient_inject=.2
	env.environment=e
	add_child(env)
	dressing=load("res://scripts/environment_dressing.gd").new()
	dressing.world=self; dressing.library=library; add_child(dressing)
	layout=load("res://scripts/floor_plan.gd").new()
	layout.world=self; add_child(layout); layout.build()
	wing=load("res://scripts/sealed_wing.gd").new()
	wing.world=self; add_child(wing); wing.build()
	var work=load("res://scripts/work_orders.gd").new(); work.game=game; work.build(); work.free()
	if OS.has_environment("FLOOR_BAKE_MAP"):
		load("res://dev/bake_editable_floor.gd").bake(self)
		return
	preload("res://scripts/campaign/wall_returns.gd").fit(self)
	load("res://scripts/ward_press.gd").fit(self)
	var registry=preload("res://scripts/campaign/safe07_plant.gd").new()
	registry.begin(self,"Admissions",{})
	registry.admissions(self)
	registry.finish()
	load("res://scripts/campaign/safe07_floor_print.gd").fit(self,dressing,labels)
	terminals=preload("res://scripts/campaign/wall_terminal.gd").install(targets,game)
	spawn_threat_views()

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
	mesh.size=Vector2(1.22,.80)
	var face=MeshInstance3D.new()
	face.mesh=mesh
	face.material_override=screen_mat
	face.position=Vector3(9,1.35,2.734)
	add_child(face)

func _physics_process(delta):
	# The neighborhood replaces this whole facility. Resume its doors from
	# their current state when the facility is shown again.
	if not is_visible_in_tree(): return
	for door_data in doors.values():
		# A late client might not have seen the other door close. Finish
		# that stroke first; never render two open ends between snapshots.
		if door_data.opened and door_data.has("opposing") and game and not game.authority:
			if doors[door_data.opposing].amount>0.: continue
		load("res://scripts/sliding_door.gd").tick(door_data,delta)

func _process(delta):
	# Resume from current state when the facility becomes visible again.
	if not is_visible_in_tree(): return
	clock+=delta
	for i in range(fixtures.size()):
		var item=fixtures[i]
		var flicker=1.0
		if i==8 and sin(clock*19)>.94: flicker=.48
		var warning=game.is_yellow() if game and game.phase=="playing" else false
		item.light.light_color=Color("e9af57") if warning and layout.at(item.pos).ch==0 else item.get("backup_tint",item.color)
		var test_camera=game.monitoring.region(item.pos) if game and is_instance_valid(game.monitoring) else -1
		var test=game and float(game.state.get("lamp_tests",{}).get(test_camera,0))>float(game.state.get("elapsed",0))
		if test: item.light.light_color=Color("f2f5d4")
		item.light.light_energy=item.base*flicker*(2.2 if test else item.get("feeder",1.))
		if game and game.state.get("blackout",false) and layout.at(item.pos).ch==0:
			item.light.light_color=Color("b45845")
			item.light.light_energy=item.base*.14
		if game and test_camera==3 and game.state.get("surge_until",0)>game.state.get("elapsed",0):
			item.light.light_energy*=.04 if sin(clock*9)>.1 else .42
	if game and not game.state.is_empty():
		terminal_refresh-=delta
		if terminal_refresh<=0. and game.phase=="playing" and game.state.has("sequence") and is_instance_valid(game.local_player):
			terminal_refresh=.067
			for device in terminals.values():
				if device.visible: device.sync(game)
		if checkpoint: checkpoint.present(game,delta)
		var ws=game.state.get("warden_skin","")

		var vs=game.state.get("visitor_skin","")
		if vs!="" and reception_npc.appearance!=vs: reception_npc.change_appearance(vs)
		var ms=game.state.get("mimic_skin","")
		if ms!="" and mimic.appearance!=ms: mimic.change_appearance(ms,true)
		labels.archive_box.visible=not game.state.has("double_entry") and not game.state.get("archive_done",false)
		labels.archive_label.visible=labels.archive_box.visible
		targets.archive.title="出楼档案 · 已回收" if game.state.get("archive_done",false) else "出楼档案 · 按住 E 回收"
		targets.reception.title="来访登记 · 已完成" if game.state.get("reception_done",false) else "来访登记 · 核验证件"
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
		if imprint: imprint.present(game)
		if is_instance_valid(game.local_player) and reception_npc.visible:
			var p=game.local_player.position
			if p.distance_to(reception_npc.position)<6:
				reception_npc.head.rotation.y=clampf(atan2(p.x-reception_npc.position.x,p.z-reception_npc.position.z),-.6,.6)
