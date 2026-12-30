extends Node3D

# One spatial source for geometry, navigation, cameras, task locations and AI.
var world: Node3D
var zones: Array=[]
var corridors: Array[PackedVector2Array]=[]
var passage_names: Array[Dictionary]=[]
var portals: Array=[]
var routes: Array[Vector3]=[]
var surfaces={}
var wall_segments=[]
var removed_overlap=0.0
const BOUNDS=Rect2(-37,-66,74,90)
const SPAWN=Vector3(0,0,16)
const CUSTODY=Vector3(-32,0,-4)
const RELEASE=Vector3(-26,0,-3)
const GATE=Vector3(0,0,-16)
const MONSTER_SPAWNS=[Vector3(-17,-4.2,-33),Vector3(28,-4.2,-39),Vector3(8,-8.4,-54)]

func poly(points: Array) -> PackedVector2Array:
	var out=PackedVector2Array()
	for p in points: out.append(Vector2(p[0],p[1]))
	if Geometry2D.is_polygon_clockwise(out): out.reverse()
	return out

func zone(id: String,title: String,ch: int,points: Array,wall: String,flooring: String,color: String,energy: float):
	var shape=poly(points)
	zones.append({"id":id,"title":title,"ch":ch,"poly":shape,"wall":wall,"floor":flooring,"color":Color(color),"energy":energy})

func portal(key: String,area: String,x: float,z: float,normal: Vector2):
	portals.append({"key":key,"zone":area,"pos":Vector3(x,0,z),"normal":normal,"angle":atan2(-normal.y,normal.x)})

func corridor(points: Array,width: float=3.0):
	for i in range(points.size()):
		var at=Vector2(points[i][0],points[i][1])
		routes.append(Vector3(at.x,0,at.y))
		if i==0: continue
		var before=Vector2(points[i-1][0],points[i-1][1])
		var r=Rect2(before.min(at)-Vector2.ONE*width*.5,(at-before).abs()+Vector2.ONE*width)
		corridors.append(PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]))

func define():
	zone("elevator","电梯前厅",0,[[-4,20],[4,20],[4,11],[-4,11]],"plaster","tile","c9ba89",.85)
	zone("reception","夜班接待",1,[[-17,2],[4,2],[4,11],[-8,11],[-8,15],[-17,15]],"wallpaper","floor","d6a16b",.65)
	zone("security","安保值守室",1,[[4,-2],[12,-2],[15,1],[15,8],[4,8]],"plaster","tile","93a3c3",.55)
	zone("lounge","员工休息室",1,[[7,12],[15,12],[18,15],[18,21],[7,21]],"wallpaper","floor","bd8963",.4)
	zone("supply","设备仓",1,[[19,-2],[28,-2],[28,2],[25,2],[25,10],[19,10]],"concrete","concrete","b5ac87",.5)
	zone("hub","八角观察厅",0,[[-5,-13],[2,-13],[6,-9],[6,-3],[2,1],[-5,1],[-8,-2],[-8,-10]],"brick","tile","b48861",.32)
	zone("archive","授权档案室",3,[[-24,-19],[-12,-19],[-12,-8],[-10,-8],[-10,-3],[-24,-3]],"plaster","wood","b7a079",.42)
	zone("holding","身份待核验室",3,[[-35,-8],[-30,-8],[-28,-6],[-28,1],[-35,1]],"damp","tile","b07769",.32)
	zone("power","备用配电室",2,[[11,-21],[23,-21],[27,-17],[27,-8],[19,-8],[19,-5],[11,-5]],"concrete","grating","bfb37f",.58)
	zone("medical","医务冷链室",2,[[3,-36],[15,-36],[15,-29],[12,-26],[3,-26]],"plaster","tile","b6cbec",.65)
	zone("office","废弃办公区",4,[[-21,-38],[-8,-38],[-5,-35],[-5,-29],[-13,-29],[-13,-25],[-21,-25]],"wallpaper","wood","a5a28a",.4)
	zone("ward","隔离病区",5,[[20,-46],[31,-46],[34,-43],[34,-30],[20,-30]],"damp","tile","899fad",.38)
	zone("dense","密集档案库",6,[[-25,-56],[-10,-56],[-10,-43],[-18,-43],[-18,-46],[-25,-46]],"brick","concrete","ba7954",.3)
	zone("pump","循环泵房",7,[[0,-60],[13,-60],[17,-56],[17,-49],[10,-46],[0,-46]],"concrete","grating","839ac0",.4)
	portal("door_entry_side","elevator",4,16,Vector2.RIGHT)
	portal("door_entry","elevator",0,11,Vector2(0,-1))
	portal("door_reception","reception",0,2,Vector2.UP)
	portal("door_reception_back","reception",-14,2,Vector2(0,-1))
	portal("door_security","security",4,5,Vector2.LEFT)
	portal("door_security_back","security",10,-2,Vector2(0,-1))
	portal("door_supply_link","security",15,6,Vector2.RIGHT)
	portal("door_lounge","lounge",7,16,Vector2.LEFT)
	portal("door_supply","supply",19,6,Vector2.LEFT)
	portal("door_supply_back","supply",23,-2,Vector2(0,-1))
	for item in [["west",-8,-6,Vector2.LEFT],["east",6,-6,Vector2.RIGHT],["north",0,-13,Vector2.UP]]:
		portal("door_hub_"+item[0],"hub",item[1],item[2],item[3])
	portal("door_archive","archive",-10,-6,Vector2.RIGHT)
	portal("door_archive_back","archive",-19,-19,Vector2.UP)
	portal("door_archive_service","archive",-24,-6,Vector2.LEFT)
	portal("door_holding","holding",-28,-3,Vector2.RIGHT)
	portal("door_power","power",11,-9,Vector2.LEFT)
	portal("door_power_south","power",16,-5,Vector2.DOWN)
	portal("door_power_service","power",27,-13,Vector2.RIGHT)
	portal("door_medical","medical",7,-26,Vector2.DOWN)
	portal("door_medical_east","medical",15,-32,Vector2.RIGHT)
	portal("door_medical_north","medical",8,-36,Vector2.UP)
	portal("door_office","office",-17,-25,Vector2.DOWN)
	portal("door_office_east","office",-5,-32,Vector2.RIGHT)
	portal("door_office_north","office",-16,-38,Vector2.UP)
	portal("door_ward","ward",20,-34,Vector2.LEFT)
	portal("door_ward_back","ward",27,-46,Vector2.UP)
	portal("door_dense","dense",-10,-48,Vector2.RIGHT)
	portal("door_dense_back","dense",-20,-56,Vector2.UP)
	portal("door_pump","pump",0,-51,Vector2.LEFT)
	portal("door_pump_east","pump",17,-53,Vector2.RIGHT)
	portal("door_pump_south","pump",8,-46,Vector2.DOWN)
	corridor([[0,2],[0,-1]],3.4)
	corridor([[7,16],[3,16]]); corridor([[19,6],[15,6]])
	corridor([[-14,2],[-14,0],[-26,0],[-26,-6],[-24,-6]],2.8)
	corridor([[-28,-3],[-26,-3]],2.8)
	corridor([[-8,-6],[-10,-6]],3.2)
	corridor([[6,-6],[8,-6],[8,-9],[11,-9]],3.2)
	corridor([[10,-2],[10,-3],[16,-3],[16,-5]],2.8)
	corridor([[23,-2],[23,-4],[30,-4],[30,-13],[27,-13]],2.8)
	corridor([[0,-13],[0,-20],[-3,-20],[-3,-23],[7,-23],[7,-26]],3.4)
	corridor([[-19,-19],[-19,-22],[-17,-22],[-17,-25]],2.8)
	corridor([[-5,-32],[0,-32],[0,-23]])
	corridor([[15,-32],[17,-32],[17,-34],[20,-34]],3.2)
	corridor([[-16,-38],[-16,-40],[-7,-40],[-7,-48],[-10,-48]])
	corridor([[8,-36],[8,-40],[-7,-40]])
	corridor([[27,-46],[27,-53],[17,-53]],3.2)
	corridor([[-20,-56],[-20,-63],[-3,-63],[-3,-51],[0,-51]],2.8)
	corridor([[0,-32],[0,-40],[8,-40],[8,-46]])

# The unrecorded passage has real footing but is absent from the public
# corridor schedule, patrol routes, printed maps and evacuation mesh.
const Section=preload("res://scripts/campaign/safe07_levels.gd")
func contains(point: Vector2) -> bool:
	if Section.LOBBY.has_point(point): return true
	var ring=Section.switchroom(point)
	if ring>=0:
		var center=Section.EXCHANGE+Section.CORD*ring
		return maxf(absf(center.x-point.x),absf(center.z-point.y))>=Section.CORE
	if Section.SHAFT.has_point(point) or Section.QUEUE.has_point(point) or Section.SERVICE.has_point(point) or Section.LOWER.has_point(point): return true
	for z in zones:
		if Geometry2D.is_point_in_polygon(point,z.poly): return true
	# corridor() always emits axis-aligned rectangles, in min/max order.
	# Include both edges. A ray through a far corner can otherwise mark a
	# point well outside the corridor as floor (notably at -33, -59).
	for shape in corridors:
		if point.x>=shape[0].x and point.x<=shape[2].x and point.y>=shape[0].y and point.y<=shape[2].y: return true
	return false

func name_passage(bounds: Rect2,title: String,flooring="concrete"):
	passage_names.append({"bounds":bounds,"id":"corridor","title":title,"ch":0,"wall":"concrete","floor":flooring,"color":Color("a68b70")})

func at(pos: Vector3) -> Dictionary:
	var line=Vector2(pos.x,pos.z)
	if Section.switchroom(line)>=0 or Section.LOBBY.has_point(line):
		return {"id":"switchroom","title":"电话交换室","ch":0,"wall":"plaster","floor":"tile","color":Color("aa6843")}
	if Section.QUEUE.has_point(Vector2(pos.x,pos.z)):
		return {"id":"refund","title":"退号复核","ch":0,"wall":"plaster","floor":"tile","color":Color("31588c")}
	if Section.SHAFT.has_point(Vector2(pos.x,pos.z)):
		return {"id":"sounding","title":"沉降观测梯","ch":0,"wall":"concrete","floor":"concrete","color":Color("9e5f42")}
	if Section.unlisted(pos):
		return {"id":"counterfoil","title":"留置底联" if Section.LOWER.has_point(Vector2(pos.x,pos.z)) else "西干管","ch":0,"wall":"concrete","floor":"tile","color":Color("985332")}
	var point=Vector2(pos.x,pos.z)
	for z in zones:
		if Geometry2D.is_point_in_polygon(point,z.poly): return z
	for sector in passage_names:
		if sector.bounds.has_point(point): return sector
	return {"id":"corridor","title":"折返维修廊","ch":0,"wall":"concrete","floor":"concrete","color":Color("a68b70")}

func named(id: String) -> Dictionary:
	for z in zones:
		if z.id==id: return z
	return {}

func surface(pos: Vector3,flooring: bool=false) -> Material:
	var z=at(pos)
	return world.architecture.surfaces[z.floor if flooring else z.wall]

func floor_poly(shape: PackedVector2Array,material: Material,height: float):
	var indices=Geometry2D.triangulate_polygon(shape)
	if indices.is_empty(): return
	for y in [0.0,height]:
		var st=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in indices:
			st.set_normal(Vector3.UP if y==0 else Vector3.DOWN)
			st.set_uv(shape[i]*.3)
			st.add_vertex(Vector3(shape[i].x,y,shape[i].y))
		var mesh=MeshInstance3D.new(); mesh.mesh=st.commit()
		var mat=material.duplicate() if y==0 else world.mats.ceiling.duplicate()
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mesh.material_override=mat
		add_child(mesh)
		if y==0:
			var body=StaticBody3D.new(); mesh.add_child(body)
			var col=CollisionShape3D.new(); col.shape=mesh.mesh.create_trimesh_shape(); body.add_child(col)

func segment_wall(a: Vector2,b: Vector2,material: Material,height: float):
	var length=a.distance_to(b)
	if length<.06: return
	var axis=(b-a)/length
	var spans=[Vector2(0,length)]
	# Room boundaries and overlapping corridor rectangles used to create two
	# surfaces at precisely the same depth, with competing UVs/materials.
	for existing in wall_segments:
		if existing.height+.001<height: continue
		if absf(axis.cross(existing.b-existing.a))>.002: continue
		if absf(axis.cross(existing.a-a))>.005: continue
		var left=axis.dot(existing.a-a); var right=axis.dot(existing.b-a)
		var low=minf(left,right); var high=maxf(left,right)
		var rest=[]
		for span in spans:
			var lo=maxf(span.x,low); var hi=minf(span.y,high)
			if hi<=lo: rest.append(span); continue
			removed_overlap+=hi-lo
			if lo-span.x>.06: rest.append(Vector2(span.x,lo))
			if span.y-hi>.06: rest.append(Vector2(hi,span.y))
		spans=rest
	for span in spans:
		var start=a+axis*span.x; var end=a+axis*span.y
		wall_segments.append({"a":start,"b":end,"height":height})
		var mid=(start+end)*.5
		var n=world.box(Vector3(mid.x,height*.5,mid.y),Vector3(span.y-span.x,height,.18),material,true)
		n.name="Wall_%03d" % wall_segments.size()
		n.set_meta("wall_segment",true)
		n.rotation.y=-atan2(axis.y,axis.x)
		var base=world.box(Vector3(mid.x,.12,mid.y),Vector3(span.y-span.x,.24,.22),world.mats.trim)
		base.name="Skirting_%03d" % wall_segments.size(); base.rotation.y=n.rotation.y

func boundaries(shape: PackedVector2Array,room: bool,material: Material,height: float,area: String=""):
	for i in range(shape.size()):
		var a=shape[i]; var b=shape[(i+1)%shape.size()]
		var delta=b-a; var normal=Vector2(-delta.y,delta.x).normalized()
		var count=ceili(delta.length()/.20); var start=-1
		for j in range(count+1):
			var wall=false
			if j<count:
				var mid=a+delta*(j+.5)/count
				wall=room or not (contains(mid+normal*.13) and contains(mid-normal*.13))
				for d in portals:
					if area!="" and d.zone!=area and not (area=="reception" and d.key in ["door_entry","door_security"]): continue
					if mid.distance_to(Vector2(d.pos.x,d.pos.z))<(2.08 if d.key=="door_entry" else 1.27): wall=false; break
				# One employee door serves the reception / observation transition.
				if area=="hub" and absf(mid.y-1.0)<.05 and absf(mid.x)<1.30: wall=false
			if wall and start<0: start=j
			elif not wall and start>=0:
				segment_wall(a+delta*start/count,a+delta*j/count,material,height); start=-1

func build():
	define()
	var occupied: Array[PackedVector2Array]=[]
	for z in zones:
		var height=4.3 if z.id=="hub" else 3.7 if z.id in ["pump","ward","dense"] else 3.2
		floor_poly(z.poly,world.architecture.surfaces[z.floor],height)
		boundaries(z.poly,true,world.architecture.surfaces[z.wall],height,z.id)
		occupied.append(z.poly)
	for shape in corridors:
		var pieces: Array[PackedVector2Array]=[shape]
		for other in occupied:
			var next: Array[PackedVector2Array]=[]
			for part in pieces:
				for cut in Geometry2D.clip_polygons(part,other):
					if not Geometry2D.is_polygon_clockwise(cut): next.append(cut)
			pieces=next
			if pieces.is_empty(): break
		for part in pieces: floor_poly(part,world.architecture.surfaces.concrete,2.85)
		occupied.append(shape)
		boundaries(shape,false,world.architecture.surfaces.concrete,2.85)
	for d in portals:
		var title="07 层主大门" if d.key=="door_entry" else "内闸 B · 气闸通道" if d.key=="door_reception" else named(d.zone).title
		world.door(d.key,d.pos.x,d.pos.z,d.angle,title)
		var height=4.3 if d.zone=="hub" else 3.7 if d.zone in ["pump","ward","dense"] else 3.2
		var infill=world.box(d.pos+Vector3(0,(height+2.72)*.5,0),Vector3(.22,height-2.72,4.2 if d.key=="door_entry" else 2.56),world.architecture.surfaces[named(d.zone).wall],true)
		infill.rotation.y=d.angle
		var sign=d.pos+Vector3(d.normal.x,0,d.normal.y)*.18+Vector3(0,2.65,0)
		if d.key=="door_entry":
			for side in [-1,1]:
				world.architecture.signboard("07  /  夜班接待", "主大门  ·  按 E 抽拉开启" if side==1 else "电梯前厅  ·  撤离方向", d.pos+Vector3(0,2.96,side*.38),0 if side==1 else PI)
		elif d.key!="door_reception":
			world.architecture.signboard(title,"07 / "+d.zone.to_upper(),sign+Vector3(0,.26,0),atan2(d.normal.x,d.normal.y))
		world.doors[d.key]["locked"]=d.key=="door_holding"
	world.box(Vector3(0,3.51,1),Vector3(2.6,1.58,.18),world.architecture.surfaces.brick,true)
	# Lighting follows destinations and bends, never a uniform ceiling grid.
	for z in zones:
		var bounds=Rect2(z.poly[0],Vector2.ZERO)
		for v in z.poly: bounds=bounds.expand(v)
		var center=bounds.get_center()
		if not Geometry2D.is_point_in_polygon(center,z.poly): center=z.poly[1].lerp(z.poly[3],.5)
		light(Vector3(center.x,2.92,center.y),z.energy,z.color)
		if bounds.size.length()>13: light(Vector3(center.x-2.5,2.96,center.y+2.2),z.energy*.5,z.color)
	var lit: Array[Vector3]=[]
	for r in routes:
		if at(r).id!="corridor": continue
		if lit.any(func(v): return v.distance_to(r)<5.5): continue
		lit.append(r); light(r+Vector3(0,2.62,0),.30,Color("b69973"))
	for x in [-1.53,1.53]: world.box(GATE+Vector3(x,1.3,0),Vector3(.08,2.6,.12),world.mats.red_emit)
	world.box(GATE+Vector3(0,2.6,0),Vector3(3.15,.08,.12),world.mats.red_emit)
	world.text3("低 姿 通 行",GATE+Vector3(0,2.35,.1),26,Color("cb9d80"))
	furnish()

func light(pos: Vector3,energy: float,color: Color):
	world.fixture(pos,false,energy)
	var f=world.fixtures[-1]; f.color=color; f.light.light_color=color
	f.light.omni_range=7.2
	var z=at(pos)
	var ceiling=4.3 if z.id=="hub" else 3.7 if z.id in ["pump","ward","dense"] else 2.85 if z.id=="corridor" else 3.2
	if ceiling-pos.y>.15:
		for x in [-.35,.35]: world.tube(pos+Vector3(x,0,0),Vector3(pos.x+x,ceiling,pos.z),.012,world.mats.trim)

func prop(key: String,pos: Vector3,size: float=1.0,axis: int=1,angle: float=0.0,solid: bool=true):
	return world.library.place(self,key,pos,size,axis,angle,solid)

func panel(key: String,wall_face: Vector3,title: String,angle:=0.,size:=Vector3(.78,.94,.1)):
	# The back of the editor's interaction box is the finished wall plane.
	# Local +Z always faces the operator, including on the west return.
	world.target(key,wall_face+Basis(Vector3.UP,angle).z*size.z*.5,title,size)
	world.targets[key].area.rotation.y=angle

func furnish():
	# Each room has one purpose, clear entries, and a small number of scale anchors.
	world.box(Vector3(0,1.35,19.86),Vector3(2.8,2.7,.12),world.mats.trim)
	world.box(Vector3(0,1.35,19.77),Vector3(.025,2.65,.02),world.mats.black)
	panel("exit",Vector3(2.35,1.4,19.91),"电梯 · 长按 E 核验",PI)
	world.target("reception",Vector3(-3,1.6,6.6),"来访登记 · 核验证件",Vector3(1.4,.8,.3))
	world.reception_npc=load("res://scripts/staff_avatar.gd").new(); world.add_child(world.reception_npc)
	world.reception_npc.build(false,0); world.reception_npc.position=Vector3(-3,0,4.92)
	prop("haunted/waiting_bench",Vector3(-15,0,11.7),2.4,-1,PI)
	prop("haunted/phone",Vector3(-6.62,1.07,6.16),.25,1,0,false)
	prop("haunted/portrait",Vector3(-16.86,1.5,6),.85,1,PI/2,false)
	world.text3("夜 间 来 访 登 记",Vector3(-4,2.35,2.18),38)
	world.poster(Vector3(-16.88,1.85,10),PI/2,"保持员工仪态","请勿长时间直视住户")
	entrance_details()
	world.desk(Vector3(9,0,2.5)); world.chair(Vector3(9,0,4),PI)
	world.box(Vector3(9,1.35,2.4),Vector3(1.4,.98,.65),world.mats.black,true)
	world.target("security",Vector3(9,1.4,2.86),"安保终端 · 免费监控",Vector3(1.35,.9,.25))
	panel("charge",Vector3(5.4,1.52,-1.91),"充电站 · 按住 E 充电")
	prop("haunted/rack",Vector3(13,0,6.6),1.9,1,0)
	prop("office/desk_phone_with_cable",Vector3(8,1,2.5),.2,1,0,false)
	preload("res://scripts/campaign/induction_meter.gd").security_desk(prop("exploration/EMF_Detector",Vector3(10.1,.95,2.5),.26,-1,0,false))
	world.target("emf",Vector3(10.1,1.18,2.7),"领取感应仪",Vector3(.5,.45,.4))
	# The imported labels are inverted: "armchair" is the three-seat couch.
	prop("haunted/armchair",Vector3(14,0,19.5),2.7,0,PI)
	prop("haunted/table",Vector3(13,0,17.1),1.6,-1)
	prop("haunted/television",Vector3(17.3,1,17),.65,1,-PI/2,false)
	world.box(Vector3(17.55,.95,17),Vector3(.7,.1,.9),world.mats.wood)
	panel("coffee",Vector3(8.2,1.7,20.91),"咖啡机 · 恢复体力",PI)
	panel("radio",Vector3(9.7,1.7,20.91),"广播 · 延迟诱导",PI)
	prop("haunted/rug",Vector3(13,.01,16.5),3,-1,0,false)
	for z in [1,4]: prop("haunted/rack",Vector3(24,0,z),2.0,1,PI/2)
	# Clear the locker at 20.3 m without extending the far side into the aisle.
	var bench=prop("haunted/workbench",Vector3(21.74,0,8.7),.92,1,PI)
	bench.get_child(0).scale.x*=.76
	var bounds: Vector3=bench.get_meta("normalized_size")
	bounds.x*=.76; bench.set_meta("normalized_size",bounds)
	bench.get_child(1).get_child(0).shape.size=bounds
	# Tall octagonal hub: a single sealed well; all four exits stay unobstructed.
	world.box(Vector3(-1,.18,-6),Vector3(2.5,.36,2.5),world.mats.trim,true)
	for z in [-7.25,-4.75]: world.architecture.grille(Vector3(-1,.36,z),2.5,2.4)
	for x in [-2.25,.25]: world.architecture.grille(Vector3(x,.36,-6),2.5,2.4,PI/2)
	prop("haunted/chair",Vector3(-1,.36,-6),1,1,PI)
	world.text3("观察对象：空置",Vector3(-1,1.1,-4.62),24,Color("ba9578"))
	for z in [-16,-11]: world.shelf(Vector3(-22,0,z),PI/2)
	world.shelf(Vector3(-16,0,-17.8))
	world.desk(Vector3(-17.5,0,-10)); world.chair(Vector3(-17.5,0,-8.6),PI)
	world.labels.archive_box=world.box(Vector3(-17.5,.96,-10),Vector3(.5,.1,.6),world.mats.folder)
	world.labels.archive_label=world.box(Vector3(-17.5,1.016,-10),Vector3(.3,.008,.23),world.mats.paper)
	world.target("archive",Vector3(-17.5,1.2,-9.7),"出楼档案 · 按住 E 封存",Vector3(.8,.55,.6))
	world.architecture.bed(Vector3(-33.5,0,-5),PI/2)
	world.text3("请 等 待 复 核",Vector3(-34.85,2,-2),30,Color("b99a87"),PI/2)
	panel("rescue",Vector3(-27.31,1.44,-5.14),"身份复核 · 按住 E 解封",PI/2)
	for x in [14,17,20]: prop("haunted/generator",Vector3(x,0,-18.6),1.55,1)
	# The central breaker sits in a freestanding switchboard, not a wall.
	world.box(Vector3(24.5,1.05,-16),Vector3(1.1,2.1,.34),world.mats.trim,true).rotation.y=-PI/2
	world.target("power",Vector3(24.23,1.4,-16),"配电盘 · 校准回路",Vector3(.3,1.2,1.))
	panel("valve",Vector3(12,1.4,-20.91),"冷却阀 · 按住 E 排障")
	for z in [-18,-15,-12]: prop("haunted/pipe",Vector3(26.6,2.55,z),2.8,-1,PI/2,false)
	world.architecture.bed(Vector3(5,0,-32),PI/2)
	prop("haunted/refrigerator",Vector3(12.8,0,-34.5),1.9,1)
	prop("haunted/sink",Vector3(4,0,-35),.9,1)
	panel("medical_station",Vector3(10.2,1.4,-35.91),"急救站 · 按住 E 稳定身份",0.,Vector3(1.04,1.24,.24))
	for pos in [Vector3(-18,0,-35),Vector3(-11,0,-34)]:
		world.desk(pos); world.chair(pos+Vector3(0,0,1.4),PI)
		prop("office/computer_monitor",pos+Vector3(0,.94,0),.45,1,0,false)
	prop("haunted/blackboard",Vector3(-20.8,1.4,-29),1.5,-1,PI/2,false)
	for z in [-42,-37]:
		world.architecture.bed(Vector3(31.7,0,z),PI/2)
		prop("haunted/curtain",Vector3(28.8,0,z-1.2),2.3,1,PI/2,false)
		world.tube(Vector3(28.8,2.4,z-2.7),Vector3(28.8,2.4,z+.3),.035,world.mats.trim)
		for end in [-2.7,.3]: world.tube(Vector3(28.8,0,z+end),Vector3(28.8,2.4,z+end),.035,world.mats.trim)
	prop("haunted/wheel" if world.library.manifest.models.has("haunted/wheel") else "haunted/chair",Vector3(22,0,-43),1,1)
	for x in [-22,-18,-14]:
		for z in [-53,-49]: world.shelf(Vector3(x,0,z),PI/2)
	world.architecture.puddle(Vector3(-12,.01,-45),Vector2(1.3,2))
	for x in [4,11]:
		prop("haunted/generator",Vector3(x,0,-56.8),1.8,1)
		world.tube(Vector3(x+.3,.9,-58),Vector3(x+.3,.9,-59.7),.23,world.mats.trim)
		world.tube(Vector3(x-.6,.55,-59),Vector3(x-.6,2.9,-59),.27,world.mats.trim)
		prop("urban/valve_red_with_handle",Vector3(x-.6,1.1,-58.7),.5,-1,0,false)
	for z in [-58,-54,-50]: prop("haunted/pipe",Vector3(.65,2.7,z),3,-1,PI/2,false)
	world.architecture.puddle(Vector3(8,.01,-52),Vector2(4.3,2.5))
	prop("haunted/ladder",Vector3(9,0,-59.6),2.7,-1,0,false)
	# Supplies belong to storage surfaces; no arbitrary piles in travel lanes.
	var loot=[Vector3(-15,0,13),Vector3(13,0,6),Vector3(-22,0,-5),Vector3(17,0,-6.4),Vector3(-25.1,0,.9),Vector3(4,0,-27.4),Vector3(22,1,8.7),Vector3(10,0,13.2),Vector3(-19,0,-27),Vector3(23,0,-19)]
	for i in range(loot.size()): world.dressing.search_point("supply_"+str(i),loot[i],"物资箱 · 按住 E 搜索")
	var tapes=[Vector3(-5.8,1.07,6.16),Vector3(16,0,18),Vector3(-19,0,-16),Vector3(22,0,-44),Vector3(13,0,-58)]
	for i in range(tapes.size()):
		world.dressing.recording("tape_"+str(i),tapes[i])
	for item in [["hide_supply",Vector3(20.3,0,9.1)],["hide_archive",Vector3(-13,0,-4)],["hide_medical",Vector3(11,0,-27.1)],["hide_office",Vector3(-19.5,0,-26)],["hide_pump",Vector3(2,0,-47)]]:
		world.dressing.hide_point(item[0],item[1])
	# Local atmospheric landmarks stay against walls; main passage clearance >= 2.4 m.
	for item in [[Vector3(-16.7,2.6,3),0],[Vector3(-23.6,2.5,-18.6),0],[Vector3(-20.6,2.5,-37.6),0],[Vector3(33.5,2.8,-42.5),PI]]:
		prop("haunted/cobweb",item[0],1.3,-1,item[1],false)
	for item in [[Vector3(-14,2.65,2.2),"接待 → 档案 / 西线"],[Vector3(16,2.65,-4.8),"配电 → 病区 / 东线"],[Vector3(8,2.65,-45.8),"循环泵房 / 回流危险"]]:
		world.text3(item[1],item[0],27,Color("baa383"),0,.005)
	for pos in [Vector3(-17,2,-12),Vector3(-14,2,-34),Vector3(-18,2,-51)]: dust(pos)

func dust(pos: Vector3):
	var particles=CPUParticles3D.new(); add_child(particles)
	particles.position=pos; particles.amount=24; particles.lifetime=14; particles.preprocess=8
	particles.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents=Vector3(2,1,2)
	particles.direction=Vector3.DOWN; particles.spread=25
	particles.gravity=Vector3.ZERO; particles.initial_velocity_min=.025; particles.initial_velocity_max=.045
	var mesh=SphereMesh.new(); mesh.radius=.009; mesh.height=.018; mesh.radial_segments=4; mesh.rings=2
	mesh.material=world.mat("b0a083",0,1,.22)
	particles.mesh=mesh

func entrance_details():
	# Public waiting room on the left, pressure lock ahead, staff bypass on the right.
	light(Vector3(2.9,2.96,12.8),.80,Color("aaa98a"))
	light(Vector3(-3.5,2.96,7.9),.72,Color("d7aa72"))
	light(Vector3(2.3,2.96,5.3),.35,Color("81a0bf"))
	world.architecture.signboard("来访登记  ←", "前方接待台  /  右侧安保室",Vector3(3.82,1.85,8.5),-PI/2)
	world.architecture.signboard("等候区", "请勿站在门轨范围内",Vector3(-11.8,2.2,14.8),PI)
	for x in [-2.0,2.0]:
		world.box(Vector3(x,.038,12.25),Vector3(.075,.012,1.5),world.mats.warm_emit)
