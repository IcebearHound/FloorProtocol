extends SceneTree
## Offline authoring tool. Run explicitly; normal play loads editable tscn files.
var scene_root: Node3D
var lib=preload("res://scripts/asset_library.gd").new()
var mats={}
var font=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
var clean=false
var art=preload("res://dev/residential_art.gd").new()

func _initialize():
	call_deferred("build")

func material(color: String) -> StandardMaterial3D:
	var m=StandardMaterial3D.new(); m.albedo_color=Color(color); m.roughness=.87; return m

func box(at: Vector3,size: Vector3,mat: Material,solid: bool=true,parent: Node3D=null):
	var n=MeshInstance3D.new(); n.mesh=BoxMesh.new(); n.mesh.size=size; n.material_override=mat; n.position=at
	(parent if parent else scene_root).add_child(n)
	if solid:
		var b=StaticBody3D.new(); b.collision_layer=1; b.collision_mask=2; n.add_child(b)
		var c=CollisionShape3D.new(); c.shape=BoxShape3D.new(); c.shape.size=size; b.add_child(c)
	return n

func wall(a: Vector2,b: Vector2,gaps: Array=[]):
	var d=(b-a).normalized(); var length=a.distance_to(b); var cursor=0.0
	for gap in gaps+[length+1.0]:
		var stop=minf(length,gap-.95)
		if stop>cursor:
			var p=a+d*(cursor+stop)*.5
			var size=Vector3(stop-cursor,3.2,.18) if absf(d.x)>.5 else Vector3(.18,3.2,stop-cursor)
			box(Vector3(p.x,1.6,p.y),size,mats.paint if clean else mats.plaster)
			box(Vector3(p.x,.075,p.y),Vector3(size.x+.04,.15,size.z+.04),mats.trim,false)
			box(Vector3(p.x,3.12,p.y),Vector3(size.x+.065,.10,size.z+.065),mats.ceiling,false)
		if gap<length:
			var p=a+d*gap
			box(Vector3(p.x,2.85,p.y),Vector3(1.9,.7,.18) if absf(d.x)>.5 else Vector3(.18,.7,1.9),mats.plaster)
			box(Vector3(p.x,3.12,p.y),Vector3(1.9,.1,.245) if absf(d.x)>.5 else Vector3(.245,.1,1.9),mats.ceiling,false)
		cursor=gap+.95

func sign_text(text: String,at: Vector3,angle: float=0,size: int=32):
	var l=Label3D.new(); l.text=text; l.position=at; l.rotation.y=angle; l.font=font; l.font_size=size; l.pixel_size=.005
	l.outline_size=3; l.modulate=Color("eadcc1"); scene_root.add_child(l)
	return l

func target(id: String,title: String,at: Vector3,size: Vector3=Vector3(.8,.7,.5)):
	var a=Area3D.new(); a.name="Interact_"+id; a.position=at; a.collision_layer=4; a.collision_mask=0
	a.set_meta("campaign_target",id); a.set_meta("title",title)
	var c=CollisionShape3D.new(); c.shape=BoxShape3D.new(); c.shape.size=size; a.add_child(c); scene_root.add_child(a)

func lamp(at: Vector3,warm: bool=true):
	var n=OmniLight3D.new(); n.position=at; n.omni_range=6; n.omni_attenuation=1.3; n.light_energy=1.5; n.light_color=Color("ffe6c0") if warm else Color("b4cfcd"); n.shadow_enabled=true; n.shadow_bias=.06; n.set_meta("campaign_light",true); n.set_meta("circuit","hallway" if at.z>=6 else "home"); scene_root.add_child(n)
	var fixture=prop("residential/Prop_Misc_Ceiling_Light_Large",at+Vector3(0,.10,0),.62,0,0,false)
	art.finish_furniture(fixture,mats)
	fixture.scale.y=.35
	if at.y<3.2: fixture.position.y=3.025

func prop(key: String,at: Vector3,dimension: float,axis: int=1,angle: float=0,solid: bool=true):
	var result=lib.place(scene_root,key,at,dimension,axis,angle,solid)
	fix_materials(result)
	return result

func fix_materials(node: Node):
	if node is MeshInstance3D and node.mesh:
		for i in range(node.mesh.get_surface_count()):
			var source=node.get_active_material(i)
			if source is StandardMaterial3D:
				var m=source.duplicate(); m.emission_enabled=false; m.roughness=maxf(.65,m.roughness); m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; node.set_surface_override_material(i,m)
	for child in node.get_children(): fix_materials(child)

func door(id: String,at: Vector3):
	# 880 mm leaf, 980 mm clear opening; infill the former double-width gap.
	for side in [-1,1]:
		box(at+Vector3(side*.755,1.25,0),Vector3(.39,2.5,.18),mats.plaster)
		box(at+Vector3(side*.755,.075,0),Vector3(.39,.15,.22),mats.trim,false)
	box(at+Vector3(0,2.415,0),Vector3(1.14,.17,.18),mats.plaster)
	door_frame(at)
	var pivot=Node3D.new(); pivot.name=id; pivot.position=at+Vector3(-.44,0,0); pivot.set_meta("hinge",true); scene_root.add_child(pivot)
	pivot.set_meta("open_angle",PI*.52)
	var leaf=art.wooden_leaf(lib,5 if id=="home_door" else 4,mats.wood,mats.metal)
	leaf.position=Vector3(.44,.015,0); pivot.add_child(leaf)
	# Collision follows the hinge independently of the decorative handle.
	var body=StaticBody3D.new(); body.name="DoorCollision"; body.collision_layer=1; body.collision_mask=2; pivot.add_child(body)
	var collision=CollisionShape3D.new(); collision.name="LeafShape"; collision.shape=BoxShape3D.new(); collision.shape.size=Vector3(.88,2.2,.045); collision.position=Vector3(.44,1.115,0); body.add_child(collision)
	for y in [.3,1.9]:
		box(Vector3(.025,y,.024),Vector3(.045,.105,.045),mats.metal,false,pivot)
	if id=="home_door":
		for i in range(3):
			var brace=box(Vector3(.44,.55+i*.55,-.08),Vector3(.81,.055,.065),mats.metal,false,pivot); brace.name="Reinforcement_"+str(i); brace.visible=false
	target(id,"入户木门 · 开关 / 门链" if id=="home_door" else "卫生间木门 · 开关 / 反锁",at+Vector3(0,1.2,0),Vector3(.96,2.3,.32))

func door_frame(at: Vector3):
	for x in [-.52,.52]:
		box(at+Vector3(x,1.17,0),Vector3(.08,2.34,.25),mats.wood)
		for face in [-1,1]:
			box(at+Vector3(x,1.17,face*.145),Vector3(.12,2.34,.035),mats.trim,false)
	box(at+Vector3(0,2.28,0),Vector3(1.12,.12,.27),mats.wood)
	box(at+Vector3(0,.009,0),Vector3(.98,.018,.25),mats.trim,false)

func cased_opening(at: Vector3,width: float=1.9):
	for x in [-width*.5,width*.5]:
		box(at+Vector3(x,1.25,0),Vector3(.075,2.5,.24),mats.trim,false)
	box(at+Vector3(0,2.47,0),Vector3(width+.08,.075,.24),mats.trim,false)

func furniture(key: String,at: Vector3,dimension: float,axis: int=1,angle: float=0,solid: bool=true):
	var n=prop("residential/"+key,at,dimension,axis,angle,solid); art.finish_furniture(n,mats); return n

func save_scene(path: String):
	assign_owner(scene_root)
	var packed=PackedScene.new(); packed.pack(scene_root)
	var result=ResourceSaver.save(packed,path); print("CAMPAIGN_SCENE ",path," result=",result," assets=",lib.instances)
	scene_root.free()

func assign_owner(node: Node):
	for child in node.get_children():
		if str(child.name).begins_with("@"): child.name="Baked"+str(child.name).replace("@","_")
		child.scene_file_path=""; child.owner=scene_root; assign_owner(child)

func build():
	mats=art.materials()
	scene_root=Node3D.new(); scene_root.name="ResidentialBlock"
	box(Vector3(0,-.15,1),Vector3(16,.3,18),mats.floor)
	box(Vector3(0,3.3,1),Vector3(16,.2,18),mats.ceiling)
	# Distinct dry/wet finishes at actual room boundaries, all flush to floor.
	box(Vector3(0,.005,8),Vector3(15.8,.01,3.8),mats.tile,false)
	box(Vector3(0,.005,-5),Vector3(3.8,.01,5.8),mats.tile,false)
	box(Vector3(5,.006,-5),Vector3(5.8,.012,5.8),mats.tile,false)
	box(Vector3(-3,.009,1.1),Vector3(5,.018,4.2),mats.rug,false)
	wall(Vector2(-8,-8),Vector2(8,-8)); wall(Vector2(-8,10),Vector2(8,10))
	wall(Vector2(-8,-8),Vector2(-8,10)); wall(Vector2(8,-8),Vector2(8,10),[16])
	wall(Vector2(-8,6),Vector2(8,6),[8]); wall(Vector2(-8,-2),Vector2(6,-2),[3,8,13])
	# A genuine observation opening connects the bathroom to the living room.
	box(Vector3(7,.75,-2),Vector3(2,1.5,.18),mats.plaster)
	box(Vector3(7,2.72,-2),Vector3(2,.96,.18),mats.plaster)
	box(Vector3(6.2,1.87,-2),Vector3(.4,.74,.18),mats.plaster)
	box(Vector3(7.65,1.87,-2),Vector3(.7,.74,.18),mats.plaster)
	wall(Vector2(2,-8),Vector2(2,-2)); wall(Vector2(-2,-8),Vector2(-2,-2))
	door("home_door",Vector3(0,0,6)); door("bath_door",Vector3(5,0,-2))
	cased_opening(Vector3(-5,0,-2)); cased_opening(Vector3(0,0,-2))
	# Residential aliases bypass the old global "office to haunted" replacement.
	lib.manifest.models["residential/sofa"]=lib.manifest.models["office/couch_green"]
	lib.manifest.models["residential/armchair"]=lib.manifest.models["office/armchair_green"]
	prop("residential/sofa",Vector3(-4.7,.02,.2),.86,1,PI/2)
	prop("residential/armchair",Vector3(-4.7,.02,2),.85,1,PI/2)
	furniture("Prop_Living_Room_Coffee_Table",Vector3(-2,.02,1),1.7,0)
	furniture("Prop_Living_Room_TV_Stand",Vector3(1,0,1),1.25,0,-PI/2)
	prop("residential/TV",Vector3(1,.88,1),.7,-1,-PI/2)
	prop("residential/desk_phone_with_cable",Vector3(-2,.401,1.18),.25,-1)
	prop("residential/paper_stack",Vector3(-2,.401,.8),.28,-1,0,false)
	prop("office/mug",Vector3(-1.6,.401,1),.11,-1,0,false)
	prop("office/wall_clock",Vector3(-3,2.5,-1.85),.35,-1,0,false)
	prop("haunted/portrait",Vector3(-7.8,1.6,-3.8),.65,1,PI/2,false)
	furniture("Prop_Bedroom_Bed_Queen",Vector3(-6,0,-5.5),2.2,2)
	prop("haunted/wardrobe",Vector3(-3,0,-7.25),2.1)
	furniture("Prop_Kitchen_Refrigerator",Vector3(-1.1,0,-7.3),1.8)
	furniture("Structure_Kitchen_Cabinet_Base_Sink",Vector3(.5,0,-7.45),.87)
	furniture("Structure_Kitchen_Cabinet_Wall_Full",Vector3(.5,1.65,-7.62),.65)
	furniture("Prop_Kitchen_Oven",Vector3(1.5,0,-6.15),.70,0,-PI/2)
	furniture("Structure_Kitchen_Cabinet_Base_Full",Vector3(1.45,0,-4.7),.86,1,-PI/2)
	furniture("Prop_Kitchen_Microwave",Vector3(1.44,.88,-4.7),.5,0,-PI/2,false)
	prop("haunted/bathtub",Vector3(6.3,0,-6.9),2.6,0)
	furniture("Structure_Bathroom_Cabinet_Sink",Vector3(7.5,0,-4.2),.87,1,-PI/2)
	furniture("Prop_Bathroom_Toilet",Vector3(3.0,0,-5.0),.84,1,PI/2)
	furniture("Prop_Bathroom_Towel_Rack_Stocked",Vector3(7.72,1.25,-3),.6,0,-PI/2,false)
	furniture("Prop_Bathroom_Toilet_Paper_Dispenser",Vector3(2.22,.65,-4.3),.15,1,PI/2,false)
	prop("haunted/washer",Vector3(3,0,-6.8),.95)
	prop("haunted/pipe",Vector3(2.3,2.4,-4),2,-1,PI/2,false)
	prop("haunted/chest",Vector3(3.2,0,-3),.7)
	for at in [Vector3(-4,2.9,1),Vector3(3,2.9,3),Vector3(-5,2.9,-5),Vector3(5,2.9,-5),Vector3(0,2.9,-5),Vector3(-4,2.9,8),Vector3(4,2.9,8)]: lamp(at,at.z<6)
	for i in range(5):
		var x=-6.5+i*2.5
		door_frame(Vector3(x,0,9.78))
		var neighbor=art.wooden_leaf(lib,[5,4,6,5,4][i],mats.wood,mats.metal); scene_root.add_child(neighbor); neighbor.position=Vector3(x,.015,9.75); neighbor.name="NeighborDoor_"+str([301,302,303,305,306][i])
		box(Vector3(x,2.57,9.75),Vector3(.32,.18,.035),mats.black,false)
		sign_text(str([301,302,303,305,306][i]),Vector3(x,2.56,9.72),PI,23)
	sign_text("三层 · 松安公寓",Vector3(-7.85,2.5,8),PI/2)
	sign_text("304 · 我们的家",Vector3(-1.65,2.3,6.13),PI)
	sign_text("卫生间 / 内门反锁\n管道与通风口可呼救",Vector3(5,2.65,-1.87))
	target("journal","住户通讯录 / 留存录像",Vector3(-2,.62,.8),Vector3(.33,.35,.3))
	target("phone","回拨社区值守台",Vector3(-2,.60,1.2),Vector3(.33,.35,.28))
	target("television","电视与救援新闻",Vector3(.35,1.6,1),Vector3(.45,.4,.7))
	target("bed","休息 / 安排值守",Vector3(-4.96,.85,-5),Vector3(.25,.55,.8))
	target("pantry","共用物资 / 加固与备用电源",Vector3(.4,1.1,-4.7))
	target("bath","内门反锁 / 应急用品",Vector3(3.2,.95,-3))
	target("vent","通风观察口",Vector3(6.85,1.87,-2.22),Vector3(.85,.7,.22))
	for y in [1.48,2.25]: box(Vector3(6.85,y,-2.12),Vector3(.98,.035,.04),mats.metal,false)
	for x in [6.4,7.3]: box(Vector3(x,1.87,-2.12),Vector3(.035,.78,.04),mats.metal,false)
	for y in range(3): box(Vector3(6.85,1.63+y*.22,-2.12),Vector3(.92,.025,.04),mats.metal,false)
	target("pipe","管道 / 电池收音机",Vector3(2.4,1.65,-4))
	target("visitor","门链问话 / 来访核验",Vector3(.65,1.4,5.7),Vector3(.55,1.4,.35))
	target("records","独立门禁纸带",Vector3(6.9,1.5,9.7))
	prop("haunted/blackboard",Vector3(6.9,.9,9.65),1,1,PI,false)
	for pair in [["entry",Vector3(-1.6,2.25,5.5)],["elevator",Vector3(7.5,2.25,8.8)],["living",Vector3(4,2.25,4.8)]]:
		target("camera_"+pair[0],"摄像头安装座 / 拆装",pair[1],Vector3(.5,.6,.5))
		box(pair[1],Vector3(.18,.23,.12),mats.metal,false)
		sign_text("安装座 / E",pair[1]+Vector3(0,.33,-.08),0,20)
	# Ground-level district is authored separately; the apartment remains at
	# its original third-floor coordinates for doors, cameras and story scenes.
	var district=load("res://scenes/song_an_district.tscn").instantiate()
	district.name="District"; district.position=Vector3(0,-6.4,0); scene_root.add_child(district)
	var shop=district.get_node("SixTwelve")
	var checkout=district.position+shop.position+shop.get_node("Checkout").position
	target("shop","6twelve / 今日配送",checkout,Vector3(.6,.65,.6))
	target("transport","松安路站 / 真实救援集合点",district.position+district.get_node("Pickup").position+Vector3(0,1.3,0),Vector3(1.2,1.5,1))
	target("parcel_desk","松安快递 / 原始面单与代收包裹",district.position+district.get_node("ParcelDesk").position)
	var parcel=prop("haunted/crate",Vector3(-2.3,-5.62,15.15),.42,1,0,false); parcel.name="ParcelAtDesk"
	prop("haunted/window",Vector3(-7.85,1.25,1),1.7,1,PI/2,false)
	sign_text("楼下取件 / 饮水配送\n沿东侧楼梯下至松安路",Vector3(7.8,2.3,8),-PI/2,23)
	target("door_302","302 / 交付包裹与签收",Vector3(-4,1.25,9.52),Vector3(.65,1,.3))
	var received=prop("haunted/crate",Vector3(-4.7,0,9.1),.42,1,0,false); received.name="ParcelAt302"; received.visible=false
	prop("haunted/fusebox",Vector3(5.6,.9,9.65),.65,1,PI,false)
	target("power_home","楼道配电箱 / 维修与备用负载",Vector3(5.6,1.5,9.4),Vector3(.6,.6,.3))
	sign_text("楼道配电\n接线图在住户东墙",Vector3(5.6,2.5,9.5),PI,24)
	target("diagram_home","入户配电图 / 回路说明",Vector3(7.75,1.45,3.7),Vector3(.3,.7,.65))
	sign_text("入户配电图\nE 查阅 / 可供队友报读",Vector3(7.70,1.51,3.7),-PI/2,19)
	preload("res://dev/dress_residential.gd").new().build(self)
	var spawn=Marker3D.new(); spawn.name="Spawn"; spawn.position=Vector3(-3,0,3.5); scene_root.add_child(spawn)
	load("res://dev/watch_equipment.gd").install(scene_root)
	save_scene("res://scenes/residential_block.tscn")
	scene_root=Node3D.new(); scene_root.name="Safe07Intake"; clean=true
	box(Vector3(0,-.15,0),Vector3(22,.3,16),mats.tile); box(Vector3(0,3.3,0),Vector3(22,.2,16),mats.paper)
	wall(Vector2(-11,-8),Vector2(11,-8)); wall(Vector2(-11,8),Vector2(11,8)); wall(Vector2(-11,-8),Vector2(-11,8)); wall(Vector2(11,-8),Vector2(11,8))
	wall(Vector2(-11,-2),Vector2(11,-2),[3,11,19]); wall(Vector2(-4,-8),Vector2(-4,-2)); wall(Vector2(4,-8),Vector2(4,-2))
	for pair in [["register",Vector3(-7,0,3)],["medical",Vector3(7,0,3)],["meal",Vector3(0,0,-5)]]:
		prop("haunted/workbench",pair[1],2,0); target(pair[0],{"register":"接待登记 / B-07 保管","medical":"陈医生 / 基础体检","meal":"热饭 / 配餐单"}[pair[0]],pair[1]+Vector3(0,1.1,1))
	prop("haunted/bed",Vector3(-8,0,-5.3),2.2,2); prop("haunted/bed",Vector3(-5.4,0,-5.3),2.2,2)
	prop("haunted/bed",Vector3(6,0,-5.3),2.2,2); prop("haunted/bed",Vector3(8.6,0,-5.3),2.2,2)
	for x in [-8,-5.4,6,8.6]:
		box(Vector3(x,.53,-5.3),Vector3(1.15,.18,1.95),mats.paper,false)
		box(Vector3(x,.66,-6),Vector3(.65,.13,.35),mats.paint,false)
	for pair in [[Vector3(-7,.92,3),"01  /  接待登记"],[Vector3(7,.92,3),"02  /  医务台"],[Vector3(0,.92,-5),"03  /  配餐台"]]:
		box(pair[0]+Vector3(0,.015,0),Vector3(1.95,.04,1.13),mats.paper,false)
		var marking=sign_text(pair[1],pair[0]+Vector3(0,.039,.36),0,32)
		marking.rotation.x=-PI*.5; marking.pixel_size=.0028
		marking.modulate=Color("283a36"); marking.outline_size=0
	prop("office/paper_stack",Vector3(-7,.96,3),.3,-1,0,false)
	prop("office/mug",Vector3(0,.96,-5),.15,-1,0,false)
	prop("office/water_cooler",Vector3(10,0,5.8),1.3,1,PI/2)
	prop("haunted/chest",Vector3(-9.6,0,1),.85)
	target("sleep","你的寝室 / 安全休息",Vector3(-7,.95,-4.4))
	target("morning_log","医务独立门禁记录",Vector3(6.1,1.44,-1.82))
	target("alarm","值守联络 / 请求复核",Vector3(0,1.4,6.9))
	prop("haunted/phone",Vector3(0,1.1,6.9),.35,-1)
	for x in [-7,0,7]:
		for z in [-5,3]: lamp(Vector3(x,2.9,z))
	sign_text("SAFE–07  人道收容中心\n欢迎抵达。登记后请先吃一顿热饭。",Vector3(0,2.3,7.85),PI)
	sign_text("西寝室 01",Vector3(-8,2.5,-1.85)); sign_text("公共餐厅",Vector3(0,2.5,-1.85)); sign_text("东寝室 02",Vector3(8,2.5,-1.85))
	spawn=Marker3D.new(); spawn.name="Spawn"; spawn.position=Vector3(0,0,4); scene_root.add_child(spawn)
	save_scene("res://scenes/safe07_intake.tscn")
	scene_root=Node3D.new(); scene_root.name="CampaignFacilities"
	var definitions=load("res://scripts/campaign/facility_story.gd").TARGETS
	for key in definitions:
		var item=definitions[key]
		target(key,item.title,item.pos)
		var area=scene_root.get_node("Interact_"+key); area.name=key; area.remove_meta("campaign_target"); area.set_meta("interaction",key)
		sign_text(item.title,item.pos+Vector3(0,.55,0),0,24)
	prop("haunted/chest",Vector3(21,0,6),.75)
	prop("haunted/workbench",Vector3(-17,0,-6.5),1.8,0)
	prop("office/paper_stack",Vector3(-17,.83,-6.5),.3,-1,0,false)
	prop("office/desk_phone_with_cable",Vector3(12,.85,17),.25,-1,0,false)
	save_scene("res://scenes/campaign_facilities.tscn")
	quit()

