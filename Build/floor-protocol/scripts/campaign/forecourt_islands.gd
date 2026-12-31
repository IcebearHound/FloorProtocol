extends "res://scripts/campaign/casting_surface.gd"
## Both existing Sidewalk crowns, in the surveyed B02 sheet. Fit the same
## chamfers as the concrete underneath, without a second floor or barrier.
const Sheet=preload("res://scripts/campaign/forecourt_shift.gd")
const Power=preload("res://scripts/campaign/ride_power.gd")
const Street=preload("res://scripts/campaign/street_visibility.gd")
const HIGH=.11877
const MIDDLE=33.75031
const GASKET=Color("484346")
const OLD_RED=Color("ae5541")
const GUARD=Color("889391")
const EDGE=[
	Vector2(-.28960,-7.71357),Vector2(.28960,-7.71357),
	Vector2(.79322,-7.50496),Vector2(1.00182,-7.00136),
	Vector2(1.00182,7.00136),Vector2(.79322,7.50496),
	Vector2(.28960,7.71357),Vector2(-.28960,7.71357),
	Vector2(-.79322,7.50496),Vector2(-1.00182,7.00136),
	Vector2(-1.00182,-7.00136),Vector2(-.79322,-7.50496)
]

var facing=SurfaceTool.new()

func shoes():
	# The imported housings sit 21 cm to the west of the column axes.
	# Confine the new foot to the casing, inside the existing striped posts.
	for z in [31.08464,36.51310]:
		var pad=Vector3(-.209,HIGH,z-MIDDLE)
		box(pad+Vector3.UP*.023,Vector3(.765,.049,1.335),GASKET,ZINC)
		box(pad+Vector3.UP*.053,Vector3(.721,.018,1.288),GUARD,ZINC)
		for side in [-1,1]:
			for end in [-1,1]:
				var pin=pad+Vector3(.331*side,.061,.607*end)
				rod(pin,pin+Vector3.UP*.016,.022,Color.WHITE,ZINC,6)
	for z in [-5.,5.]:
		var foot=Vector3(0,HIGH,z)
		box(foot+Vector3.UP*.031,Vector3(.836,.064,1.218),GASKET,ZINC)
		box(foot+Vector3.UP*.126,Vector3(.764,.142,1.142),GUARD,ZINC)
		box(foot+Vector3.UP*.191,Vector3(.786,.037,1.161),Color.WHITE,ZINC)

func bumper(a: Vector3,b: Vector3,outward: Vector3):
	var centre=(a+b)*.5+outward*.009+Vector3.UP*.064
	var axis=Basis((a-b).normalized(),Vector3.UP,outward)
	var width=a.distance_to(b)
	box(centre,Vector3(width-.012,.077,.019),OLD_RED,ZINC,axis)
	box(centre+Vector3.UP*.034,Vector3(width-.013,.012,.023),Color.WHITE,ZINC,axis)
	for side in [-1,1]:
		var pin=centre+axis.x*(side*(width*.5-.076))+outward*.008
		rod(pin,pin+outward*.008,.016,GUARD,ZINC,6)

func vertex(at: Vector3,normal: Vector3,along: float,top: bool):
	facing.set_normal(normal)
	facing.set_uv(Vector2(at.x,at.z))
	facing.set_uv2(Vector2(along,1. if top else 0.))
	facing.add_vertex(pose*at)

func skirt():
	for i in EDGE.size():
		var v=EDGE[i]
		var w=EDGE[(i+1)%EDGE.size()]
		var a=Vector3(v.x,0,v.y)
		var b=Vector3(w.x,0,w.y)
		var n=Vector3.UP.cross(b-a).normalized()
		var h=Vector3.UP*(HIGH+.0016)
		vertex(h,Vector3.UP,0.,true)
		vertex(a+h,Vector3.UP,0.,true)
		vertex(b+h,Vector3.UP,0.,true)
		# Tuck the bottom into the seam at the original apron.
		var d=b.distance_to(a)
		for corner in [0,2,1,0,3,2]:
			var right=corner==1 or corner==2
			var foot=b if right else a
			vertex(foot+n*.0017+(h if corner<2 else Vector3.ZERO),n,d if right else 0.,false)
		# Only the oblique leading corners take the replaceable rubbing
		# strips. Keep the two operator positions clear along the short end.
		if absf(n.x)>.2 and absf(n.z)>.7: bumper(a,b,n)

static func fit(yard: Node3D,runoff: ShaderMaterial,centre: Vector3):
	# Keep all pressure marks in the existing rain pass. The street side
	# of 02 remains usable when both of its tow positions are vacant.
	runoff.set_shader_parameter("islands",Vector2(Sheet.ISLAND_01,Sheet.ISLAND_02)-Vector2.ONE*centre.x)
	runoff.set_shader_parameter("stops_x",Vector4(Sheet.MILK.x,Sheet.FAMILY.x,Power.CAR_LANE.x,Sheet.FILL.x)-Vector4.ONE*centre.x)
	runoff.set_shader_parameter("stops_z",Vector4(Sheet.MILK.z,Sheet.FAMILY.z,Power.CAR_LANE.z,Sheet.FILL.z)-Vector4.ONE*centre.z)
	var trim=new()
	trim.facing.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [Sheet.ISLAND_01,Sheet.ISLAND_02]:
		trim.pose.origin=Vector3(x,0,MIDDLE)
		trim.shoes()
		trim.skirt()
	var mesh=trim.bake()
	var finish=ShaderMaterial.new()
	finish.shader=preload("res://shaders/forecourt_islands.gdshader")
	finish.set_shader_parameter("grit",runoff.get_shader_parameter("grit"))
	finish.set_shader_parameter("zinc",runoff.get_shader_parameter("oil"))
	finish.render_priority=-1
	trim.facing.set_material(finish)
	trim.facing.commit(mesh)
	var part=trim.mount_mesh(yard,"IslandShoes",mesh)
	part.set_meta(&"optical_only",true)
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	Street.detail(part,38.)
