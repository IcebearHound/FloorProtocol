extends "res://scripts/campaign/casting_surface.gd"
## Arc sleeve over the original arm, not a view-model stand-in. Coordinates
## run from the heel of the hand along its true forearm to the elbow.
const FABRIC=Color("455350")
const SEAM=Color("2a3839")
const HEM=Color("1d2b2b")
const SADDLE=Color("81523a")
const TAPE=Color("db9c47")

static func install(root: Node3D,service: bool=false):
	var short=new()
	var behind=new()
	if service:
		short.service_cuff()
		behind.pleats([[0.,-.036],[.04,-.027],[.054,-.008],[.055,.019],[.051,.035],
			[.057,.06],[.058,.117],[.061,.157],[.059,.169],[.064,.22],[.064,.251],
			[.058,.272],[.043,.289],[.024,.301],[0.,.305]],Color("344565"))
	else:
		short.wrist()
		behind.bicep()
	return [short.attach(root,"InsulatedCuff"),behind.attach(root,"CanvasSleeve")]

static func align(segment: Node3D,from: Vector3,to: Vector3,lateral: Vector3,nominal: float):
	var upper=(to-from).normalized()
	var across=lateral.slide(upper).normalized()
	if across.length_squared()<.5: across=upper.cross(Vector3.FORWARD if absf(upper.z)<.91 else Vector3.UP).normalized()
	var axis=Basis(across,upper*from.distance_to(to)/nominal,across.cross(upper))
	segment.global_transform=Transform3D(axis,from)

static func follow(parts: Array,pose_data: Dictionary):
	var elbow=pose_data.forearm.origin
	var wrist=pose_data.skin_hand.origin
	var across=-pose_data.palm.basis.x
	align(parts[0],wrist,elbow,across,.232)
	align(parts[1],elbow,pose_data.shoulder.origin,across,.271)

func service_cuff():
	# A closed lining behind the sewn wrist, with the buckle on the
	# camera-facing side of the forearm rather than underneath the elbow.
	var binding=Color("222c40")
	turn(Vector3.ZERO,[Vector2(0,.012),Vector2(.023,.012),Vector2(.031,-.003),
		Vector2(.035,-.003),Vector2(.037,.002),Vector2(.040,.044)],binding,CLOTH,32)
	for n in 36:
		var out=Basis(Vector3.UP,n*TAU/36.)*Vector3.RIGHT
		rod(out*.0365+Vector3.UP*.003,out*.039+Vector3.UP*.031,.0011,Color("192134"),CLOTH,5)
	turn(Vector3.ZERO,[Vector2(.037,.028),Vector2(.042,.03),Vector2(.043,.052),
		Vector2(.041,.058)],binding,CLOTH,32)
	for h in [.033,.048]:
		turn(Vector3.ZERO,[Vector2(.043,h),Vector2(.043,h+.0015)],TAPE,PAINT,32)
	casting(Vector3(0,.041,.041),Vector3(.037,.021,.007),.004,RUBBER)
	stud(Vector3(.009,.041,.044),.40)
	box(Vector3(-.008,.041,.045),Vector3(.012,.003,.001),TAPE,PAINT)
	pleats([[.039,.05],[.045,.056],[.047,.064],[.045,.071],[.048,.079],[.047,.09],
		[.049,.113],[.047,.123],[.051,.139],[.053,.159],[.051,.172],[.054,.20],
		[.052,.214],[.055,.228],[.053,.243],[.043,.256],[.024,.265],[0.,.269]],Color("3a4d70"))

func wrist():
	# Turned-back lip, visible inner lining and knitted seal.
	turn(Vector3.ZERO,[Vector2(.026,.037),Vector2(.032,.013),Vector2(.038,.013),Vector2(.04,.019),Vector2(.044,.064),Vector2(.046,.07)],HEM,CLOTH)
	for n in 32:
		var out=Basis(Vector3.UP,n*TAU/32.)*Vector3.RIGHT
		rod(out*.0385+Vector3.UP*.018,out*.0415+Vector3.UP*.047,.00155,SEAM,CLOTH,6)
	turn(Vector3.ZERO,[Vector2(.039,.038),Vector2(.045,.036),Vector2(.0475,.041),Vector2(.049,.063),Vector2(.047,.07)],SEAM,CLOTH)
	for k in [.042,.059]:
		turn(Vector3.ZERO,[Vector2(.048,k),Vector2(.049,k+.002)],TAPE,PAINT)
	casting(Vector3(.001,.052,.047),Vector3(.049,.022,.008),.007,RUBBER)
	stud(Vector3(.015,.051,.05),.48)
	box(Vector3(-.011,.052,.051),Vector3(.018,.003,.001),TAPE,PAINT)
	box(Vector3(-.011,.047,.051),Vector3(.018,.001,.001),IVORY,PAINT)
	# The sleeve gathers in biased folds above the webbing.
	pleats([[.045,.061],[.053,.068],[.056,.075],[.053,.082],[.056,.088],[.057,.099],[.055,.112],[.058,.123],[.058,.138],[.056,.143],[.061,.154],[.063,.176],[.061,.182],[.064,.203],[.062,.214],[.064,.231],[.062,.248],[.049,.258],[.02,.263],[0.,.263]])

func bicep():
	pleats([[0.,-.04],[.042,-.031],[.061,-.013],[.063,.011],[.065,.028],[.063,.044],[.067,.052],[.069,.09],[.066,.116],[.07,.14],[.074,.194],[.071,.209],[.078,.26]])

func pleats(rings: Array,fabric: Color=FABRIC):
	# Offset each ring instead of a stack of rotationally symmetric tubes.
	use(CLOTH)
	var previous=-1
	var steps=22
	for n in rings.size():
		var r=float(rings[n][0]); var y=float(rings[n][1])
		var slope=(r-rings[maxi(0,n-1)][0])*59.
		var start=count
		for j in steps:
			var a=j*TAU/steps
			var radial=Vector3(cos(a),0,sin(a))
			var shift=smoothstep(.065,.089,y)*.0045*sin(a*2.+y*38.)+.0017*sin(y*53.+a)
			var radius=r+minf(.002,r*.14)*sin(5.*a+y*26.)
			var normal=(radial-Vector3.UP*slope).normalized()
			var tint=fabric.lerp(SEAM,(1. if j==8 else .41*maxf(0.,slope)))
			point(radial*radius+Vector3.UP*(y+shift),normal,tint)
		if previous>=0: join(previous,steps)
		previous=start

# Push the same working jacket up above the bite; the bandage has to
# touch the original skin along the middle of the exposed forearm.
static func roll(mounting: Node3D):
	var parts=install(mounting)
	for part in parts:
		part.layers=2; part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	var tuck=new()
	tuck.rolled_end()
	parts[0].mesh=tuck.bake()
	return parts

func rolled_end():
	turn(Vector3.ZERO,[Vector2(.026,.023),Vector2(.043,.001),Vector2(.049,.002),Vector2(.053,.008),Vector2(.054,.011),Vector2(.059,.018),Vector2(.057,.027),Vector2(.061,.033),Vector2(.06,.047),Vector2(.065,.056),Vector2(.064,.076),Vector2(.053,.083),Vector2(.02,.083)],FABRIC,CLOTH,26)
	turn(Vector3.ZERO,[Vector2(.05,.003),Vector2(.054,.005),Vector2(.054,.007),Vector2(.053,.009)],SEAM,CLOTH)
	for n in 4:
		var y=.013+n*.0028
		turn(Vector3.ZERO,[Vector2(.057,y),Vector2(.059,y+.001),Vector2(.057,y+.002)],HEM,CLOTH)
	turn(Vector3.ZERO,[Vector2(.058,.022),Vector2(.06,.023),Vector2(.06,.026),Vector2(.057,.027)],TAPE,PAINT)
	var buckle=Basis(Vector3.UP,-.38)
	soft(buckle*Vector3(0,.043,.059),Vector3(.022,.008,.041),.006,SADDLE,CLOTH,buckle*FACE)
	stud(buckle*Vector3(0,.037,.063),.48,buckle*FACE)

static func push_up(parts: Array,eq,side: String):
	var arm=eq.chains[side]
	var shoulder=eq.world_pose(arm.arm).origin
	var elbow=eq.world_pose(arm.forearm).origin
	var toward=eq.world_pose(arm.hand).origin-elbow
	var inside=elbow-shoulder
	var span=minf(.058,toward.length()*.228)
	var lateral=toward.cross(inside).normalized()
	align(parts[0],elbow+toward.normalized()*span,elbow,lateral,.058)
	align(parts[1],elbow,shoulder,lateral,.271)
