extends RefCounted
## The two-sided cases share a steel spine. Mount on existing fence runs
## and inside planting beds, never on a gate leaf, ramp or walking line.
const Signs=preload("res://scripts/campaign/shop_signs.gd")
const SCREEN=preload("res://shaders/district_screens.gdshader")
const LIFT=preload("res://assets/fieldwork/street_lift.png")
const LIFT_NIGHT=preload("res://assets/fieldwork/street_lift_after.png")
const AVENUE=preload("res://assets/fieldwork/street_avenue.png")
const AVENUE_NIGHT=preload("res://assets/fieldwork/street_avenue_after.png")
enum { PASTE, FLATS, BEACH, CAT, CAR, BED, WATCH, WATER }

static func screen(host: Node3D,key: String,at: Vector3,yaw: float,width: float,ad: int) -> ShaderMaterial:
	var material=ShaderMaterial.new()
	material.shader=SCREEN
	material.set_shader_parameter("paper",LIFT if ad<CAR else AVENUE)
	material.set_shader_parameter("afterprint",LIFT_NIGHT if ad<CAR else AVENUE_NIGHT)
	material.set_shader_parameter("spot",ad)
	material.set_shader_parameter("offset",fposmod(at.x*.49+at.y*1.21+at.z*.67+ad*2.31,11.))
	material.set_shader_parameter("backlight",.62)
	Signs.cabinet(host,key,at,Vector2(width,width*1.5 if ad<CAR else width/1.5),.095,material)
	var box=host.get_node(key)
	box.rotation.y=yaw
	box.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box.visibility_range_end=62. if width>2. else 39.
	box.get_node("Enamel").visibility_range_end=box.visibility_range_end
	return material

static func pair(host: Node3D,key: String,center: Vector3,yaw: float,width: float,ad: int,reverse: int):
	var arm=Vector3.BACK.rotated(Vector3.UP,yaw)*.19
	screen(host,key,center+arm,yaw,width,ad)
	screen(host,key+"Back",center-arm,yaw+PI,width,reverse)
	var frame=Signs.Metal.new()
	var height=width*1.5 if ad<CAR else width/1.5
	var top=height*.5+.05
	var bottom=.12-center.y
	var steel=Color("32403f")
	for x in [-width*.34,width*.34]:
		frame.box(Vector3(x,(top+bottom)*.5,0),Vector3(.088,top-bottom,.198),steel,frame.METAL)
		frame.box(Vector3(x,bottom+.071,0),Vector3(.17,.17,.28),steel,frame.METAL)
	frame.box(Vector3(0,top+.016,0),Vector3(width+.18,.044,.464),steel,frame.METAL)
	for x in [-1,1]:
		frame.box(Vector3(x*(width*.5+.028),0,0),Vector3(.05,height+.078,.204),steel,frame.METAL)
	var rack=frame.mount(host.get_node(key),"Spine",1,62.)
	rack.position.z=-.19
	rack.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func planter(host: Node3D,key: String,at: Vector3,yaw: float,width: float,ad: int,reverse: int):
	pair(host,key,at,yaw,width,ad,reverse)
	# The wire fencing and lobby walls are already solid. Only the free-
	# standing units in soil need a body; the walking strips stay untouched.
	var body=StaticBody3D.new()
	body.collision_mask=2
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=Vector3(width+.1,width*1.5+.1,.38)
	body.add_child(shape)
	host.get_node(key).add_child(body)
	body.position.z=-.19

static func install(map: Node3D):
	if map.has_node("DistrictScreens") or map.get_meta("layout_revision","")!="huaiyin-v6": return
	var host=Node3D.new()
	host.name="DistrictScreens"
	map.add_child(host)
	# The near face addresses the footpath. Traffic sees a different campaign.
	pair(host,"NorthRoad",Vector3(-20.53,2.06,-47.6),0.,3.66,CAR,WATCH)
	pair(host,"NorthWalk",Vector3(-39.15,1.93,-47.6),0.,1.51,BEACH,PASTE)
	pair(host,"SouthRoad",Vector3(9.42,2.02,51.4),PI,3.44,WATER,CAR)
	pair(host,"SouthWalk",Vector3(-8.1,1.87,51.4),PI,1.46,FLATS,CAT)
	pair(host,"WestRoad",Vector3(-55.2,2.04,9.53),PI/2,3.48,WATCH,WATER)
	pair(host,"WestWalk",Vector3(-55.2,1.92,-39.),PI/2,1.55,CAT,BEACH)
	pair(host,"EastRoad",Vector3(35.2,2.09,-10.5),-PI/2,3.7,BED,CAR)
	pair(host,"EastWalk",Vector3(35.2,1.94,9.16),-PI/2,1.48,PASTE,FLATS)
	# One on the way out, another campaign on the way back.
	planter(host,"GardenSmile",Vector3(-15.76,2.02,-7.03),PI,1.62,PASTE,BEACH)
	planter(host,"GardenEast",Vector3(21.74,1.94,-9.25),PI,1.47,FLATS,CAT)
	planter(host,"GardenWest",Vector3(-31.45,1.85,4.62),PI,1.38,CAT,FLATS)
	planter(host,"Promenade",Vector3(-5.24,2.02,16.38),PI,1.52,BEACH,PASTE)
	planter(host,"Crossing",Vector3(-25.65,1.95,31.22),PI/2,1.46,FLATS,BEACH)
	# Keep the mirror, bell panel, brass floor numbers and 101 clear.
	var spots=[BED,FLATS,PASTE,BEACH,CAT,PASTE,FLATS]
	for level in spots.size():
		var floor_node=map.get_node("Buildings/NPCResidence/Floor%d"%(level+1))
		var at=Vector3(-40.84,2.04,-17.754) if level==0 else Vector3(-45.18,1.84+4.*level,-23.286)
		var plate=screen(host,"Landing%d"%(level+1),at,PI if level==0 else 0.,2.42 if level==0 else .92,spots[level])
		for lamp in floor_node.get_children():
			if lamp is OmniLight3D and lamp.get_meta("circuit","")=="hallway" and not lamp.has_meta("display_backlight"):
				lamp.set_meta("display_backlight",plate)
				plate.set_shader_parameter("backlight",lamp.light_energy)
				break
