extends "res://scripts/campaign/safe07_stations.gd"
## Internal partitions. Clear widths are measured between jambs, not
## centerlines. Both the old doors and the through corridors stay usable.
const GLAZING=0
const MASONRY=1
const BLINDS=2
const EAST=-PI*.5
const SUITES=["Transfer","DispatchDock","UpperDock","Intake","Security","Staff","Power","Records","Observation","Clinic","Offices","Isolation","Stacks","Waterworks"]
var ceiling=3.2
var region="corridor"

static func fit(at: Node3D,materials: Dictionary,frames: Array):
	for job in fit_steps(at,materials,frames): job.call()

static func fit_steps(at: Node3D,materials: Dictionary,frames: Array) -> Array:
	var jobs=[_clear_screens.bind(at)]
	for key in SUITES: jobs.append(_build_suite.bind(at,key,materials,frames))
	return jobs

static func _clear_screens(at: Node3D):
	# Full isolation partitions supersede two loose decorative privacy
	# screens. Clear only the original curtains, their rails and uprights:
	# they have no collider, but would visually close the new doorways.
	for part in at.get_node("../Areas/ward/Props").get_children():
		if not part is Node3D: continue
		var pos=part.position
		if not is_equal_approx(pos.x,28.8): continue
		for z in [-43.2,-38.2]:
			if absf(pos.z-z)<.001 and part.get_meta("asset_key","")=="haunted/curtain":
				part.hide()
			elif part is MeshInstance3D and part.mesh is CylinderMesh:
				if absf(pos.z-z)<.001 or absf(absf(pos.z-z)-1.5)<.001: part.hide()
	var monitor=at.get_node_or_null("../Areas/office/Props/haunted_monitor_032")
	if monitor and monitor.position.is_equal_approx(Vector3(-11,.94,-34)): monitor.hide()

static func _build_suite(at: Node3D,key: String,materials: Dictionary,frames: Array):
	var section=new()
	section.begin(at,key,materials)
	match key:
		"Transfer": section.transfer()
		"DispatchDock": section.dispatch_dock(frames)
		"UpperDock": section.upper_dock(frames)
		"Intake": section.intake()
		"Security": section.security()
		"Staff": section.staff()
		"Power": section.power()
		"Records": section.records()
		"Observation": section.observation()
		"Clinic": section.clinic()
		"Offices": section.offices()
		"Isolation": section.isolation()
		"Stacks": section.stacks()
		"Waterworks": section.waterworks()
	section.finish()

func cross(z: float,left: float,right: float,style=GLAZING):
	panel(Vector3((right+left)*.5,0,z),0.,right-left,style)

func along(x: float,top: float,bottom: float,style=GLAZING):
	panel(Vector3(x,0,(top+bottom)*.5),EAST,bottom-top,style)

func panel(at: Vector3,angle: float,w: float,style: int):
	locate(at,angle)
	var start=0.
	if style!=MASONRY:
		screen(at,angle,w,false,style==BLINDS)
		start=3.2
	if start>=ceiling: return
	# Reuse the matching zone's actual limewash, including age, seams
	# and the measured height of the white band above the dado.
	var group=room.get_node("../../Areas/"+region+"/Walls")
	var mat=group.get_child(0).material_override
	var extent=Vector3(w,ceiling-start,.158)
	var center=Vector3.UP*((ceiling+start)*.5)
	var wall=MeshInstance3D.new(); wall.mesh=BoxMesh.new()
	wall.mesh.size=extent; wall.material_override=mat
	wall.transform=pose*Transform3D(Basis.IDENTITY,center)
	room.add_child(wall)
	if start>0.: return
	solid(center,extent)
	box(Vector3(0,.09,0),Vector3(w,.18,.193),RUBBER)
	box(Vector3(0,1.05,0),Vector3(w,.125,.221),MOSS,GLAZED)
	box(Vector3(0,1.09,0),Vector3(w,.019,.226),GOLD,METAL)
	box(Vector3(0,ceiling-.11,0),Vector3(w,.22,.174),OXIDE,SHEET)

func threshold(at: Vector3,yaw: float,w: float,title: String,reverse=""):
	locate(at,yaw)
	var top=2.429
	box(Vector3(0,(ceiling+top)*.5,0),Vector3(w,ceiling-top,.161),SAGE,SHEET)
	for x in [-w*.5,w*.5]:
		box(Vector3(x,1.23,0),Vector3(.111,2.46,.258),OXIDE,GLAZED)
		box(Vector3(x,.277,0),Vector3(.119,.554,.269),ALLOY,BRUSH)
		solid(Vector3(x,1.23,0),Vector3(.111,2.46,.258))
		for signum in [-1,1]:
			box(Vector3(x,1.362,signum*.132),Vector3(.025,1.518,.01),GOLD,BRUSH)
	box(Vector3(0,top,0),Vector3(w+.12,.146,.261),OXIDE,GLAZED)
	box(Vector3(0,top-.079,0),Vector3(w*.717,.024,.148),MILK,STRIP)
	box(Vector3(0,.006,0),Vector3(w,.012,.241),ALLOY,BRUSH)
	for side in [-1,1]:
		locate(at,yaw)
		box(Vector3(0,.013,.086*side),Vector3(w,.011,.021),RUBBER)
		var label=title if side==1 else reverse
		if label.is_empty(): continue
		locate(at,yaw if side==1 else yaw+PI)
		plaque(Vector3(0,2.724,.092),minf(w-.11,2.29),label,.305)

func transfer():
	# Service hatches on the stretcher route keep a cart on the clean
	# side of the line while another passes under the lighted transom.
	cross(-23.99,11.05,14.65,BLINDS)
	along(14.65,-25.74,-23.99,MASONRY)
	stretcher(Vector3(12.33,0,-24.95),0.)
	notice(Vector3(9.52,0,-23.71),EAST,2.58,"转 运 廊    /    隔 离  ↑","医 务   /   观 察 厅")
	oxygen(Vector3(20.47,0,-27.72),PI*.5)
	wash(Vector3(25.238,0,-26.1),EAST)
	along(17.83,-25.74,-24.75,MASONRY)
	along(17.83,-22.24,-21.3,MASONRY)
	threshold(Vector3(17.83,0,-23.495),EAST,2.51,"隔 离 转 运","医 务 冷 链")

func upper_dock(frames: Array):
	for item in frames:
		if item[0].z> -30.: threshold(item[0],item[1],item[2],item[3],"")
	files_chest(Vector3(-26.97,0,-9.161),PI*.5,4)
	notice(Vector3(-25.72,0,-7.61),0.,2.33,"复 核 交 收","收 容 区")

func dispatch_dock(frames: Array):
	for item in frames:
		if item[0].z<= -30.: threshold(item[0],item[1],item[2],item[3],"")
	records_cart(Vector3(-6.23,0,-54.927),0.)
	files_chest(Vector3(-7.46,0,-50.44),PI,7)

func intake():
	region="reception"
	# Visitors leave the lift, turn west through the acoustic vestibule,
	# then north to the interview window. Keep 2.19 m clear at the turn.
	along(-4.,12.22,13.43,BLINDS)
	along(-4.,15.73,17.56,MASONRY)
	threshold(Vector3(-4.,0,14.58),PI*.5,2.30,"登 记 处    ↑","07 电 梯")
	locate(Vector3.ZERO)
	var blue=Color("2b5ea2")
	# The registration lane has white chevrons on blue. The independent
	# orange route across the lock remains visible on emergency current.
	for run in [[-3.46,14.58,5.23,.223],[-6.06,12.11,.223,5.16],[-4.75,9.64,2.8,.223]]:
		box(Vector3(run[0],.008,run[1]),Vector3(run[2],.007,run[3]),blue)
	for bend in [Vector3(-2.216,.014,14.58),Vector3(-5.183,.014,14.58),Vector3(-6.06,.014,13.03),Vector3(-6.06,.014,11.86),Vector3(-6.06,.014,10.335),Vector3(-4.439,.014,9.64)]:
		var heading=PI*.5 if bend.z>14. else -PI*.5 if bend.z<10. else 0.
		locate(bend,heading)
		for d in [-1.,1.]:
			box(Vector3(.042*d,0,.0),Vector3(.037,.005,.117),MILK,PAINT,Basis(Vector3.UP,.78*d))
	seats(Vector3(-7.53,0,14.238),PI*.5,5)
	cross(16.38,-8,-6.03,BLINDS)
	threshold(Vector3(-5.015,0,16.38),PI,2.03,"担 架 交 接","留 观 出 口")
	stretcher(Vector3(-6.126,0,18.12),0.)
	oxygen(Vector3(-7.581,0,17.438),PI*.5)
	task_light(room,Vector3(-5.86,2.685,11.55),3.11,.81,false)
	# Rear file intake and the public seating have separate aisles.
	along(-10.51,2.,4.94,MASONRY)
	along(-10.51,4.94,7.97)
	cross(6.61,-17.,-15.67)
	cross(6.61,-13.31,-10.51)
	threshold(Vector3(-14.49,0,6.61),0.,2.36,"原 始 回 执","候 诊 厅")
	files_chest(Vector3(-11.027,0,4.278),EAST,5)
	records_cart(Vector3(-16.36,0,5.22),PI*.5)
	notice(Vector3(-9.111,0,8.54),PI*.5,2.936,"←   等 候      档 案   →","登 记 处    /    电 梯")

func security():
	region="security"
	# Keep both flank aisles continuous around the observation console.
	cross(.64,6.33,11.96,BLINDS)
	along(6.33,.64,3.527)
	along(11.96,.64,5.47)
	cross(5.47,6.33,8.55)
	cross(5.47,10.78,11.96)
	threshold(Vector3(9.665,0,5.47),0.,2.23,"监 控 值 守","员 工 通 道")
	lockers(Vector3(5.692,0,7.479),PI,5)
	# Incoming equipment is sorted behind the B-07 bank. An open cart
	# lane runs through to the panel and the old freight door.
	region="supply"
	cross(1.74,19.,21.11,MASONRY)
	cross(1.74,23.16,25.)
	threshold(Vector3(22.135,0,1.74),0.,2.05,"到 货 清 点","备 件 领 用")
	along(25.37,-1.98,-.41,BLINDS)
	records_cart(Vector3(26.592,0,1.471),PI)
	lockers(Vector3(27.517,0,-.356),EAST,4)

func staff():
	region="lounge"
	lockers(Vector3(7.52,0,9.943),PI*.5,6)
	seats(Vector3(9.353,0,11.448),PI,4)
	wash(Vector3(14.24,0,9.371),EAST)
	along(10.95,12.,14.47)
	along(10.95,16.69,19.879,BLINDS)
	threshold(Vector3(10.95,0,15.58),EAST,2.22,"员 工 休 息","茶 水 间")
	cross(14.47,9.384,10.95)
	threshold(Vector3(8.324,0,14.47),0.,2.12,"茶 水 储 备")
	# Blue tile splash-back behind the sideboard.
	wash(Vector3(7.523,0,18.621),PI*.5)
	# The clock and canteen prints travel with the night-shift settee.

func power():
	region="power"
	# East switch gallery, separated from the engine plinths; west
	# access leaves the old fire door and both rear service panels clear.
	cross(-12.47,11.,12.24,MASONRY)
	cross(-12.47,14.62,18.92)
	threshold(Vector3(13.43,0,-12.47),0.,2.38,"发 电 机 组","西 侧 出 口")
	along(18.92,-15.61,-12.47,BLINDS)
	cross(-12.47,18.92,21.33,MASONRY)
	cross(-12.47,23.86,25.36)
	threshold(Vector3(22.595,0,-12.47),0.,2.53,"备 用 配 电","设 备 通 道")
	along(18.92,-11.22,-8.,MASONRY)
	lockers(Vector3(11.52,0,-14.822),PI*.5,6)
	records_cart(Vector3(17.744,0,-8.478),PI)
	notice(Vector3(16.,0,-7.693),0.,3.266,"←  机 组       开 关 室  →","安 保 值 守    ↑")

func records():
	region="archive"
	# A T-shaped staff aisle lets the file clerk cross between the
	# sealed-order desk, document return, and the rack room behind it.
	along(-20.41,-11.48,-7.61,MASONRY)
	along(-20.41,-5.25,-3.,BLINDS)
	threshold(Vector3(-20.41,0,-6.43),PI*.5,2.36,"收 容 复 核","名 单 留 底")
	cross(-11.48,-20.41,-17.92)
	cross(-11.48,-15.62,-12.,MASONRY)
	threshold(Vector3(-16.77,0,-11.48),0.,2.30,"库 房","出 楼 封 存")
	along(-14.29,-9.88,-7.36)
	along(-14.29,-5.12,-3.,MASONRY)
	threshold(Vector3(-14.29,0,-6.24),PI*.5,2.24,"转 运 核 对","观 察 厅")
	records_cart(Vector3(-21.052,0,-10.031),EAST)
	files_chest(Vector3(-17.498,0,-3.508),PI,6)
	# Numbered receiving bench across from the loading door. Leave the
	# aisle at x = -19.5 open for deliveries from the west archive link.
	locate(Vector3(-16.88,0,-14.66))
	counter(Vector3.ZERO,3.386,.904,1.05,SAGE)
	solid(Vector3(0,.452,0),Vector3(3.386,.904,1.05),"counter")
	files(Vector3(-.93,.907,-.266),19,2)
	for x in [-1.342,1.342]: crate(Vector3(x,.905,.052),KRAFT if x>0. else NAVY)
	tray(Vector3(-.431,.908,.216),.684,.431,OXIDE)
	day_sheet(Vector3(.335,.905,.219),.09,1)
	stamp(Vector3(.71,.905,.232))
	box_light(Vector3(0,2.672,.045),2.625)
	task_light(room,Vector3(-16.88,2.572,-14.57),3.372,1.124)
	region="holding"
	cross(-6.12,-34.88,-32.3,BLINDS)
	along(-30.53,-2.07,.98,BLINDS)
	wash(Vector3(-33.759,0,-7.463),0.)
	seats(Vector3(-29.863,0,-.324),PI*.5,3)

func observation():
	region="hub"
	# A low-ceilinged observation gallery projects into the tall hall.
	# A 360-degree path remains around the chair.
	cross(-9.43,-7.83,-4.82)
	along(-2.81,-13.,-9.43,BLINDS)
	threshold(Vector3(-3.815,0,-9.43),0.,2.01,"监 控 基 准","观 察 厅")
	instruments(Vector3(-6.227,0,-9.952),PI)
	locate(Vector3(-4.078,0,-12.593))
	counter(Vector3.ZERO,1.872,.887,.593,MOSS)
	solid(Vector3(0,.444,0),Vector3(1.872,.888,.593),"counter")
	files(Vector3(.008,.891,-.069),7,4)
	day_sheet(Vector3(.689,.89,.027),-.148,2)
	locate(Vector3(-5.333,0,-11.176))
	box(Vector3(.27,3.222,0),Vector3(4.691,.071,3.679),OXIDE,BRUSH)
	box_light(Vector3(.88,2.755,.17),1.44)
	task_light(room,Vector3(-4.453,2.622,-11.),3.73,.822,false)

func clinic():
	region="medical"
	# One orthogonal through-lane flanked by preparation and treatment.
	# The bed faces east. Enter from its north side for the work-order
	# panels, leaving the footboard clear of the screen.
	along(6.77,-35.9,-35.31,MASONRY)
	along(6.77,-33.08,-31.04,BLINDS)
	threshold(Vector3(6.77,0,-34.195),PI*.5,2.23,"诊 疗","冷 链")
	threshold(Vector3(6.77,0,-29.96),PI*.5,2.16,"病 床","诊 疗 出 口")
	cross(-28.88,3.,6.77)
	cross(-28.88,8.91,14.86,MASONRY)
	threshold(Vector3(7.7,0,-28.88),0.,2.42,"医 务 冷 链","物 资 走 廊")
	oxygen(Vector3(4.411,0,-29.362),PI)
	records_cart(Vector3(10.392,0,-29.47),PI)

func offices():
	region="office"
	along(-14.1,-37.98,-33.04,BLINDS)
	along(-14.1,-30.83,-29.)
	threshold(Vector3(-14.1,0,-31.935),PI*.5,2.21,"人 事 科","内 线 机 房")
	cross(-29.,-21.,-17.78,MASONRY)
	cross(-29.,-15.58,-14.1)
	threshold(Vector3(-16.68,0,-29.),0.,2.2,"人 事 科","旧 档 案 室")
	cross(-31.,-11.9,-8.54)
	files_chest(Vector3(-10.251,0,-29.434),PI,6)
	files_chest(Vector3(-20.562,0,-33.031),PI*.5,6)
	records_cart(Vector3(-15.177,0,-37.459),0.)
	locate(Vector3(-11.,0,-34.))
	# Line printer and switchboard. Keep the actual terminal and chair
	# in place and run the teletype cabling down behind the bench.
	counter(Vector3(-1.423,0,0),.863,.887,1.196,OXIDE)
	solid(Vector3(-1.423,.443,0),Vector3(.863,.886,1.196),"counter")
	soft(Vector3(-1.422,1.049,-.145),Vector3(.741,.326,.653),.042,ALLOY,GLAZED)
	box(Vector3(-1.424,1.215,-.03),Vector3(.537,.021,.327),RUBBER)
	box(Vector3(-1.424,1.225,.048),Vector3(.438,.009,.207),IVORY)
	for i in 7: box(Vector3(-1.423,1.231,-.016+.021*i),Vector3(.283+.061*(i%3),.002,.007),INK)
	tube([Vector3(-1.42,1.026,-.454),Vector3(-1.412,.92,-.655),Vector3(-.056,.889,-.654),Vector3(-.057,.961,-.41)],.017,RUBBER,PAINT)
	files(Vector3(.447,.884,-.309),7,4)
	day_sheet(Vector3(.644,.884,.192),.146,3)
	box_light(Vector3(-.437,2.643,.059),2.31)
	task_light(room,Vector3(-11.437,2.53,-33.907),3.174,1.163)

func isolation():
	region="ward"; ceiling=3.7
	# Two complete isolation rooms, an observation gallery, an
	# anteroom with its own service bay, and separate return circulation.
	along(29.185,-45.92,-43.94,BLINDS)
	along(29.185,-41.78,-38.59)
	along(29.185,-36.43,-34.45,BLINDS)
	# A metal clip across the glazing bar, with the signed sheet fitted
	# after the room batch so its two-sided paper never catches the glass.
	locate(Vector3(29.185,0,-40.185),EAST)
	box(Vector3(0,1.493,.082),Vector3(.551,.387,.027),NAVY,GLAZED)
	box(Vector3(0,1.681,.109),Vector3(.163,.04,.032),ALLOY,BRUSH)
	cross(-39.54,29.185,34.,MASONRY)
	cross(-34.45,29.185,34.,MASONRY)
	threshold(Vector3(29.185,0,-42.86),EAST,2.16,"隔 离 一 室","护 理 站")
	threshold(Vector3(29.185,0,-37.51),EAST,2.16,"隔 离 二 室","护 理 站")
	along(24.7,-45.9,-42.62,MASONRY)
	along(24.7,-40.24,-36.16)
	cross(-36.16,20.,24.7,BLINDS)
	threshold(Vector3(24.7,0,-41.43),PI*.5,2.38,"隔 离 机 务","病 区")
	cross(-32.64,21.48,25.42)
	cross(-32.64,27.94,33.94,BLINDS)
	threshold(Vector3(26.68,0,-32.64),0.,2.52,"病 区","转 运 缓 冲")
	instruments(Vector3(24.149,0,-38.319),EAST)
	wash(Vector3(20.507,0,-38.102),PI*.5)
	oxygen(Vector3(32.252,0,-40.061),PI)
	oxygen(Vector3(32.252,0,-34.916),PI)
	stretcher(Vector3(30.63,0,-31.499),PI)
	lockers(Vector3(33.469,0,-31.264),EAST,4)
	notice(Vector3(26.957,0,-35.89),0.,3.22,"←   护 理 站       病 室   →","转 运    /    病 区 出 口",ceiling)

func stacks():
	region="dense"; ceiling=3.7
	cross(-46.91,-17.97,-14.55,BLINDS)
	cross(-46.91,-12.29,-10.)
	threshold(Vector3(-13.42,0,-46.91),PI,2.26,"调 卷 核 准","密 集 书 库")
	along(-16.47,-56.,-52.16,MASONRY)
	along(-16.47,-49.94,-46.91)
	threshold(Vector3(-16.47,0,-51.05),PI*.5,2.22,"← 封 存 区","调 卷 区 →")
	files_chest(Vector3(-24.519,0,-51.276),PI*.5,9)
	records_cart(Vector3(-17.489,0,-55.462),0.)
	records_cart(Vector3(-15.866,0,-44.982),PI)
	locate(Vector3(-10.479,0,-44.4),EAST)
	counter(Vector3.ZERO,2.369,.893,.705,NAVY)
	solid(Vector3(0,.446,0),Vector3(2.369,.893,.705),"counter")
	files(Vector3(-1.036,.896,-.036),8,3)
	day_sheet(Vector3(.691,.895,.016),.256,1)

func waterworks():
	region="pump"; ceiling=3.7
	cross(-53.73,0.,2.21)
	cross(-53.73,4.62,6.28,BLINDS)
	cross(-53.73,9.03,13.45)
	threshold(Vector3(3.415,0,-53.73),0.,2.41,"进 水 泵","维 护 廊")
	threshold(Vector3(7.655,0,-53.73),0.,2.75,"回 流 机 组","维 护 廊")
	along(13.45,-53.73,-50.08,MASONRY)
	cross(-49.13,0.,3.21,BLINDS)
	cross(-49.13,5.45,7.11)
	threshold(Vector3(4.33,0,-49.13),PI,2.24,"维 修 更 衣","循 环 泵 房")
	lockers(Vector3(6.039,0,-46.521),PI,3)
	wash(Vector3(.546,0,-47.863),PI*.5)
	notice(Vector3(10.69,0,-51.275),PI*.5,3.644,"回 流 调 度    /    泵 房","病 区 出 口    ↑",ceiling)
