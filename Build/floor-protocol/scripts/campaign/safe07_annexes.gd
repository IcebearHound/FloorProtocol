extends RefCounted
## The departmental shells in Floor07 remain the authority for mission
## regions. Cut their masonry (including the colliders), then lay the five
## new links and the intake bay BEFORE WardFinish skins and lights them.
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
	"dispatch":[-10.,-55.9,-4.4,-50.]
}

static func footprint(layout,key: String) -> PackedVector2Array:
	var d=DECKS[key]
	return layout.poly([[d[0],d[1]],[d[2],d[1]],[d[2],d[3]],[d[0],d[3]]])

func fit(floor07: Node3D,building):
	map=floor07; world=building; plan=building.layout
	halls=map.get_node("Areas/corridor/Walls")
	props=map.get_node("Areas/corridor/Props")
	# A glazed ambulance holding bay, accessed only from reception.
	# Visitors still have to come through the original double doors.
	slab("intake","tile")
	cut("reception",12,-7.21,-4.91)
	cut("elevator",6,12.22,17.56)
	wall(-8,15,-8,19)
	wall(-8,19,-4,19)
	frames.append([Vector3(-6.06,0,11),PI,2.30,"留 观 等 候"])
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
	# reading room. The rescue panel and the one locked door stay put.
	slab("custody")
	cut("corridor",128,-27.4,-24.6)
	soffit(-27.4,-7.4,-24.,-7.4)
	wall(-27.4,-15.6,-27.4,-7.4)
	wall(-27.4,-15.6,-24,-15.6)
	door("custody","archive",57,-24.,-12.05,Vector2.LEFT,"复核交收")
	lamp(-25.75,-11.2)
	# A transversal between the existing low-clearance checkpoint and
	# the archives' north loading dock, not another hole in the gate.
	slab("loading")
	cut("corridor",178,-23.4,-20.6)
	cut("corridor",166,-21.7,-20.6)
	cut("corridor",169,-23.4,-21.7)
	for x in [-15.6,-4.7]: soffit(x,-23.4,x,-20.6)
	wall(-15.6,-23.4,-4.7,-23.4)
	wall(-15.6,-20.6,-4.7,-20.6)
	lamp(-10.35,-22.)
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
	wall(25.7,-30,25.7,-21.3)
	door("sterile","ward",96,24.,-30.,Vector2.DOWN,"隔离转运")
	lamp(12.8,-23.33)
	lamp(19.11,-23.33)
	lamp(23.19,-26.8)
	# Rear dispatch airlock between the stack room and pump service
	# passage; the long north freight bypass remains usable.
	slab("dispatch")
	cut("corridor",224,-54.4,-51.75)
	soffit(-4.4,-55.9,-4.4,-54.4)
	soffit(-4.4,-51.75,-4.4,-50.)
	wall(-10,-55.9,-4.4,-55.9)
	wall(-10,-50,-4.4,-50)
	door("dispatch","dense",101,-10.,-53.5,Vector2.RIGHT,"密档出库")
	frames.append([Vector3(-4.4,0,-53.075),PI*.5,2.65,"密 档 出 库"])
	lamp(-7.6,-52.8)
	# All original indexes must survive until the last bevel is cut.
	opened.sort()
	opened.reverse()
	for i in opened: plan.wall_segments.remove_at(i)
	for p in [Vector2(10.5,10),Vector2(12.8,10),Vector2(-25.75,-12),Vector2(-10,-22),Vector2(11,-23),Vector2(22,-23),Vector2(24,-28),Vector2(-7,-53.5)]:
		plan.routes.append(Vector3(p.x,0,p.y))

func slab(key: String,surface="concrete"):
	var bounds=footprint(plan,key)
	plan.corridors.append(bounds)
	plan.floor_poly(bounds,world.architecture.surfaces[surface],3.2)
	for part in [plan.get_child(-2),plan.get_child(-1)]:
		part.reparent(props)

func lamp(x: float,z: float):
	# Same ballast follower, light budget and emergency bus as old tubes.
	var light=OmniLight3D.new()
	light.position=Vector3(x,2.61,z)
	light.light_energy=.38
	light.distance_fade_enabled=true
	light.distance_fade_begin=25.; light.distance_fade_length=8.
	props.add_child(light)
	world.fixtures.append({"light":light})
	for dx in [-.38,.38]:
		world.tube(Vector3(x+dx,2.815,z),Vector3(x+dx,3.2,z),.014,world.mats.trim,props)

func wall(x: float,z: float,end_x: float,end_z: float):
	run(Vector2(x,z),Vector2(end_x,end_z),3.2,halls,world.architecture.surfaces.concrete)

# Seal the step from the 2.85 m utility tunnels to full-height annexes.
func soffit(x: float,z: float,end_x: float,end_z: float):
	var center=Vector3((x+end_x)*.5,3.025,(z+end_z)*.5)
	var size=Vector3(maxf(.18,absf(x-end_x)),.35,maxf(.18,absf(z-end_z)))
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
