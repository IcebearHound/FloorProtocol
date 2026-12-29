extends RefCounted
## Stock shared by the upper service hall, plant and the authored floor.
## Direction is part of the artwork: a door seen from the other side has
## a second print, never a mirrored one. The text below indexes the ink.
const Press=preload("res://scripts/campaign/safe07_print.gd")
const NEW_WINGS=["卷宗分拣","净水机房","货运厅"]
# Cut along the physical seams. No stencil, font or mirrored backplate:
# the icon, arrows, type and weathering were printed as a single image.
const ROWS={
	"counters":Press.COUNTERS,
	"concourse":[0,161,319,475,630,787,944,1098,1254],
	"pathways":[0,160,315,474,634,787,944,1096,1254],
	"wayback":[0,161,318,474,631,786,944,1096,1254],
	"domestic":[0,114,225,336,446,557,666,778,887],
	"zones":[0,157,314,471,627,783,939,1097,1254],
	"crossings":[0,139,275,415,545,671,793,909,1024],
	"portals":[0,113,224,336,446,557,666,777,887],
	"care":[0,113,225,335,446,557,667,778,887],
	"wards":[0,113,224,335,445,557,666,778,887],
	"service":[0,119,238,357,470,582,689,792,887]
}
const WIDTHS={"zones":627,"crossings":768}
const CATALOGUE={
	"counters":[
		"01接待登记","02医务检查","03集中配餐","03餐厅/住宿区",
		"07值守直线","07来访核验","A问询录音","B行李转运"
	],
	"concourse":[
		"↑01行李登记","02医务处置→","07接驳站/单向入区","接驳候车/单向入区",
		"值守直线↑七号梯↖","行李寄存","处置室","B交接存根"
	],
	"pathways":[
		"转运廊/隔离↑","医务/观察厅","复核交收","收容区",
		"登记处↑","担架/交接","←等候档案→","登记处/电梯"
	],
	"wayback":[
		"←机组开关室→","安保值守↑","←护理站病室→","转运/病区出口",
		"回流调度/泵房","病区出口↑","↑观察厅安保室→","↑电梯前厅/07"
	],
	"domestic":[
		"←西寝室","东寝室→","西寝室→","←东寝室",
		"仅限医护","凭证进入","后厨","机线室",
		"转运库","内勤专用","盥洗/更衣","洗涤",
		"厕位","医用供氧","A热咖啡","B区内广播"
	],
	"crossings":[
		"夜班接待/主大门","夜班接待/撤离方向","来访登记←","等候区",
		"员工通道/核验","低姿通行","接待→档案/西线","配电→病区/东线",
		"循环泵房/回流危险","请等待复核","观察对象：空置","07电梯",
		"1进线","3母联","R维护","DC充电/检测"
	],
	"portals":[
		"留观等候","员工更衣","密档出库","隔离转运",
		"医务冷链","档案装卸","医务转运","担架交接",
		"留观出口","原始回执","候诊厅","监控值守",
		"员工通道","到货清点","备件领用","员工休息"
	],
	"care":[
		"茶水间","茶水储备","发电机组","西侧出口",
		"备用配电","设备通道","收容复核","名单留底",
		"库房","出楼封存","转运核对","观察厅",
		"监控基准","诊疗","冷链","病床"
	],
	"wards":[
		"诊疗出口","物资走廊","人事科","内线机房",
		"旧档案室","隔离一室","护理站","隔离二室",
		"隔离机务","病区","转运缓冲","调卷核准",
		"密集书库","旧档","接收","进水泵"
	],
	"service":[
		"维护廊","回流机组","维修更衣","循环泵房",
		"转运档案","静默更衣柜","西区通信","隔离区负压",
		"泵房旁路","来访登记","身份复核","急救站",
		"冷却阀","电梯前厅","夜班入口","出楼档案"
	],
	"zones":[
		"区/电梯前厅","区/员工通道","区/夜班接待","区/安保值守室",
		"区/员工休息室","区/设备仓","区/八角观察厅","区/授权档案室",
		"区/身份待核验室","区/备用配电室","区/医务冷链室","区/废弃办公区",
		"区/隔离病区","区/密集档案库","区/循环泵房","区/夜间来访登记"
	]
}
static var stock={}

# Four printed floor selectors followed by the three annex plates
# and a broken locator. This is also the key on the wall plan.
static func index_tile(index: int) -> Rect2i:
	return Press.tile([0,768,1536],[0,255,512,769,1024],index)

static func _static_init():
	for i in NEW_WINGS.size():
		stock[NEW_WINGS[i]]=["annex",index_tile(i+4)]
	for sheet in CATALOGUE:
		var names=CATALOGUE[sheet]
		for index in names.size():
			var region: Rect2i
			if names.size()==8:
				region=Press.strip(ROWS[sheet],index)
			else:
				var w=int(WIDTHS.get(sheet,887))
				region=Press.tile([0,w,w*2],ROWS[sheet],index)
			stock[names[index]]=[sheet,region]
	stock["←封存区"]=["lift/plant",Press.plant(11)]
	stock["调卷区→"]=["lift/plant",Press.plant(10)]

static func place(host: Node3D,at: Vector3,size: Vector2,title: String,axes: Basis=Basis.IDENTITY,glow: float=.39) -> MeshInstance3D:
	var key=title.replace(" ","")
	var print_spec=stock[key]
	var insert=Press.face(host,at,size,print_spec[0],print_spec[1],axes,glow)
	insert.set_meta("legend",key)
	insert.add_to_group(&"safe07_enamel")
	return insert
