extends "res://scripts/campaign/casting_surface.gd"
## Use the survey mesh as the datum: the original wireless pad and every
## table setting share this actual rim even on an already staged home.
const WALNUT=Color("ae6b40")
const EBONY=Color("694431")
const LINING=Color("b89262")
const GREEN=Color("47665f")
const AIR=1.76
const CHAIRS=[["Chair_01",PI*.5],["Chair_02",PI],["Chair_03",0.],["Chair_04",-PI*.5]]

static func fit(home: Node3D,visual: Node3D,layer: int):
	var wood=new()
	var table=visual.get_node("Table")
	var bounds=home.global_transform.affine_inverse()*table.global_transform*table.mesh.get_aabb()
	var center=bounds.get_center(); center.y=bounds.end.y
	wood.top(center,bounds.size)
	table.hide()
	for row in CHAIRS:
		var seat=visual.get_node(row[0])
		var bbox=home.global_transform.affine_inverse()*seat.global_transform*seat.mesh.get_aabb()
		var at=bbox.get_center(); at.y=bbox.position.y
		var chair=new()
		chair.pose=Transform3D(Basis(Vector3.UP,row[1]),at)
		chair.side_chair()
		chair.mount(home,"Pulled"+row[0],layer)
		seat.set_meta("fitted_seat",true)
		seat.hide()
	var axle=Vector3(3.593,3.218,.07)
	wood.brushes(axle)
	var dining=wood.mount(home,"DiningRoom",layer)
	var spinner=new()
	spinner.airfoils()
	var rotor=spinner.mount(dining,"Rotor",layer)
	rotor.position=axle; rotor.rotation.y=.24
	rotor.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rotor.set_meta("omega",AIR)
	for key in ["Ceiling_Fan","Ceiling_Fan_Blades"]: visual.get_node(key).hide()

func top(center: Vector3,extent: Vector3):
	var h=extent.y
	soft(center-Vector3.UP*.039,Vector3(extent.x,.078,extent.z),.087,WALNUT,WOOD,Basis.IDENTITY,.012)
	soft(center-Vector3.UP*.069,Vector3(extent.x+.011,.023,extent.z+.011),.089,EBONY,WOOD)
	soft(center-Vector3.UP*.096,Vector3(extent.x-.056,.048,extent.z-.058),.066,WALNUT,WOOD)
	# Recessed apron, corner bosses and a narrow brass string round the rim.
	for i in 2:
		var rot=Basis(Vector3.UP,i*PI*.5)
		var length=[extent.x,extent.z][i]; var width=[extent.z,extent.x][i]
		for s in [-1.,1.]:
			var apron=center+rot*Vector3(0,-.161,s*(width*.5-.114))
			box(apron,Vector3(length-.29,.141,.049),WALNUT,WOOD,rot)
			box(apron+rot*Vector3(0,-.052,.026*s),Vector3(length-.31,.008,.009),EBONY,WOOD,rot)
			box(center+rot*Vector3(0,-.052,s*width*.5),Vector3(length-.188,.006,.003),BRASS,METAL,rot)
	for sx in [-1.,1.]:
		for sz in [-1.,1.]:
			var foot=center+Vector3((extent.x*.5-.131)*sx,-h,(extent.z*.5-.129)*sz)
			turn(foot,[Vector2(.033,0),Vector2(.038,.054),Vector2(.033,.087),Vector2(.039,.099),Vector2(.048,h-.416),Vector2(.063,h-.353),Vector2(.049,h-.312),Vector2(.056,h-.289),Vector2(.054,h-.267)],WALNUT,WOOD,12)
			rod(foot,foot+Vector3.UP*.054,.039,BRASS,METAL,12)
			soft(foot+Vector3.UP*(h-.197),Vector3(.137,.174,.127),.011,WALNUT,WOOD)
			for side in [-1.,1.]:
				rod(foot+Vector3(0,h-.16,.058*side),foot+Vector3(0,h-.16,.069*side),.015,BRASS,METAL,12)

func side_chair():
	soft(Vector3(0,.502,0),Vector3(.559,.084,.548),.052,EBONY,WOOD)
	soft(Vector3(0,.529,0),Vector3(.568,.043,.559),.054,WALNUT,WOOD)
	soft(Vector3(0,.576,0),Vector3(.544,.088,.517),.085,LINING,CLOTH,Basis.IDENTITY,.04)
	soft(Vector3(0,.579,0),Vector3(.545,.007,.518),.085,GREEN,CLOTH)
	for s in [-1.,1.]:
		for d in [-1.,1.]:
			var at=Vector3(.231*s,0,.221*d)
			turn(at,[Vector2(.026,0),Vector2(.026,.03),Vector2(.022,.069),Vector2(.028,.274),Vector2(.039,.312),Vector2(.028,.35),Vector2(.033,.466)],WALNUT,WOOD,10)
			box(at+Vector3.UP*.435,Vector3(.067,.107,.067),EBONY,WOOD)
			rod(at,at+Vector3.UP*.036,.027,BRASS,METAL)
		rod(Vector3(.23*s,.21,-.219),Vector3(.23*s,.21,.219),.014,WALNUT,WOOD,8)
		var stile=Vector3(.258*s,.915,.256)
		soft(stile,Vector3(.059,.88,.067),.013,WALNUT,WOOD,Basis(Vector3.RIGHT,.083))
		soft(stile+Vector3(0,.424,.036),Vector3(.069,.033,.071),.012,EBONY,WOOD)
		rod(stile+Vector3(0,.407,.036),stile+Vector3(0,.417,.036),.038,BRASS,METAL,12)
	rod(Vector3(-.228,.242,-.221),Vector3(.228,.242,-.221),.016,EBONY,WOOD)
	# Upholstered back inclines away from the place setting. A row of
	# tacks is pressed into the fabric at the seam on the aisle side.
	var tilt=Basis(Vector3.RIGHT,.083)
	var head=Vector3(0,1.069,.262)
	soft(head,Vector3(.515,.059,.551),.048,EBONY,WOOD,tilt*FACE)
	soft(head+tilt.z*.021,Vector3(.451,.052,.484),.056,LINING,CLOTH,tilt*FACE,.025)
	soft(head-tilt.z*.026,Vector3(.469,.087,.477),.069,LINING,CLOTH,tilt*FACE,.042)
	for d in [-1.,1.]:
		for i in 6:
			var at=head+tilt*Vector3(.188*d,-.183+i*.073,.047)
			rod(at,at+tilt.z*.004,.007,BRASS,METAL,6)
		soft(head+tilt.y*.255*d,Vector3(.534,.048,.09),.015,WALNUT,WOOD,tilt)
		rod(head+tilt*Vector3(-.191,.253*d,.045),head+tilt*Vector3(.191,.253*d,.045),.004,LINING,WOOD,6)

func brushes(p: Vector3):
	turn(p,[Vector2(.024,.112),Vector2(.024,.297),Vector2(.082,.299),Vector2(.127,.346),Vector2(.13,.375)],Color.WHITE,COPPER,24)
	turn(p,[Vector2(0,-.122),Vector2(.061,-.119),Vector2(.088,-.093),Vector2(.105,-.044),Vector2(.149,-.02),Vector2(.186,.006),Vector2(.191,.064),Vector2(.152,.105),Vector2(.076,.132),Vector2(0,.134)],GREEN,GLAZE,32)
	for k in [0.,.055]:
		turn(p,[Vector2(.184,k-.005),Vector2(.194,k-.001),Vector2(.194,k+.008),Vector2(.185,k+.011)],Color.WHITE,COPPER)
	for i in 19:
		var b=Basis(Vector3.UP,TAU*i/19.)
		box(p+Vector3.UP*.032+b.z*.19,Vector3(.019,.034,.005),INK,RUBBER,b*Basis(Vector3.BACK,.12))
	# Short pull with a turned wooden bead. Keep it under the blade roots.
	var chain=p+Vector3(-.038,-.103,.023)
	rod(chain,chain-Vector3.UP*.282,.0026,BRASS,METAL,6)
	turn(chain-Vector3.UP*.305,[Vector2(0,0),Vector2(.024,.021),Vector2(.014,.058),Vector2(.01,.057),Vector2(.005,.061)],LINING,WOOD,12)

func airfoils():
	for i in 4:
		var yaw=Basis(Vector3.UP,PI*i*.5)
		var pitch=yaw*Basis(Vector3.RIGHT,.134)
		rod(yaw.x*.136,yaw.x*.415,.026,Color.WHITE,COPPER,12)
		for s in [-1.,1.]:
			var bracket=yaw.x*.522+pitch.z*.069*s
			rod(yaw.x*.307,bracket,.019,Color.WHITE,COPPER,10)
			rod(bracket-pitch.y*.015,bracket+pitch.y*.042,.019,BRASS,METAL)
		soft(pitch*Vector3(.876,.026,0),Vector3(1.031,.023,.233),.084,WALNUT,WOOD,pitch,.006)
		for edge in [-1.,1.]:
			box(pitch*Vector3(.891,.014,.1*edge),Vector3(.812,.002,.006),LINING,WOOD,pitch)

## Stop over several turns on a cut, pick up at the current angle when
## power returns. Use the same game delta as the fridge door (pause-safe).
static func coast(rotor: Node3D,live: bool,delta: float):
	var omega=float(rotor.get_meta("omega",0.))
	var target=AIR if live else 0.
	if omega!=target:
		omega=move_toward(omega,target,(.95 if live else .41)*delta)
		rotor.set_meta("omega",omega)
	if omega>0. and delta>0.: rotor.rotation.y=fposmod(rotor.rotation.y+omega*delta,TAU)
