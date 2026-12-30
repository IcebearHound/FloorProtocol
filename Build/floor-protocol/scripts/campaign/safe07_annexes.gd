extends RefCounted
## The departmental shells in Floor07 remain the authority for mission
## regions. Cut both faces and colliders, then lay the new runs BEFORE
## WardFinish skins and lights them and before navigation samples them.
var map: Node3D
var world
var plan
var halls: Node3D
var props: Node3D
var opened=[]
var frames=[]
const DECKS={
	"intake":[-8.,11.,-4.,19.],"staff":[7.,8.,14.75,12.],
	"custody":[-27.4,-15.6,-24.,-7.4],"loading":[-15.6,-23.4,-4.7,-20.6],
	"transfer":[8.7,-25.74,25.7,-21.3],"lock":[20.,-30.,25.7,-25.74],
	"dispatch":[-10.,-55.9,-4.4,-50.],
	"sort":[-31.5,-23.4,-24.,-15.6],"sort_dock":[-24.,-23.4,-20.4,-19.],
	"freight":[15.,-1.6,19.,4.5],"hoist":[15.,7.5,19.,12.],
	"water":[9.5,-45.6,20.,-36.],"water_lock":[15.4,-36.,18.6,-35.6],
	"water_return":[17.4,-51.4,20.,-45.6],
	"vent":[-17.6,-61.6,-4.4,-56.8]
}
# A working court is still part of the circulation network (channel 0),
# not an extra mission, a second power zone or an unguarded patient door.
const COURTS={
	"卷宗分拣":["sort","sort_dock"],
	"货运厅":["freight","hoist"],
	"净水机房":["water","water_lock","water_return"]
}

static func footprint(layout,key: String) -> PackedVector2Array:
	var d=DECKS[key]
	return layout.poly([[d[0],d[1]],[d[2],d[1]],[d[2],d[3]],[d[0],d[3]]])

func fit(floor07: Node3D,building):
	map=floor07; world=building; plan=building.layout
	halls=map.get_node("Areas/corridor/Walls")
	props=map.get_node("Areas/corridor/Props")
	# Incoming visitors turn into the west passage. Stretcher exchange
	# occupies its blind end; the original main gate is the quick return.
	slab("intake","tile")
	cut("reception",12,-7.21,-4.91)
	cut("elevator",6,12.22,17.56)
	wall(-8,15,-8,19)
	wall(-8,19,-4,19)
	frames.append([Vector3(-6.06,0,11),PI,2.30,"登 记 处    ↑"])
	plan.routes.append(Vector3(-6.,0.,14.56))
	lamp(-6.17,15.7)
	# A staff changing lobby between the security command room and
	# the lounge. The two openings are deliberately off axis.
	slab("staff","tile")
	wall(7,8,7,12)
	wall(14.75,8,14.75,12)
	door("staff","security",21,10.45,8.,Vector2.DOWN,"内勤更衣间")
	cut("lounge",23,11.7,13.9)
	frames.append([Vector3(12.8,0,12),0.,2.2,"员 工 更 衣"])
	lamp(10.45,10.)
	# Custody paperwork no longer needs to go through the public
	# reading room. Keep the whole rescue return and the one locked door.
	slab("custody")
	cut("corridor",128,-27.4,-24.6)
	soffit(-27.4,-7.4,-24.,-7.4)
	wall(-27.4,-15.6,-27.4,-7.4)
	door("custody","archive",57,-24.,-12.05,Vector2.LEFT,"复核交收")
	lamp(-25.75,-11.2)
	# A transversal between the existing low-clearance checkpoint and
	# the archives' north loading dock, not another hole in the gate.
	# The film comparison bay has a sealed viewing light, not a doorway.
	cut("archive",51,-18.61,-15.17)
	plan.corridors.append(footprint(plan,"loading"))
	cut("corridor",178,-23.4,-20.6)
	cut("corridor",166,-21.7,-20.6)
	cut("corridor",169,-23.4,-21.7)
	for x in [-15.6,-4.7]: soffit(x,-23.4,x,-20.6)
	# A full-width stretcher route from the clean side of the medical
	# station to the south isolation lock. Keep infected traffic off
	# the old west door, which now opens to the nursing station.
	slab("transfer","tile")
	slab("lock","tile")
	cut("corridor",171,-24.7,-21.3)
	# The Medical door return (run 173) already closes the west edge.
	soffit(8.7,-25.74,8.7,-21.3)
	wall(8.7,-25.74,20,-25.74)
	wall(20,-30,20,-25.74)
	wall(8.7,-21.3,25.7,-21.3)
	# The north pier terminates the ward lock. The lit passage through
	# the two returns is absent from the posted evacuation plan.
	wall(25.7,-30,25.7,-24.53)
	wall(25.7,-21.49,25.7,-21.3)
	door("sterile","ward",96,24.,-30.,Vector2.DOWN,"隔离转运")
	lamp(12.8,-23.33)
	lamp(19.11,-23.33)
	lamp(23.19,-26.8)
	# Rear dispatch airlock between the stack room and pump service
	# passage; the long north freight bypass remains usable.
	slab("dispatch")
	# The east returns of dispatch and the new fan walk share one
	# original wall. Remove it once and restore the pier between them.
	cut("corridor",224,-61.6,-51.75)
	wall(-4.4,-56.8,-4.4,-54.4)
	soffit(-4.4,-51.75,-4.4,-50.)
	wall(-10,-55.9,-4.4,-55.9)
	wall(-10,-50,-4.4,-50)
	door("dispatch","dense",101,-10.,-53.5,Vector2.RIGHT,"密档出库")
	frames.append([Vector3(-4.4,0,-53.075),PI*.5,2.65,"密 档 出 库"])
	lamp(-7.6,-52.8)
	sorting()
	freight()
	waterworks()
	fan_walk()
	# Existing east-west neck between the security and stores doors.
	plan.name_passage(Rect2(15.,4.5,4.,3.),"货运厅")
	preload("res://scripts/campaign/safe07_section.gd").cut(self)
	# All original indexes must survive until the last bevel is cut.
	opened.sort()
	opened.reverse()
	for i in opened: plan.wall_segments.remove_at(i)
	preload("res://scripts/campaign/wall_returns.gd").fit(halls)
	for p in [Vector2(10.5,10),Vector2(12.8,10),Vector2(-25.75,-12),Vector2(-10,-22),Vector2(11,-23),Vector2(22,-23),Vector2(24,-28),Vector2(-7,-53.5)]:
		plan.routes.append(Vector3(p.x,0,p.y))

# The old paper return was a blind end. Mail now comes from the west
# intake on a straight run to the loading dock, outside the locked cell.
func sorting():
	slab("sort","floor")
	slab("sort_dock","floor")
	cut("corridor",177,-23.4,-20.6)
	soffit(-20.4,-23.4,-20.4,-19.)
	wall(-31.5,-23.4,-20.4,-23.4)
	wall(-31.5,-23.4,-31.5,-15.6)
	wall(-31.5,-15.6,-26.96,-15.6)
	wall(-24.44,-15.6,-24.,-15.6)
	lamp(-28.81,-17.41)
	lamp(-24.18,-21.49)
	for at in [Vector3(-25.7,0,-17.6),Vector3(-25.7,0,-22.),Vector3(-21.5,0,-22.)]:
		plan.routes.append(at)

# Open the walls on either side of the existing door-to-door span rather
# than putting a second slab over it. A south shutter terminates the track.
func freight():
	slab("freight")
	slab("hoist")
	for i in [120,121]: cut("corridor",i,15.1,18.9)
	cut("corridor",149,15.,17.4)
	soffit(15.,-1.6,17.4,-1.6)
	soffit(15.,4.5,19.,4.5)
	soffit(15.,7.5,19.,7.5)
	wall(15.,-1.6,15.,1.)
	wall(17.4,-1.6,19.,-1.6)
	wall(15.,8.,15.,12.)
	wall(19.,10.,19.,12.)
	wall(15.,12.,19.,12.)
	lamp(16.18,1.45)
	lamp(17.05,8.73)
	plan.routes.append(Vector3(16.3,0,1.5))
	plan.routes.append(Vector3(17.,0,6.))

# The high filter house stands between three low passages. It opens into
# the hall OUTSIDE the isolation doors, never through the wall of a bed.
func waterworks():
	slab("water","grating",4.6)
	slab("water_lock","tile")
	plan.corridors.append(footprint(plan,"water_return"))
	plan.name_passage(Rect2(17.4,-51.4,2.6,5.8),"净水机房")
	cut("corridor",206,-41.28,-38.72)
	cut("corridor",191,15.4,18.6)
	cut("corridor",215,17.4,20.)
	for x in [17.4,20.]:
		wall(x,-51.4,x,-49.78)
		wall(x,-47.22,x,-45.6 if x<20. else -46.)
	wall(9.5,-45.6,17.4,-45.6)
	wall(9.5,-36.1,9.5,-36.)
	wall(15.,-36.,15.4,-36.)
	wall(18.6,-36.,20.,-36.)
	for x in [15.4,18.6]: wall(x,-36.,x,-35.6)
	soffit(17.4,-51.4,20.,-51.4)
	soffit(15.4,-35.6,18.6,-35.6)
	# Continuous upstands over the old 2.85, 3.2 and 3.7 m ceilings.
	soffit(9.5,-45.6,20.,-45.6,3.2,4.6)
	soffit(9.5,-36.,20.,-36.,3.2,4.6)
	soffit(20.,-45.6,20.,-36.,3.7,4.6)
	soffit(9.5,-45.6,9.5,-36.1,2.85,4.6)
	soffit(9.5,-36.1,9.5,-36.,3.2,4.6)
	lamp(11.44,-40.14,4.6)
	lamp(17.93,-42.44,4.6)
	lamp(16.57,-37.51,4.6)
	lamp(18.7,-50.54,2.85)
	for at in [Vector3(11.,0,-40.),Vector3(12.,0,-37.5),Vector3(17.,0,-37.5),Vector3(18.7,0,-43.),Vector3(18.7,0,-50.55)]:
		plan.routes.append(at)

# On the long north run, the lights and original overhead return stay
# on the straight aisle. The blind side of the blowers rejoins at the
# pump end without entering the dense archive or opening its doors.
func fan_walk():
	slab("vent","grating")
	cut("corridor",221,-17.6,-4.4)
	soffit(-17.6,-61.6,-4.4,-61.6)
	soffit(-4.4,-61.6,-4.4,-56.8)
	wall(-17.6,-61.6,-17.6,-56.8)
	wall(-17.6,-56.8,-4.4,-56.8)
	lamp(-16.11,-60.65)
	lamp(-11.67,-58.24)
	lamp(-6.18,-59.55)
	for at in [Vector3(-16.,0,-58.35),Vector3(-11.,0,-58.35),Vector3(-6.,0,-58.35)]:
		plan.routes.append(at)

func slab(key: String,surface="concrete",height=3.2):
	var bounds=footprint(plan,key)
	plan.corridors.append(bounds)
	for title in COURTS:
		if key in COURTS[title]:
			plan.name_passage(Rect2(bounds[0],bounds[2]-bounds[0]),title,surface)
	plan.floor_poly(bounds,world.architecture.surfaces[surface],height)
	for part in [plan.get_child(-2),plan.get_child(-1)]:
		part.reparent(props)

func lamp(x: float,z: float,height=3.2):
	# Same ballast follower, light budget and emergency bus as old tubes.
	var light=OmniLight3D.new()
	light.position=Vector3(x,height-.59,z)
	light.light_energy=.38
	light.distance_fade_enabled=true
	light.distance_fade_begin=25.; light.distance_fade_length=8.
	props.add_child(light)
	world.fixtures.append({"light":light})
	for dx in [-.38,.38]:
		world.tube(Vector3(x+dx,height-.385,z),Vector3(x+dx,height,z),.014,world.mats.trim,props)

func wall(x: float,z: float,end_x: float,end_z: float):
	run(Vector2(x,z),Vector2(end_x,end_z),3.2,halls,world.architecture.surfaces.concrete)

# Seal the step from the 2.85 m utility tunnels to full-height annexes.
func soffit(x: float,z: float,end_x: float,end_z: float,low=2.85,high=3.2):
	var center=Vector3((x+end_x)*.5,(low+high)*.5,(z+end_z)*.5)
	var size=Vector3(maxf(.18,absf(x-end_x)),high-low,maxf(.18,absf(z-end_z)))
	world.box(center,size,world.architecture.surfaces.concrete,false,props)

func run(a: Vector2,b: Vector2,h: float,where: Node3D,m: Material):
	var len=a.distance_to(b)
	if len<.03: return
	var mid=(a+b)*.5
	var axis=(b-a)/len
	var part=world.box(Vector3(mid.x,h*.5,mid.y),Vector3(len,h,.18),m,true,where)
	part.rotation.y=-atan2(axis.y,axis.x)
	part.set_meta("wall_segment",true)
	var trim=world.box(Vector3(mid.x,.12,mid.y),Vector3(len,.24,.22),world.mats.trim,false,where)
	trim.rotation.y=part.rotation.y
	plan.wall_segments.append({"a":a,"b":b,"height":h})

func cut(zone: String,segment: int,lo: float,hi: float):
	var where=map.get_node("Areas/"+zone+"/Walls")
	var original=where.get_node("Wall_%03d"%segment)
	var line=plan.wall_segments[segment-1]
	var a=line.a.min(line.b)
	var b=line.a.max(line.b)
	var axis=0 if absf(a.x-b.x)>absf(a.y-b.y) else 1
	var left=a; var right=b
	left[axis]=lo
	right[axis]=hi
	run(a,left,line.height,where,original.material_override)
	run(right,b,line.height,where,original.material_override)
	opened.append(segment-1)
	where.get_node("Skirting_%03d"%segment).free()
	original.free()

func door(id: String,zone: String,segment: int,x: float,z: float,normal: Vector2,title: String):
	var center=z if normal.x else x
	cut(zone,segment,center-1.24,center+1.24)
	var key="door_"+id
	plan.portal(key,zone,x,z,normal)
	var angle=plan.portals.back().angle
	world.door(key,x,z,angle,title)
	var root=world.doors[key].root
	root.reparent(props)
	world.targets[key].area.reparent(props)
	for leaf in world.doors[key].leaves:
		# WardPress replaces these plates and handles on the baked
		# sliders, too. Keep their wheels and the live slide bodies.
		for part in leaf.get_children():
			if part is MeshInstance3D and part.position.y<1.26: part.hide()
	var h=plan.wall_segments[segment-1].height
	var lintel=world.box(Vector3(x,(h+2.72)*.5,z),Vector3(.2,h-2.72,2.48),world.architecture.surfaces.concrete,true,props)
	lintel.rotation.y=angle
