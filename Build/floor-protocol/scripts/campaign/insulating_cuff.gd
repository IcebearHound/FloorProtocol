extends "res://scripts/campaign/casting_surface.gd"
## Arc sleeve over the original arm, not a view-model stand-in. Coordinates
## run from the heel of the hand along its true forearm to the elbow.
const FABRIC=Color("455350")
const SEAM=Color("2a3839")
const HEM=Color("1d2b2b")
const SADDLE=Color("81523a")
const TAPE=Color("db9c47")

static func install(root: Node3D):
	var short=new()
	short.wrist()
	var behind=new()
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
	var across=pose_data.palm.basis.x
	align(parts[0],wrist,elbow,across,.232)
	align(parts[1],elbow,pose_data.shoulder.origin,across,.271)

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

func pleats(rings: Array):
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
			var tint=FABRIC.lerp(SEAM,(1. if j==8 else .41*maxf(0.,slope)))
			point(radial*radius+Vector3.UP*(y+shift),normal,tint)
		if previous>=0: join(previous,steps)
		previous=start
