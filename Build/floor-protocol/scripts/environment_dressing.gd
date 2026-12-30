extends Node3D

var world: Node3D
var library: RefCounted
var collected_nodes={}
var supply_lights={}
var stock_plates={}
var equipment={}
var radio: Node3D
var lockers={}
var fittings={}

func prop(key: String,pos: Vector3,size: float=1,axis: int=1,rot: float=0,solid: bool=false) -> Node3D:
	return library.place(self,key,pos,size,axis,rot,solid)

# Preserve the editor's supply anchor, including its rotation. On older
# floor scenes it held the same recorder as a lure, not the tape inside.
func recording(key: String,at: Vector3):
	var anchor=collected_nodes.get(key)
	if not is_instance_valid(anchor):
		anchor=Node3D.new()
		add_child(anchor); anchor.position=at
		collected_nodes[key]=anchor
	var tape=preload("res://scripts/campaign/issued_gear.gd").create("tapes")
	anchor.add_child(tape)
	tape.rotation.x=-PI*.5; tape.scale=Vector3.ONE*1.85
	tape.position.y=.019
	var point=tape.global_position+Vector3.UP*.095
	if world.targets.has(key): world.targets[key].area.global_position=point
	else: world.target(key,point,"原始录音 · 按住 E 封存",Vector3(.5,.5,.5))

func upgrade_recordings():
	for key in collected_nodes:
		var anchor=collected_nodes[key]
		if not key.begins_with("tape_") or anchor.get_meta("asset_key","")!="exploration/Voice_Recorder": continue
		anchor.get_node("Voice_Recorder").free()
		anchor.remove_meta("asset_key")
		anchor.remove_meta("normalized_size")
		recording(key,anchor.position)

func sign_at(text: String,pos: Vector3,angle: float=0):
	world.text3(text,pos,25,Color("c0bea1"),angle,.0045)

func surface(pos: Vector3,size: Vector3):
	world.box(pos,size,world.mats.wood,true,self)
	for dx in [-size.x*.43,size.x*.43]:
		world.box(pos+Vector3(dx,-pos.y*.5,0),Vector3(.065,pos.y,.44),world.mats.trim,false,self)

func search_point(key: String,pos: Vector3,title: String,model: String="scifi/Prop_Chest"):
	var item=prop(model,pos,.48,-1)
	collected_nodes[key]=item
	world.target(key,pos+Vector3(0,.33,.05),title,Vector3(.67,.5,.65))
	var tag=world.text3("物 资  /  "+key.trim_prefix("supply_"),pos+Vector3(0,.6,.12),20,Color("e3c187"),0,.0035)
	tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	if key in ["supply_3","supply_8","supply_9"]: tag.rotation.y=PI
	supply_lights[key]=tag

func hide_point(key: String,pos: Vector3):
	var model=prop("scifi/Prop_Locker",pos,2.18,1,PI)
	# Match the footprint already authored in floor_07, never enlarge it.
	var b=library.bounds(model)
	model.scale.x*=.98/b.size.x; model.scale.z*=1.05/b.size.z
	var mesh=model.find_children("*","MeshInstance3D",true,false)[0]
	bind_native_locker(key,mesh,pos)

func bind_native_locker(key: String,mesh: MeshInstance3D,pos: Vector3):
	# Bind on the main thread; the rig brings in residential font assets.
	var native=load("res://scripts/campaign/native_cabinet_layout.gd")
	var rig=native.merged(self,key,mesh,Vector3.FORWARD)
	# Cut through the inset backing behind the two leaves: slats must
	# not open onto another solid front. Keep the posts, base and sides.
	var cavity=AABB(Vector3(-rig.size.x/2+.06,.07,-rig.size.z+.06),Vector3(rig.size.x-.12,rig.size.y-.14,rig.size.z+.02))
	native.Cut.cut(native.new(),mesh,rig.global_transform*cavity)
	rig.can_hide=rig.inner.size.x>=.72 and rig.inner.size.y>=1.9 and rig.inner.size.z>=.73
	lockers[key]=rig
	var face=preload("res://scripts/shelter_fittings.gd").new()
	rig.add_child(face); face.build(rig,world); fittings[key]=face
	if world.targets.has(key) and is_instance_valid(world.targets[key].area): world.targets[key].area.free()
	world.target(key,pos+Vector3(0,1.28,-.60),"更衣柜 · 躲藏 / 离开",Vector3(.78,1.6,.25))
	world.targets[key]["inside"]=rig.inside_position(); world.targets[key]["view_yaw"]=rig.view_yaw()

func mark_locker(n: Node):
	if n is MeshInstance3D: n.layers=4
	for child in n.get_children(): mark_locker(child)

func upgrade_baked_lockers():
	# The baked closets are static. Search the floor once, before each rig
	# adds its own hardware and interactive nodes to the same tree.
	var closets=world.find_children("Closet","MeshInstance3D",true,false)
	for key in world.targets.keys():
		if not key.begins_with("hide_") or lockers.has(key): continue
		var pos: Vector3=world.targets[key].inside+Vector3(0,0,.10)
		var nearest: MeshInstance3D
		var distance=3.0
		for mesh in closets:
			var b: AABB=mesh.global_transform*mesh.mesh.get_aabb()
			var d=Vector2(b.get_center().x-pos.x,b.get_center().z-pos.z).length()
			if d<distance: nearest=mesh; distance=d
		if is_instance_valid(nearest): bind_native_locker(key,nearest,pos)

func build():
	library=world.library
	# Reception and security: complete workspaces, tactile personal belongings.
	for row in [
		["office/desk_phone_with_cable",Vector3(-7.7,1.37,6.3),.38],
		["office/computer_keyboard",Vector3(-4.4,1.37,6.45),.45],
		["office/file_binder",Vector3(-6.9,1.43,6.36),.28],
		["office/pen",Vector3(-6.5,1.38,6.55),.17],
		["office/mug",Vector3(-8.0,1.37,6.5),.13],
		["office/desk_phone_with_cable",Vector3(7.35,.9,6.1),.34],
		["office/computer_keyboard",Vector3(6.5,.9,6.3),.47],
		["office/computer_mouse",Vector3(7.13,.9,6.3),.12],
		["office/computer_tower",Vector3(8,0,5.7),.49],
		["office/paper_stack",Vector3(5.84,.89,6.12),.29]]:
		prop(row[0],row[1],row[2],-1)
	prop("office/water_cooler",Vector3(-9.3,0,7.3),1.3,1,PI/2,true)
	prop("office/wall_clock",Vector3(-6.3,2.8,3.19),.4,-1)
	prop("office/couch_green",Vector3(-6.1,0,10.25),.93,1,PI,true)
	prop("office/armchair_green",Vector3(-3.3,0,4.0),.88,1,0,true)
	prop("office/whiteboard",Vector3(8.15,1.1,10.7),1.8,0,PI)
	sign_at("人数不符时，先按 V 测试。",Vector3(8.15,1.72,10.62),PI)
	prop("office/file_cabinet_smaller",Vector3(8.6,0,8.85),.67,1,0,true)
	preload("res://scripts/held_prop_factory.gd").rest_on(self,library,"detector",Vector3(8.6,.67,8.86),.27)
	world.target("emf",Vector3(8.6,1.03,9.02),"领取感应仪 · Z 扫描附近异常")
	equipment.emf=world.targets.emf.position
	prop("exploration/Thermal_Camera",Vector3(4.35,.91,8.4),.32,-1)
	prop("exploration/Photo_Camera",Vector3(3.6,.91,8.4),.28,-1)
	prop("exploration/Thermometer",Vector3(3,.91,8.4),.2,-1)
	surface(Vector3(3.65,.85,8.4),Vector3(2.05,.1,.62))
	sign_at("现 场 检 测 工 具",Vector3(3.65,1.8,8.1))
	search_point("supply_0",Vector3(-8.9,.73,4.0),"接待储物盒 · 按住 E 搜索")
	prop("office/file_cabinet_smaller",Vector3(-8.9,0,4),.72,1,0,true)
	search_point("supply_1",Vector3(9.2,.78,6.7),"安保物资 · 按住 E 搜索")
	prop("office/file_cabinet_smaller",Vector3(9.2,0,6.7),.77,1,0,true)
	# Records: mix closed shelves with readable desk clutter, leave main route clear.
	for i in range(3):
		prop(["office/file_cabinet_large_open","office/file_cabinet_large","office/book_case_small"][i],Vector3(-9.5+i*2.4,0,-8.45),1.75,1,0,true)
	for row in [["office/paper_stack_large",Vector3(-6.6,.89,-4.3),.30],["office/circular_desklamp",Vector3(-8.1,.89,-4.35),.39],["office/pen2",Vector3(-7,.89,-4),.17],["office/books_alt",Vector3(-8.0,.9,-4.1),.28]]:
		prop(row[0],row[1],row[2],-1)
	search_point("supply_2",Vector3(-4.0,.78,-7.8),"档案备品 · 按住 E 搜索")
	prop("office/file_cabinet_smaller",Vector3(-4,0,-7.8),.77,1,0,true)
	hide_point("hide_archive",Vector3(-5.5,0,-.15))
	# New rooms use the same architectural grammar and complete collision hull.
	for spec in [[6.15,-13.0,6.0,"06  医务室","MEDICAL"],[-6.15,14.0,4.0,"07  休息室","BREAK ROOM"],[6.15,14.0,4.0,"08  设备间","SUPPLIES"]]:
		var cx=float(spec[0]); var z=float(spec[1]); var depth=float(spec[2])
		var side=signf(cx)
		world.box(Vector3(side*2.14,2.55,z),Vector3(.05,.43,1.95),world.mats.black)
		world.text3(spec[3],Vector3(side*2.095,2.62,z),31,Color("d0d0b8"),-side*PI/2,.0055)
		world.text3(spec[4],Vector3(side*2.094,2.4,z),17,Color("87a2c5"),-side*PI/2,.004)
	# Medical ward: all twenty medical models have a contextual use or shelf position.
	surface(Vector3(8,.91,-15.28),Vector3(3.65,.12,.75))
	for i in range(3,21):
		var col=(i-3)%9
		var row=(i-3)/9
		var pos=Vector3(6.45+col*.34,.98+row*.51,-15.3)
		if row==1:
			world.box(Vector3(8,1.46,-15.35),Vector3(3.6,.04,.45),world.mats.trim,false,self) if col==0 else null
		prop("medical/Med_"+str(i),pos,.18 if i in [19,20] else .23,-1,(i%3-1)*.15)
	prop("medical/Med_1",Vector3(5.3,1.35,-15.85),.5,-1)
	prop("medical/Med_2",Vector3(9.1,1.06,-10.7),.58,-1)
	world.box(Vector3(9.1,1,-10.7),Vector3(1.5,.13,.65),world.mats.paper_dark,true,self)
	world.target("medical_station",Vector3(9.1,1.4,-10.45),"急救站 · 按住 E 稳定身份")
	sign_at("仅剩两份应急配给 / 所有人可用",Vector3(7.9,2.37,-15.86))
	sign_at("请勿为多出来的人开药。",Vector3(7.9,2.01,-15.86))
	for x in [3.5,5.25]:
		world.architecture.bed(Vector3(x,0,-14.65))
	prop("office/divider_black_blue_low",Vector3(4.37,0,-14.75),1.4,1,PI/2,true)
	prop("urban/trashbag_1_white",Vector3(9.1,0,-12.5),.57,-1)
	prop("urban/metaltrashcan_open_dirty",Vector3(9.4,0,-13.5),.63,1,0,true)
	search_point("supply_3",Vector3(6.5,.52,-11.1),"医务箱 · 按住 E 搜索","scifi/Prop_HealthPack")
	surface(Vector3(6.5,.47,-11.1),Vector3(.85,.1,.7))
	hide_point("hide_medical",Vector3(3.05,0,-10.7))
	# Break room: drinks are useful, but powering the machine produces sound.
	surface(Vector3(-8.15,.85,12.65),Vector3(2.95,.12,.68))
	prop("office/coffee_machine",Vector3(-8.7,.92,12.65),.53,1)
	prop("office/mug_alt",Vector3(-8.45,.93,12.89),.14,1)
	prop("office/glass",Vector3(-7.55,.92,12.65),.16,1)
	prop("office/water_cooler_bottle",Vector3(-7,.92,12.65),.35,1)
	world.target("coffee",Vector3(-8.7,1.36,12.94),"咖啡机 · 恢复体力，但会发出噪声")
	prop("office/couch_green",Vector3(-7.25,0,15.36),.87,1,PI,true)
	prop("office/armchair_green",Vector3(-4.15,0,15.1),.9,1,PI-.35,true)
	prop("office/desk2_weathered",Vector3(-5.5,0,13.2),.68,1,0,true)
	prop("office/books",Vector3(-5.4,.7,13.2),.24,-1)
	prop("office/TV",Vector3(-9.55,1.05,14.8),.64,-1,PI/2)
	prop("office/wall_clock",Vector3(-6.6,2.4,12.13),.42,-1)
	sign_at("休 息 时 间  /  请 勿 关 灯",Vector3(-6.5,2.68,15.86),PI)
	search_point("supply_4",Vector3(-3.15,.02,12.55),"遗留的应急箱 · 按住 E 搜索","scifi/Prop_Crate")
	# Supply and power rooms share battered ducts, valves and electrical storage.
	prop("scifi/Prop_Shelves_ThinTall",Vector3(9.1,0,15.3),2.18,1,PI,true)
	prop("scifi/Prop_Crate_Tarp",Vector3(8.7,0,12.8),.78,-1,0,true)
	prop("industrial/Prop_Barrel_Large",Vector3(9.55,0,14.25),1.03,1,0,true)
	prop("scifi/Prop_Barrel2_Closed",Vector3(8.95,0,14.3),.85,1,0,true)
	prop("industrial/Prop_Crate3",Vector3(5.0,0,15.35),.58,-1,0,true)
	prop("urban/Construction_cone",Vector3(3.2,0,12.5),.55,1)
	prop("urban/Traffic_cone_square_rubber",Vector3(3.55,0,12.85),.48,1)
	prop("urban/Type_2_barrier_top_bottom",Vector3(6.6,0,15.54),1.0,1,PI)
	search_point("supply_5",Vector3(4,.78,12.7),"维修物资箱 · 按住 E 搜索")
	prop("office/file_cabinet_smaller",Vector3(4,0,12.7),.77,1,0,true)
	search_point("supply_6",Vector3(6.5,.81,12.65),"备用保险丝 · 按住 E 领取","scifi/Prop_HealthPack_Tube")
	surface(Vector3(6.5,.75,12.65),Vector3(2.5,.12,.7))
	preload("res://scripts/held_prop_factory.gd").rest_on(self,library,"flashlight",Vector3(5.85,.81,12.65),.35)
	prop("exploration/Flashlight_Poquet",Vector3(7.2,.82,12.65),.24,-1)
	sign_at("保险丝送至配电盘 / 需两枚",Vector3(6.2,2.35,12.13))
	hide_point("hide_supply",Vector3(3.15,0,15.25))
	search_point("supply_7",Vector3(3.75,.77,-7.8),"电工补给 · 按住 E 搜索")
	prop("office/file_cabinet_smaller",Vector3(3.75,0,-7.8),.76,1,0,true)
	search_point("supply_8",Vector3(-9.1,.58,-11.1),"待核验室遗物 · 按住 E 搜索")
	prop("office/file_cabinet_smaller",Vector3(-9.1,0,-11.1),.57,1,0,true)
	search_point("supply_9",Vector3(6.1,.02,-1.3),"备用保险丝 · 按住 E 领取","scifi/Prop_HealthPack_Tube")
	prop("industrial/Column_Pipes",Vector3(9.45,0,-1.15),2.7,1,0,true)
	prop("industrial/Prop_Vent_Big",Vector3(6.1,2.45,-8.6),.8,-1)
	prop("industrial/Prop_Vent_Small",Vector3(9.7,2.5,-5.8),.4,-1,PI/2)
	prop("urban/valve_red_with_handle",Vector3(3.05,.7,-1.8),.65,-1)
	prop("urban/valve_blue_with_handle",Vector3(3.05,.7,-2.7),.45,-1)
	world.target("valve",Vector3(3.1,1.12,-1.65),"冷却阀 · 按住 E 排除线路过热")
	prop("urban/pipe_rusted",Vector3(3.0,.15,-1.8),1.1,1)
	prop("urban/pipe_corner_rusted",Vector3(3.0,1.8,-1.8),.55,-1)
	prop("urban/pipe_intersection_T_rusted",Vector3(3.0,1.8,-2.7),.56,-1)
	prop("urban/pipe_endpiece_with_handle_rusted",Vector3(3.0,.4,-3.1),.44,-1)
	for i in range(5):
		prop("urban/duct_long",Vector3(1.72,2.7,-13.8+i*5.4),.50,1,PI/2)
	prop("urban/duct_corner_sharp",Vector3(1.47,2.75,12.2),.55,-1)
	prop("urban/vent_cover",Vector3(-2.145,.37,-6.2),.48,-1,PI/2)
	prop("urban/vent_cover_see_through_damaged",Vector3(2.145,.37,-11.4),.48,-1,-PI/2)
	for i in range(3):
		prop(["urban/trashbag_1","urban/trashbag_2","urban/metaltrashcan_overflowing"][i],Vector3(-1.75,0,-16.3+i*.7),.46,-1)
	# Recoverable field recordings: investigate side rooms to suppress replay pollution.
	var tape_spots=[Vector3(-7.95,1.39,6.45),Vector3(-8.1,.92,-4.10),Vector3(7.3,1.52,-15.25),Vector3(-5.6,.72,13.55),Vector3(7.35,.81,12.7)]
	for i in range(tape_spots.size()):
		recording("tape_"+str(i),tape_spots[i])
	prop("devices/radio",Vector3(-9.1,.92,12.72),.32,0)
	prop("exploration/Spirit_Box",Vector3(7.6,.82,12.65),.24,-1)
	prop("horror/lock",Vector3(-2.09,1.0,-3.35),.16,-1,PI/2)
	prop("horror/key",Vector3(-6.8,.90,-4.0),.12,-1)
	prop("horror/knife",Vector3(-8.15,.89,-4.15),.25,-1)
	world.target("radio",Vector3(-9.1,1.19,12.93),"收音机 · 延迟广播，转移实体注意")
	sign_at("录音封存三份，可净化监控线路。",Vector3(6.5,2.1,3.16))

func _process(_delta):
	if not world or world.game.state.is_empty(): return
	var s=world.game.state
	for key in lockers:
		var rig=lockers[key]; var goal=0.0; var occupant=0
		for p in world.game.players.values():
			if p.hidden and p.hide_key==key:
				occupant=p.peer_id; goal=1.0 if p.hide_cabinet.get("phase","") in ["enter_open","enter","exit_open","exit"] else rig.closed_gap()
		var check={}
		if occupant!=0 and is_instance_valid(world.game.lockers):
			check=world.game.lockers.check_for(world.game.players[occupant])
			if check.get("stage","")=="opening":
				var pull=world.game.lockers.FORCE-float(check.until)+s.elapsed
				goal+=smoothstep(0.,world.game.lockers.FORCE,pull)*.28+.016*sin(pull*31.)
		if fittings.has(key): fittings[key].sync(occupant!=0,check,s.get("elapsed",0.))
		rig.advance(goal,_delta,occupant)
	for key in collected_nodes:
		var opened=s.get("searched",{}).has(key) if key.begins_with("supply_") else s.get("tapes",[]).has(key)
		if key.begins_with("tape_"): collected_nodes[key].visible=not opened
		else:
			supply_lights[key].modulate=Color("676a78") if opened else Color("e3c187")
			var items: Dictionary=s.get("containers",{}).get(key,{}).get("items",{})
			var count=0
			for value in items.values(): count+=int(value)
			var fuse=int(items.get("fuse",0))
			var box_name="保险丝箱" if key in ["supply_6","supply_9"] or fuse>0 else "物资箱"
			world.targets[key].title=(box_name+" · E 存取 · %s 份" % count) if opened else box_name+" · 按住 E 搜索"
			if key in ["supply_6","supply_9"]:
				supply_lights[key].text="保险丝 / FUSE"+(" · 空" if fuse==0 else " ×1")
				supply_lights[key].modulate=Color("e3c187") if fuse>0 else Color("676a78")
			if stock_plates.has(key):
				var plate=stock_plates[key]
				if plate.has("carrier"):
					plate.carrier.sync(world.game,_delta,opened,items)
				else:
					preload("res://scripts/campaign/safe07_floor_print.gd").refresh_stock(plate,opened,fuse)
	world.targets.valve.title="冷却阀 · 按住 E 排障" if s.get("overheat",false) else "冷却阀 · 温度正常"
	world.targets.medical_station.title="应急稳定站 · 剩余 %s 份" % s.get("medical_uses",0)
	for i in range(5):
		var key="tape_"+str(i)
		world.targets[key].title="交接录音 · 已封存" if s.get("tapes",[]).has(key) else "交接录音 · 按住 E 封存"
