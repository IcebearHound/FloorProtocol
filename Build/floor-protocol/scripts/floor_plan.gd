extends Node3D
## HY-07 field index. Walls, apertures, circuits, room names and storey masks
## now come from the same editable section sheets. There is no flattened twin.
const Section=preload("res://scripts/campaign/section_grade.gd")
const Hardware=preload("res://scripts/sliding_door.gd")
const Air=preload("res://scripts/campaign/safe07_airlock.gd")
const BOUNDS=Rect2(-42.,-28.,84.,48.)
const SPAWN=Vector3(0,0,16)
const CUSTODY=Vector3(-7.84,0,-13.035)
const RELEASE=Vector3(-7.79,0,-8.783)
const GATE=Vector3(10.5,0,-13.)
const MONSTER_SPAWNS=[Vector3(-28,-4.2,-5.5),Vector3(40.5,-4.2,-11),Vector3(30,-8.4,-11)]
const BEATS=[
	[[-8,0],[-16,.5],[-26,2],[-38,2],[-30,-7],[-38,-17.5],[-17,-17.5],[-5,-17.5],[19,-17.5],[29,-14],[30,-3],[21,2],[13,.5],[7,0],[-8,-8.5]],
	[[-39,-17.5],[-28,-5.5],[-24,-14],[-15,-17.5],[-3,-17.5],[0,-9],[-3,-2.5],[6,8],[13.5,-2.5],[28.5,-6],[31,-17.5],[25.5,-17.5],[40.5,-11]],
	[[-28.5,-17.5],[-39,-17.5],[-30,-7],[-25,-2.5],[-9,-17.5],[1.5,-11],[-5,-2.5],[9,-2.5],[19,-17.5],[30,-11],[39,-2.5]]
]
const CODES={
	"来访前厅":"elevator","07 问询登记":"reception","玻璃核验室":"verification",
	"安保值守室":"security","员工休息室":"lounge","八角观察厅":"hub","授权档案室":"archive",
	"身份待核验室":"holding","密集档案库":"dense","旧办公室":"office","人事科":"personnel",
	"03 封存":"seal","交档厅":"records","B-07 寄存":"deposit","入闸":"inbound","出闸":"outbound",
	"医务冷链":"medical","诊疗室":"treatment","隔离廊":"ward","护理站":"nursing",
	"负压机房":"exhaust","备用配电室":"power","进水泵房":"pump","回流机组":"backflow",
	"设备仓":"supply","电话交换室":"switchroom","旁路泄压":"pressure","备用出口":"fallback",
	"底联签收室":"counterfoil","沉降观测梯":"sounding","投影复核廊":"contact"
}
const FLOORING={"records":"wood","office":"wood","board":"tile","iron":"grating","water":"grating","vault":"concrete","lock":"grating"}
const UNMARKED={"id":"outside","title":"未标注区域","floor":"concrete","wall":"concrete","ch":-1,"hall":false,"level":0}
var world: Node3D
var zones: Array[Dictionary]=[]
var portals: Array[Dictionary]=[]
var routes: Array[Vector3]=[]
var floors: Array[Node]=[]
var directory={}
var frames={}
var footprints={}
var booths={}
var lookup={}
var drawings={}

func poly(points: Array) -> PackedVector2Array:
	var out=PackedVector2Array()
	for p in points: out.append(Vector2(p[0],p[1]))
	return out

func register_index(floor_node: Node3D) -> Dictionary:
	var level=int(String(floor_node.name).substr(1))
	floors.append(floor_node)
	var indexed={}
	for m in floor_node.get_node("Index").get_children():
		var title=String(m.get_meta("caption"))
		var category=String(m.get_meta("category"))
		var index=int(m.get_meta("plan_id"))
		var center=Vector2(m.global_position.x,m.global_position.z)
		var extent=m.get_meta("extent")
		var size=Vector2(extent.x,extent.z)
		var b=Rect2(center-size*.5,size)
		var polygon=PackedVector2Array([b.position,Vector2(b.end.x,b.position.y),b.end,Vector2(b.position.x,b.end.y)])
		var id=CODES.get(title,"b%d_%02d"%[level,index])
		var channel=channel_for(level,center)
		var building=String(m.get_meta("skin"))
		var hall=level!=4 and (title.contains("廊") or title.ends_with("通道") or title in ["八角观察厅","双梯前室","门禁","交档厅","员工通道"])
		var part={"id":id,"title":title,"category":category,"ch":channel,"hall":hall,"level":level,
			"bounds":b,"poly":polygon,"skin":building,"floor":FLOORING.get(building,"tile"),"wall":"plaster","plan_id":index,
			"legend":m.get_meta("legend"),"die":m.get_meta("die")}
		directory[id]=part
		indexed[index]=part
		zones.append(part)
		# All enclosing walls are on a 0.5 m grid; split cells retain the
		# surveyed 4.8 m spacing of the five unlisted proof booths.
		for x in range(floori(b.position.x),ceili(b.end.x)):
			for z in range(floori(b.position.y),ceili(b.end.y)):
				var cell=Vector3i(x,level,z)
				if not lookup.has(cell): lookup[cell]=[]
				lookup[cell].append(part)
	return indexed

func register(floor_node: Node3D):
	var level=int(String(floor_node.name).substr(1))
	var indexed=register_index(floor_node)
	for marker in floor_node.get_node("Mounts").get_children():
		var key=String(marker.name)
		if not frames.has(key): frames[key]=marker
	for root in floor_node.get_node("Doors").get_children():
		var key=String(root.name)
		var kind=root.get_meta("mechanism")
		var panels=root.get_meta("rooms")
		if kind in ["dispatch","lift"]:
			booths[key]=root
			continue
		var door=Hardware.register(world,root)
		var before=indexed[int(panels[0])]
		var after=indexed[int(panels[1])]
		var portal={"key":key,"zone":before.id,"level":level,"pos":root.global_position,
			"normal":door.normal,"angle":door.angle,"width":door.opening_width,
			"negative":before,"positive":after,"gate":root.get_meta("gate")}
		portals.append(portal)
		if Air.ONEWAY.has(key): footprints[key]=portal
	if level<=BEATS.size():
		for pt in BEATS[level-1]: routes.append(Vector3(pt[0],Section.datum(level),pt[1]))

func direct(nav):
	for key in footprints: nav.restrict(footprints[key],Air.ONEWAY[key])

static func channel_for(level: int,p: Vector2) -> int:
	match level:
		1:
			if p.y>=2. and (absf(p.x)<12. or p.y>11.): return 1
			if p.x<=-12.: return 3
			if p.x>=12.: return 4
			return 0
		2: return 5 if p.x>=12. else 6
		3: return 7 if p.x>=12. else 2
	return -1

func room(point: Vector2,level: int) -> Dictionary:
	var cell=Vector3i(floori(point.x),level,floori(point.y))
	for bay in lookup.get(cell,[]):
		if bay.bounds.has_point(point): return bay
	return UNMARKED

func at(pos: Vector3) -> Dictionary:
	if Section.off_hook(pos): return directory.switchroom
	if pos.z>=20. and pos.z<=22.66 and absf(pos.x)<1.67 and Section.number(pos)==1:
		return directory.elevator
	return room(Vector2(pos.x,pos.z),Section.number(pos))

func contains(point: Vector2,level: int=1) -> bool:
	return room(point,level).level!=0

func named(id: String) -> Dictionary:
	return directory.get(id,{})

func mount(key: String) -> Vector3:
	return frames[key].global_position

func surface(pos: Vector3,flooring: bool=false) -> Material:
	var z=at(pos)
	return world.architecture.surfaces[z.floor if flooring else z.wall]
