extends "res://scripts/campaign/casting_surface.gd"
## Fixed parts only. The shift owns the diffuser and spill. Fit all four
## using the same die, then let the builder go with the other build locals.
const BONE=Color("fff5db")
const SAGE=Color("4c6083")
const DARK=Color("273534")
const SLOT=Color("121c1e")
const ALLOY=Color("c5d3ca")
const WALL=-.204 # Rear face lands on the inside of each 180 mm bedhead wall.
var assembly: ArrayMesh

func fit(ward: Node3D,fixture: Vector3) -> MeshInstance3D:
	if not assembly:
		shade()
		services()
		assembly=bake()
	var pair=MeshInstance3D.new()
	pair.name="Batten%02d"%ward.get_child_count()
	pair.mesh=assembly
	pair.position=fixture
	pair.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ward.add_child(pair)
	return pair

# Small folded sections in (z,y). Hard edges keep the highlights separate
# on the pitched lid, downturned lip and bead below the accessory raceway.
func channel(x: float,width: float,profile: Array,tint: Color,finish=IRON):
	use(finish)
	var left=x-width*.5
	var right=x+width*.5
	for i in profile.size():
		var a=profile[i]; var b=profile[(i+1)%profile.size()]
		var n=Vector3(0,a.x-b.x,b.y-a.y).normalized()
		var k=count
		point(Vector3(left,a.y,a.x),n,tint); point(Vector3(left,b.y,b.x),n,tint)
		point(Vector3(right,b.y,b.x),n,tint); point(Vector3(right,a.y,a.x),n,tint)
		tri(k,k+1,k+2); tri(k,k+2,k+3)
	for s in [-1,1]:
		var k=count
		for p in profile: point(Vector3(x+s*width*.5,p.y,p.x),Vector3.RIGHT*s,tint)
		cap(k,profile.size(),s>0)

func screw(at: Vector3,angle: float):
	rod(at,at+Vector3.BACK*.0035,.007,ALLOY,ZINC,10)
	box(at+Vector3.BACK*.0036,Vector3(.009,.0018,.0007),DARK,PAINT,Basis(Vector3.BACK,angle))

func shade():
	# The wall is 204 mm behind the centre of the original 726 mm lens.
	# Close its back and top without covering the emitting face or spot.
	box(Vector3(0,.032,WALL+.009),Vector3(.829,.164,.021),DARK)
	box(Vector3(0,.009,-.142),Vector3(.794,.092,.117),ALLOY,IRON)
	channel(0,.756,[Vector2(-.193,.011),Vector2(.084,.011),Vector2(.091,.021),Vector2(.091,.068),
			Vector2(.066,.088),Vector2(-.152,.106),Vector2(-.193,.106)],BONE)
	# Frosted liner inside the live slab. When the strip goes out the
	# sleeper sees an unlit lens, not the inside of an open metal channel.
	box(Vector3(0,.002,0),Vector3(.725,.021,.165),Color("ccd6ce"))
	box(Vector3(0,.014,.093),Vector3(.758,.009,.018),ALLOY,ZINC)
	for side in [-1,1]:
		var seam=side*.369
		box(Vector3(seam,.04,-.051),Vector3(.012,.119,.285),DARK)
		channel(side*.391,.038,[Vector2(-.195,-.028),Vector2(.067,-.028),Vector2(.096,-.012),
				Vector2(.096,.071),Vector2(.066,.093),Vector2(-.156,.11),Vector2(-.195,.11)],BONE)
		screw(Vector3(.391*side,.039,.096),side*.73)
		# Recessed cooling slots behind the metal comb.
		var at=Vector3(side*.214,.044,.092)
		box(at,Vector3(.169,.029,.003),DARK)
		for j in 9:
			box(at+Vector3(.019*(j-4),0,.003),Vector3(.012,.032,.007),BONE,IRON,Basis(Vector3.UP,.21))
		var clip=side*.327
		box(Vector3(clip,-.014,.003),Vector3(.009,.004,.18),ALLOY,ZINC)
		box(Vector3(clip,0,.09),Vector3(.009,.032,.005),ALLOY,ZINC)

func services():
	# An enclosed drop, then the wall-mounted service strip 1.42 m above
	# the floor. Everything is shallower than the lamp and above the rail.
	box(Vector3(-.324,-.264,WALL+.015),Vector3(.051,.477,.032),ALLOY,IRON)
	for y in [-.081,-.446]:
		box(Vector3(-.324,y,WALL+.016),Vector3(.061,.019,.035),BONE,IRON)
	pose.origin=Vector3(0,-.577,0)
	box(Vector3(0,0,WALL+.005),Vector3(1.313,.192,.012),DARK)
	channel(0,1.296,[Vector2(WALL,-.09),Vector2(-.151,-.09),Vector2(-.136,-.073),
			Vector2(-.136,.073),Vector2(-.151,.09),Vector2(WALL,.09)],BONE)
	box(Vector3(0,.002,-.135),Vector3(1.25,.118,.005),SAGE)
	for side in [-1,1]:
		box(Vector3(0,side*.069,-.132),Vector3(1.295,.008,.009),ALLOY,ZINC)
		box(Vector3(side*.62,0,-.135),Vector3(.006,.132,.01),DARK)
		screw(Vector3(side*.635,.002,-.136),side*.43)
	# Two vacant combination receptacles and an unplugged data line.
	box(Vector3(-.363,0,-.13),Vector3(.343,.119,.01),DARK)
	for i in 3:
		var x=-.475+i*.112
		channel(x,.106,[Vector2(-.131,-.056),Vector2(-.119,-.056),Vector2(-.115,-.05),
				Vector2(-.115,.05),Vector2(-.119,.056),Vector2(-.131,.056)],BONE,PAINT)
		if i==2:
			box(Vector3(x,0,-.114),Vector3(.044,.035,.004),SLOT)
			for s in [-1,1]:
				box(Vector3(x+s*.023,0,-.111),Vector3(.005,.044,.008),ALLOY,ZINC)
				box(Vector3(x,s*.019,-.111),Vector3(.043,.006,.008),ALLOY,ZINC)
			for j in 5: box(Vector3(x+(j-2)*.005,-.01,-.112),Vector3(.002,.008,.002),BRASS)
		else:
			box(Vector3(x,-.003,-.115),Vector3(.005,.014,.002),SLOT)
			for s in [-1,1]:
				box(Vector3(x+.016*s,.025,-.115),Vector3(.005,.015,.002),SLOT)
				box(Vector3(x+.017*s,-.027,-.115),Vector3(.005,.015,.002),SLOT,PAINT,Basis(Vector3.BACK,s*.52))
	# A bare metal union and an empty handset cradle. Worn contact patch
	# between the retaining clips, no extra switches or indicator lights.
	var socket=Vector3(-.036,0,-.133)
	rod(socket,socket+Vector3.BACK*.012,.036,SLOT,PAINT,16)
	turn(socket,[Vector2(.042,.001),Vector2(.042,.009),Vector2(.035,.019),
			Vector2(.022,.019),Vector2(.022,.008)],ALLOY,ZINC,16,FACE)
	box(Vector3(.341,0,-.13),Vector3(.255,.115,.007),Color("8b99b6"))
	box(Vector3(.341,-.031,-.126),Vector3(.19,.008,.002),Color("485878"))
	for s in [-1,1]:
		var bracket=Vector3(.341+.118*s,-.006,-.117)
		box(bracket,Vector3(.015,.094,.036),BONE,IRON)
		box(bracket+Vector3(-s*.01,-.041,0),Vector3(.036,.012,.036),BONE,IRON)
		box(bracket+Vector3(-s*.009,-.023,.016),Vector3(.033,.041,.008),BONE,IRON)
		screw(bracket+Vector3(0,.022,.018),s*.88)
	box(Vector3(.522,.028,-.132),Vector3(.061,.019,.003),Color("c5ae7c"),PAINT,Basis(Vector3.BACK,-.12))
	pose=Transform3D.IDENTITY
