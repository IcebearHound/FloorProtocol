extends Node3D

# The whole building uses one connected circulation plan and Library horror surfaces.
var world: Node3D
var walkable: Array[Rect2]=[]
var surfaces={}
var water_material: ShaderMaterial
const SOUTH_ROOMS=[Rect2(-10.15,3.0,7.88,8.0),Rect2(2.27,3.0,7.88,8.0),Rect2(-10.15,-9.0,7.88,10.0),Rect2(2.27,-9.0,7.88,10.0),Rect2(-10.15,-16.0,7.88,6.0),Rect2(2.27,-16.0,7.88,6.0),Rect2(-10.15,12.0,7.88,4.0),Rect2(2.27,12.0,7.88,4.0)]
const LOOP_POINTS=[Vector3(-11.7,0,14),Vector3(-11.7,0,7),Vector3(-11.7,0,-4),Vector3(-11.7,0,-17),Vector3(11.7,0,-17),Vector3(11.7,0,7),Vector3(11.7,0,14),Vector3(-14.5,0,-35),Vector3(14.5,0,-50)]

func prepare():
	for key in world.library.manifest.haunted_surfaces:
		var material=world.mat("c3bcb0")
		material.albedo_texture=load(world.library.manifest.haunted_surfaces[key].path)
		material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		material.uv1_triplanar=true
		material.uv1_world_triplanar=true
		material.uv1_scale=Vector3(.35,.35,.35)
		material.roughness=.91
		surfaces[key]=material
	for key in ["rust","grating"]:
		surfaces[key].metallic=.35; surfaces[key].roughness=.65
	world.mats.wall=surfaces.plaster
	world.mats.green=surfaces.damp
	world.mats.floor=surfaces.tile
	world.mats.ceiling=surfaces.ceiling
	world.mats.wood=surfaces.wood
	world.mats.door=surfaces.rust
	world.mats.trim=surfaces.rust
	world.mats.black=world.mat("211d18",.12,.82)
	world.mats.paper_dark=world.mat("736958")
	world.mats.emit=world.mat("c9bc94",0,.7,1.3)
	world.mats.warm_emit=world.mat("d5aa67",0,.7,1.25)
	water_material=ShaderMaterial.new()
	water_material.shader=load("res://shaders/standing_water.gdshader")

func surface_at(pos: Vector3,flooring: bool=false) -> Material:
	if is_instance_valid(world.layout): return world.layout.surface(pos,flooring)
	if flooring:
		if pos.z<-45 and pos.x>1: return surfaces.grating
		if absf(pos.x)>10.5: return surfaces.concrete
		if pos.x< -2 and pos.z> -10: return surfaces.floor
		if pos.x< -2 and pos.z< -29 and pos.z> -42: return surfaces.wood
		return surfaces.tile
	if absf(pos.x)>10.5 or pos.z<-45: return surfaces.concrete
	if pos.z<-18 and pos.z>-29: return surfaces.brick
	if pos.x< -2 and pos.z>2: return surfaces.wallpaper
	return surfaces.plaster

func partition(a: Vector2,b: Vector2,doors: Array=[]):
	var direction=(b-a).normalized(); var length=a.distance_to(b)
	var sorted=doors.duplicate(); sorted.sort(); var cursor=0.0
	for gap in sorted+[length+1.2]:
		var stop=minf(length,float(gap)-1.2)
		if stop>cursor:
			var p=a+direction*(cursor+stop)*.5
			world.wall(Vector3(p.x,1.6,p.y),Vector3(stop-cursor,3.2,.18) if absf(direction.x)>.5 else Vector3(.18,3.2,stop-cursor))
		if gap<length:
			var p=a+direction*float(gap)
			var along_x=absf(direction.x)>.5
			var lintel=world.box(Vector3(p.x,2.87,p.y),Vector3(2.4,.66,.25) if along_x else Vector3(.25,.66,2.4),surfaces.rust,true)
			lintel.name="RustedDoorLintel"
			for side in [-1,1]:
				var foot=p+direction*side*1.17
				world.box(Vector3(foot.x,1.27,foot.y),Vector3(.10,2.54,.28) if along_x else Vector3(.28,2.54,.10),surfaces.rust)
		cursor=float(gap)+1.2

func room(r: Rect2,left: Array,right: Array,north: Array=[],south: Array=[]):
	partition(r.position,Vector2(r.end.x,r.position.y),north)
	partition(Vector2(r.position.x,r.end.y),r.end,south)
	partition(r.position,Vector2(r.position.x,r.end.y),left)
	partition(Vector2(r.end.x,r.position.y),r.end,right)
	# Floors are flush; visual material changes mark thresholds without steps/collisions.
	world.box(Vector3(r.get_center().x,.002,r.get_center().y),Vector3(r.size.x-.15,.004,r.size.y-.15),surface_at(Vector3(r.get_center().x,0,r.get_center().y),true))

func floor_section(r: Rect2):
	walkable.append(r.grow(.05))
	world.floor_room(r.get_center(),r.size)

func light(pos: Vector3,energy: float=.6,warm: bool=false):
	world.fixture(pos,warm,energy)

func prop(key: String,pos: Vector3,size: float=1.0,axis: int=1,angle: float=0.0,solid: bool=false) -> Node3D:
	return world.library.place(self,"haunted/"+key,pos,size,axis,angle,solid)

func signboard(title: String,subtitle: String,pos: Vector3,angle: float=0):
	var b=world.box(pos,Vector3(2.7,.58,.08),surfaces.rust)
	b.rotation.y=angle
	var normal=Vector3(sin(angle),0,cos(angle))
	world.text3(title,pos+normal*.05+Vector3(0,.10,0),32,Color("d5c39b"),angle,.006,true)
	world.text3(subtitle,pos+normal*.052+Vector3(0,-.17,0),17,Color("a7967b"),angle,.004,true)

func grille(pos: Vector3,width: float,height: float,angle: float=0,solid: bool=true):
	var root=Node3D.new(); add_child(root); root.position=pos; root.rotation.y=angle
	for x in [-width/2,width/2]: world.box(Vector3(x,height/2,0),Vector3(.06,height,.08),surfaces.rust,false,root)
	for y in [.08,height*.5,height-.06]: world.box(Vector3(0,y,0),Vector3(width,.05,.06),surfaces.rust,false,root)
	for i in range(int(width/.18)+1):
		world.box(Vector3(-width/2+i*.18,height/2,0),Vector3(.023,height,.023),surfaces.rust,false,root)
	if solid:
		var body=StaticBody3D.new(); root.add_child(body)
		var shape=CollisionShape3D.new(); var box=BoxShape3D.new(); box.size=Vector3(width,height,.10)
		shape.shape=box; shape.position.y=height/2; body.add_child(shape)
	return root

func puddle(pos: Vector3,size: Vector2):
	var mesh=MeshInstance3D.new(); var plane=PlaneMesh.new(); plane.size=size
	mesh.mesh=plane; mesh.material_override=water_material; mesh.position=pos+Vector3(0,.016,0)
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mesh)

func bed(pos: Vector3,angle: float=0):
	prop("bed",pos,2.1,-1,angle,true)
	prop("mattress",pos+Vector3(0,.39,0),1.90,-1,angle)

func build_shell():
	# The service ring reconnects every southern room through a second exit.
	floor_section(Rect2(-13.3,-18,26.6,36))
	partition(Vector2(-13.3,-18),Vector2(13.3,-18),[13.3])
	partition(Vector2(-13.3,-18),Vector2(-13.3,18))
	partition(Vector2(13.3,-18),Vector2(13.3,18))
	partition(Vector2(-13.3,18),Vector2(13.3,18))
	for r in SOUTH_ROOMS:
		var center=r.get_center()
		room(r,[r.size.y*.5],[r.size.y*.5])
		light(Vector3(center.x,2.98,center.y),.72,center.y>0)
		if r.size.y>7: light(Vector3(center.x,2.98,center.y-r.size.y*.28),.35)
	# Elevator vestibule; old functional panel stays in the same readable recess.
	for x in [-2.85,2.85]: world.wall(Vector3(x,1.6,16.3),Vector3(.18,3.2,3.2))
	world.wall(Vector3(0,1.6,17.78),Vector3(5.8,3.2,.2))
	for z in [13,7,0,-7,-14]:
		light(Vector3(0,2.95,z),.60,z in [13,-7])
		for x in [-11.7,11.7]: light(Vector3(x,2.95,z),.36,x>0)
	# Side corridors meet behind holding and medical, allowing a complete bypass.
	for x in [-7,7]: light(Vector3(x,2.98,-17),.28,true)
	# Perceived ceiling height varies. Hanging beams always leave >= 2.55 m clearance.
	for z in range(-16,16,4):
		world.box(Vector3(0,2.85,z),Vector3(4.38,.22,.23),surfaces.wood)
		for x in [-11.7,11.7]: world.box(Vector3(x,2.8,z),Vector3(3,.20,.22),surfaces.rust)
	# Retain the physical rule gate at its authoritative location.
	for x in [-2.06,2.06]: world.box(Vector3(x,1.32,-9.4),Vector3(.10,2.64,.12),world.mats.red_emit)
	world.box(Vector3(0,2.65,-9.4),Vector3(4.22,.10,.14),world.mats.red_emit)
	world.text3("低 姿 通 行",Vector3(0,2.4,-9.27),28,Color("bf8a65"))
	# Chapel-like inspection hub around a sealed observation well.
	floor_section(Rect2(-6,-26,12,8))
	partition(Vector2(-6,-26),Vector2(-6,-18))
	partition(Vector2(6,-26),Vector2(6,-18))
	world.box(Vector3(0,.30,-22),Vector3(3.9,.60,3.6),surfaces.concrete,true)
	for z in [-20.2,-23.8]: grille(Vector3(0,.6,z),3.9,2.1)
	for x in [-1.95,1.95]: grille(Vector3(x,.6,-22),3.6,2.1,PI/2)
	prop("ladder",Vector3(.5,.58,-22),2.0,-1,PI/2)
	prop("chair",Vector3(-.5,.6,-22),1.0,1,PI)
	light(Vector3(0,2.99,-22),.23,true)
	for x in [-4.2,4.2]: light(Vector3(x,2.98,-22),.38)
	signboard("09  封 闭 观 察 井","两侧绕行 / 禁止接近铁网",Vector3(0,2.77,-19.8))
	# North wing has offset entrances and a sealed core breaking the central sightline.
	floor_section(Rect2(-16,-58,32,32))
	partition(Vector2(-16,-26),Vector2(-6,-26))
	partition(Vector2(6,-26),Vector2(16,-26))
	partition(Vector2(-16,-58),Vector2(16,-58))
	partition(Vector2(-16,-58),Vector2(-16,-26))
	partition(Vector2(16,-58),Vector2(16,-26))
	room(Rect2(-13,-42,11.5,13),[3.5,10.5],[6.5],[5.75],[5.75])
	room(Rect2(1.5,-42,11.5,13),[6.5],[3.5,10.5],[5.75],[5.75])
	room(Rect2(-13,-55,11.5,10),[5.0],[5.0],[5.75],[5.75])
	room(Rect2(1.5,-55,11.5,10),[5.0],[5.0],[5.75],[5.75])
	world.wall(Vector3(0,1.6,-31),Vector3(2.95,3.2,3.7))
	signboard("此 路 已 封 闭","经两侧房间绕行",Vector3(0,2.12,-29.10))
	for z in [-27.5,-35.5,-43.5,-50,-56.5]:
		if z!=-35.5: light(Vector3(0,2.98,z),.40,z in [-43.5,-56.5])
		for x in [-14.5,14.5]: light(Vector3(x,2.98,z),.31,x>0)
	signboard("10  废 弃 办 公 室","通信中继 / 西侧维修通道",Vector3(-7.25,2.55,-29.12))
	signboard("11  隔 离 病 区","负压中继 / 保持床位数量一致",Vector3(7.25,2.55,-29.12))
	signboard("12  密 集 档 案 库","不要回应柜中的敲击",Vector3(-7.25,2.55,-45.12))
	signboard("13  潮 湿 泵 房","旁路中继 / 当心冲锋实体",Vector3(7.25,2.55,-45.12))
	for x in [-11.7,11.7]:
		signboard("维 修 通 道","绕至相邻房间 / 通往北侧",Vector3(x,2.5,11.7))
		signboard("返 回 接 待 区","ELEVATOR  ↓",Vector3(x,2.5,-10.2),PI)

func dress_south():
	# Industrial circulation replaces the decorative golden corridor strips.
	for x in [-12.95,12.95]:
		for z in [-14,-8,-2,4,10,15]:
			prop("pipe",Vector3(x,.2,z),2.75,1,0)
			prop("cobweb",Vector3(x*.99,2.3,z),1.3,-1,PI/2)
			if z in [-14,4,15]: prop("debris",Vector3(x*.98,.02,z+.5),.7,-1)
	for side in [-1,1]:
		for z in [-13,-4,7,14]:
			var x=side*10.1
			var slab=prop("rust_door",Vector3(x,0,z+1.24),2.25,1,0 if side<0 else PI,true)
			slab.name="OpenServiceDoor"
	for z in [-16,-5,3,11]:
		prop("cobweb",Vector3(-2.03,2.30,z),1.05,-1,PI/2)
		prop("debris",Vector3(1.77,0,z-.55),.5,-1)
	for x in [-11.7,11.7]:
		for z in [-11,0,9]: puddle(Vector3(x,0,z),Vector2(1.5,2.7))
	# Scene-specific silhouettes: unoccupied beds, dead screens, laundry and medical waste.
	prop("portrait",Vector3(-9.98,1.6,8.5),.8,-1,PI/2)
	prop("waiting_bench",Vector3(-9.5,0,5.6),1.6,-1,PI/2)
	prop("vending_machine",Vector3(-9.45,0,14.6),1.9,1,PI/2,true)
	prop("refrigerator",Vector3(-3.1,0,15.4),1.6,1,PI,true)
	prop("sink",Vector3(9.3,0,-14.6),1.2,1,-PI/2,true)
	prop("basket",Vector3(7.5,0,-14.2),.45,-1)
	prop("washer",Vector3(-8.4,0,17.0),1.1,1,PI,true)
	prop("dryer",Vector3(-6.8,0,17.0),1.1,1,PI,true)
	prop("portrait",Vector3(-7.4,1.9,-15.88),.8,-1)
	prop("window",Vector3(-13.16,1.20,-4),1.4,-1,PI/2)
	prop("window",Vector3(13.16,1.20,7),1.4,-1,-PI/2)
	prop("cobweb",Vector3(-8.6,2.4,-7),1.9,-1)
	prop("cobweb",Vector3(8.7,2.3,-7.5),1.5,-1)
	puddle(Vector3(7.4,0,-12.4),Vector2(2,1.2))
	# Hundreds of thin procedural beams previously obscured models; only structural ribs remain.
	for z in [-15,-7,2,11]:
		for x in [-1.90,1.90]:
			world.tube(Vector3(x,2.82,z-1.4),Vector3(x,2.82,z+1.4),.06,surfaces.rust)

func dress_north():
	# Offices are abandoned interview booths: broken furniture and irregular wooden screens.
	for data in [[-10.0,-33.5],[-5,-37.0],[-10,-39.0]]:
		prop("workbench",Vector3(data[0],0,data[1]),.79,1,0,true)
		prop("chair",Vector3(data[0]+.8,0,data[1]+.8),1.0,1,.55)
		prop("monitor",Vector3(data[0],.83,data[1]),.40,-1)
		prop("papers",Vector3(data[0]-.5,.82,data[1]+.15),.24,-1)
	for z in [-33.0,-38.0]:
		grille(Vector3(-7.5,0,z),3.0,2.3,PI/2)
		prop("wardrobe",Vector3(-3.0,0,z-.4),1.9,1,PI/2,true)
	light(Vector3(-9.5,2.98,-34.5),.55,true)
	light(Vector3(-4.7,2.98,-39.1),.37)
	prop("blackboard",Vector3(-12.8,1.2,-35.4),1.5,-1,PI/2)
	# Isolated beds are separated by stained curtains, with alternate gaps at their ends.
	for z in [-32.3,-36.6,-39.3]:
		for x in [4.25,10.5]: bed(Vector3(x,0,z))
	for z in [-32.7,-38.2]:
		var curtain=prop("curtain",Vector3(7,0,z),2.30,1,PI/2)
		var size: Vector3=curtain.get_meta("normalized_size")
		world.box(Vector3(7,1.1,z),Vector3(.14,2.2,minf(size.x,2.7)),surfaces.damp,true).visible=false
	prop("bathtub",Vector3(11,0,-34.5),1.6,-1,PI/2,true)
	prop("sink",Vector3(12.1,0,-38.0),1.1,1,-PI/2,true)
	light(Vector3(4.2,2.98,-35),.55)
	light(Vector3(10.6,2.98,-37.8),.33,true)
	puddle(Vector3(9,0,-33.7),Vector2(2.6,1.4))
	# Dense shelves alternate their cross-aisle gaps so every aisle has two exits.
	for x in [-10.2,-6.8,-3.4]:
		for z in [-47.8,-52.4]:
			prop("rack",Vector3(x,0,z),2.35,1,PI/2,true)
			for y in [.532,1.406,2.282]:
				for offset in [-.4,.35]: prop("crate",Vector3(x+offset,y,z),.38,-1,0)
	light(Vector3(-8,2.98,-50),.45,true)
	light(Vector3(-3.2,2.98,-53.5),.25)
	# Pump room has old generators and flooded drainage lanes.
	for x in [4.1,10.6]:
		for z in [-48,-52]:
			prop("generator",Vector3(x,0,z),1.45,1,0,true)
			prop("barrel",Vector3(x+1,0,z+.6),.95,1,0,true)
	for z in [-47,-51,-54]:
		prop("pipe",Vector3(12.6,0,z),2.75,1)
		world.tube(Vector3(3,2.72,z),Vector3(12.7,2.72,z),.10,surfaces.rust)
	prop("fan",Vector3(12.7,1.6,-50),1.0,-1,-PI/2)
	prop("fusebox",Vector3(5.8,.6,-54.75),1.3,1)
	light(Vector3(7,2.98,-49),.51,true)
	light(Vector3(4,2.98,-54),.34)
	puddle(Vector3(7.5,0,-50.1),Vector2(3.6,6.0))
	for z in [-29,-40,-47,-54]:
		for x in [-15.5,15.5]:
			prop("cobweb",Vector3(x,2.1,z),1.5,-1,PI/2)
			prop("debris",Vector3(x,0,z+.65),.65,-1)
	for x in [-14.5,14.5]: puddle(Vector3(x,0,-45.2),Vector2(1.7,4.7))
