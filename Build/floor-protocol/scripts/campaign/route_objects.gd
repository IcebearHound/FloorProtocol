extends "res://scripts/campaign/residential_objects.gd"
## Shared public-service fittings. Surface anchors are in metres, +Z faces the
## customer. Keep each group in its host's frame (particularly moving stock).
const STEEL=Color("b7c7c7")
const ENAMEL=Color("32716c")
const RUBBER=Color("252c31")
const SAFFRON=Color("e5ac4f")
const PAPER=Color("fff5df")
const KRAFT=Color("cb9964")
const FACE=Basis(Vector3.RIGHT,PI/2)

func locate(at: Vector3,yaw=0.):
	pose=Transform3D(Basis(Vector3.UP,yaw),at)

func clipboard(at: Vector3,yaw=0.,vertical=false):
	var prev=pose
	pose*=Transform3D(Basis(Vector3.UP,yaw)*(FACE if vertical else Basis.IDENTITY),at)
	soft(Vector3(0,.006,0),Vector3(.25,.012,.342),.014,KRAFT)
	box(Vector3(0,.016,.004),Vector3(.222,.009,.308),PAPER)
	box(Vector3(-.046,.021,-.115),Vector3(.095,.001,.017),ENAMEL)
	for i in 8:
		box(Vector3(0,.021,-.08+.028*i),Vector3(.19,.001,.002),JADE)
		if i<5:
			var w=.023+.007*((i*7)%5)
			box(Vector3(-.09+w*.5,.022,-.088+.028*i),Vector3(w,.002,.005),NAVY,PAINT,Basis(Vector3.UP,.051))
	for x in [-.032,.046]: box(Vector3(x,.021,.017),Vector3(.002,.001,.194),JADE)
	box(Vector3(.067,.022,.112),Vector3(.037,.002,.017),CLAY,PAINT,Basis(Vector3.UP,-.13))
	soft(Vector3(0,.023,-.151),Vector3(.098,.023,.038),.006,STEEL,METAL)
	tube([Vector3(-.032,.031,-.14),Vector3(-.032,.026,-.122),Vector3(.032,.026,-.122),Vector3(.032,.031,-.14)],.003,INK)
	if not vertical:
		rod(Vector3(.034,.028,-.032),Vector3(.086,.028,.091),.005,NAVY,PAINT,8)
		rod(Vector3(.034,.028,-.032),Vector3(.041,.028,-.016),.006,BRASS)
	pose=prev

func stamp(at: Vector3):
	soft(at+Vector3(0,.012,0),Vector3(.122,.024,.078),.013,NAVY)
	soft(at+Vector3(0,.024,0),Vector3(.112,.004,.067),.008,CLAY)
	turn(at,[Vector2(.028,.025),Vector2(.028,.04),Vector2(.016,.044),Vector2(.01,.078),Vector2(.024,.102),Vector2(.022,.115),Vector2(0,.12)],Color("9d4536"),GLAZE,16)
	turn(at,[Vector2(.014,.056),Vector2(.014,.066)],BRASS,METAL,16)

func tray(at: Vector3,w: float,d: float,tint: Color):
	soft(at+Vector3.UP*.009,Vector3(w,.018,d),.021,tint,GLAZE)
	for side in [-1,1]:
		box(at+Vector3(side*(w/2-.006),.028,0),Vector3(.012,.031,d-.024),tint,GLAZE)
		box(at+Vector3(0,.028,side*(d/2-.006)),Vector3(w-.024,.031,.012),tint,GLAZE)

func flask(at: Vector3,tint: Color,s=1.,pump=false):
	var prev=pose
	pose*=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*s),at)
	turn(Vector3.ZERO,[Vector2(.044,0),Vector2(.051,.01),Vector2(.051,.152),Vector2(.046,.166),Vector2(.022,.18),Vector2(.022,.194)],tint,GLAZE,16)
	turn(Vector3.ZERO,[Vector2(.052,.037),Vector2(.052,.128)],IVORY,PAINT,16)
	turn(Vector3.ZERO,[Vector2(.053,.053),Vector2(.053,.063)],tint,PAINT,16)
	box(Vector3(0,.095,.052),Vector3(.029,.021,.003),tint)
	turn(Vector3.ZERO,[Vector2(.026,.191),Vector2(.026,.215),Vector2(0,.215)],ENAMEL if pump else IVORY,PAINT,16)
	if pump:
		rod(Vector3(0,.215,0),Vector3(0,.245,0),.009,STEEL)
		soft(Vector3(.02,.243,0),Vector3(.09,.014,.028),.008,IVORY)
	pose=prev

func files(at: Vector3,count_files: int,seed: int):
	for i in count_files:
		var hue=[ENAMEL,KRAFT,NAVY,CLAY,JADE][(i+seed)%5]
		var base=at+Vector3(.073*i,0,.012*((i+seed)%3))
		box(base+Vector3(0,.157,0),Vector3(.068,.314,.26),hue)
		box(base+Vector3(0,.312,0),Vector3(.057,.003,.241),IVORY)
		box(base+Vector3(0,.204,.131),Vector3(.045,.14,.004),IVORY)
		for j in 3: box(base+Vector3(0,.247-.014*j,.134),Vector3(.035,.004,.003),hue)
		rod(base+Vector3(0,.064,.13),base+Vector3(0,.064,.135),.016,STEEL)
		rod(base+Vector3(0,.064,.135),base+Vector3(0,.064,.136),.011,INK,PAINT)

func crate(at: Vector3,tint: Color):
	# Ribbed returnable tote with recessed grips and a rolled stacking rim.
	box(at+Vector3.UP*.122,Vector3(.536,.244,.366),tint)
	for y in [.025,.204,.239]:
		soft(at+Vector3.UP*y,Vector3(.56,.018,.39),.015,tint.lightened(.13))
	for side in [-1,1]:
		for i in 9: box(at+Vector3(-.248+.062*i,.12,side*.185),Vector3(.01,.184,.013),tint.lightened(.08))
		box(at+Vector3(.269*side,.152,0),Vector3(.003,.049,.134),RUBBER)
		box(at+Vector3(0,.134,.193*side),Vector3(.154,.08,.006),IVORY)
		box(at+Vector3(0,.15,.197*side),Vector3(.126,.019,.005),tint)
		for x in 6: box(at+Vector3(-.056+x*.016,.114,.197*side),Vector3(.007,.023,.005),INK)

func conduit(a: Vector3,b: Vector3,r: float,tint: Color):
	var axis=(b-a).normalized()
	rod(a,b,r,tint,PAINT,16)
	for end in [a+axis*.1,b-axis*.1]:
		rod(end-axis*.046,end+axis*.046,r*1.14,STEEL,METAL,16)
		rod(end-axis*.017,end+axis*.017,r*1.38,tint,PAINT,16)

func dial(at: Vector3,r: float,angle: float,show_hand: bool=true):
	turn(at,[Vector2(r,0),Vector2(r,.04),Vector2(.93*r,.051),Vector2(.85*r,.051),Vector2(.83*r,.042)],STEEL,METAL,24,FACE)
	rod(at+Vector3(0,0,.032),at+Vector3(0,0,.043),.84*r,PAPER,PAINT,24)
	for j in 13:
		var rot=Basis(Vector3.FORWARD,-2.3+j*.38)
		box(at+rot*Vector3(0,r*.68,.044),Vector3(.04*r,.18*r,.002),CLAY if j>9 else RUBBER,PAINT,rot)
	if not show_hand: return
	var hand=Basis(Vector3.FORWARD,angle)
	box(at+hand*Vector3(0,r*.22,.046),Vector3(r*.049,r*.88,.003),CLAY,PAINT,hand)
	rod(at+Vector3(0,0,.045),at+Vector3(0,0,.05),.094*r,INK,PAINT)

func task_light(parent: Node3D,at: Vector3,r: float,energy: float,warm=true) -> SpotLight3D:
	# Tight, distance-faded pools under fixtures; never boost scene ambient.
	var spot=SpotLight3D.new()
	spot.name="Downlight"; parent.add_child(spot)
	spot.position=at; spot.rotation.x=-PI/2
	spot.light_color=Color("ffdfb4" if warm else "e1f2ff")
	spot.light_energy=energy; spot.spot_range=r; spot.spot_angle=49
	spot.spot_attenuation=.62; spot.distance_fade_enabled=true
	spot.distance_fade_begin=10; spot.distance_fade_length=4
	return spot
