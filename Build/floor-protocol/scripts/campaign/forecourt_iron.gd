extends "res://scripts/campaign/casting_surface.gd"
## The moving pieces stay separate from the ironwork. No extra pickable
## surfaces or mass are attached to the shared collision bodies.
const Livery=preload("res://scripts/campaign/petrol_eaves.gd")

func switch_box():
	# Relative to the centre of the gate's right post, facing the window side.
	casting(Vector3(1.49,1.26,.135),Vector3(.454,.868,.153),.039,IRON)
	casting(Vector3(1.49,1.26,.208),Vector3(.456,.87,.021),.039,ZINC)
	casting(Vector3(1.49,1.26,.224),Vector3(.435,.85,.034),.032,PAINT,Livery.PLATE)
	for x in [1.307,1.673]:
		for y in [.876,1.645]: stud(Vector3(x,y,.241),1.2)
	casting(Vector3(1.49,1.551,.243),Vector3(.349,.121,.015),.012,ZINC)
	casting(Vector3(1.49,1.551,.251),Vector3(.336,.108,.009),.009,RUBBER)
	rod(Vector3(1.61,1.55,.254),Vector3(1.61,1.55,.272),.035,Color.WHITE,COPPER,24)
	casting(Vector3(1.49,1.19,.246),Vector3(.186,.576,.02),.04,IRON)
	casting(Vector3(1.49,1.19,.258),Vector3(.095,.513,.015),.04,RUBBER,Color("79777b"))
	for x in [1.421,1.559]:
		rod(Vector3(x,.934,.271),Vector3(x,1.446,.271),.012,Color.WHITE,ZINC,16)
		for y in [.94,1.44]:
			casting(Vector3(x,y,.266),Vector3(.048,.037,.043),.007,ZINC)
			stud(Vector3(x,y,.287),.79)
	# Enamel pointer and mechanical graduations: the arm travels 36 cm.
	for j in 13:
		var y=1.01+.03*j
		var w=.063 if j%3==0 else .035
		box(Vector3(1.608+w*.5,y,.242),Vector3(w,.006,.003),IVORY)
	for j in 3:
		var y=1.11+.075*j
		for side in [-1,1]:
			box(Vector3(1.349+side*.019,y,.243),Vector3(.054,.024,.004),IVORY,PAINT,Basis(Vector3.BACK,side*.59))
	casting(Vector3(1.49,.866,.241),Vector3(.266,.033,.01),.004,ORANGE)
	for j in 8:
		box(Vector3(1.379+j*.032,.866,.247),Vector3(.012,.029,.003),Color.WHITE,RUBBER,Basis(Vector3.BACK,-.55))

func pull_handle():
	casting(Vector3(0,0,.019),Vector3(.193,.079,.062),.017,ZINC)
	casting(Vector3(0,0,.051),Vector3(.143,.068,.025),.009,IRON)
	for side in [-1,1]:
		var x=side*.054
		rod(Vector3(x,0,.056),Vector3(x,0,.151),.022,Color.WHITE,ZINC,16)
		rod(Vector3(x,0,.059),Vector3(x,0,.081),.029,Color.WHITE,COPPER,16)
		rod(Vector3(x,0,.083),Vector3(x,0,.132),.025,Color.WHITE,IRON,16)
	rod(Vector3(-.178,0,.15),Vector3(.178,0,.15),.029,Color.WHITE,ZINC,20)
	# Scuffed, rounded orange handgrip with vulcanite end stops.
	turn(Vector3(0,0,.15),[Vector2(.029,-.153),Vector2(.037,-.153),Vector2(.042,-.143),Vector2(.042,.143),Vector2(.037,.153),Vector2(.029,.153)],Color.WHITE,ORANGE,24,AXLE)
	for side in [-1,1]:
		var x=.167*side
		rod(Vector3(x-.014,0,.15),Vector3(x+.014,0,.15),.045,Color.WHITE,RUBBER,20)
		for i in 4:
			var q=(.095+i*.013)*side
			rod(Vector3(q-.002,0,.15),Vector3(q+.002,0,.15),.043,Color.WHITE,RUBBER,16)
		stud(Vector3(x,0,.193),.86)

func crate():
	soft(Vector3(0,.348,0),Vector3(.648,.445,.464),.031,Livery.RED)
	for y in [.16,.52]:
		soft(Vector3(0,y,0),Vector3(.67,.052,.491),.026,Color.WHITE,IRON)
		soft(Vector3(0,y+.019,0),Vector3(.672,.013,.493),.026,Color.WHITE,ZINC)
	soft(Vector3(0,.564,0),Vector3(.671,.032,.492),.033,Color.WHITE,RUBBER)
	soft(Vector3(0,.59,0),Vector3(.674,.045,.5),.032,Livery.OXIDE)
	for side in [-1,1]:
		for x in [-.31,.31]:
			casting(Vector3(x,.354,side*.218),Vector3(.028,.33,.034),.007,ZINC)
		for i in 6:
			casting(Vector3(side*.325,.304+i*.027,0),Vector3(.01,.016,.273),.005,RUBBER)
		# Woven straps pass under the box. No extra box covering the buckles.
		var band=.244*side
		for z in [-.252,.252]:
			casting(Vector3(band,.372,z),Vector3(.054,.489,.014),.007,ORANGE)
		soft(Vector3(band,.618,0),Vector3(.054,.013,.518),.006,Color.WHITE,ORANGE)
		for edge in [-.021,.021]:
			box(Vector3(band+edge,.625,0),Vector3(.002,.001,.512),IVORY)
		casting(Vector3(band,.451,.263),Vector3(.092,.128,.016),.011,ZINC)
		casting(Vector3(band,.453,.277),Vector3(.072,.103,.018),.008,RUBBER)
		casting(Vector3(band,.444,.29),Vector3(.053,.078,.024),.008,ORANGE)
		rod(Vector3(band-.043,.483,.292),Vector3(band+.043,.483,.292),.009,Color.WHITE,ZINC,12)
	for x in [-.104,-.05,0.,.05,.104]:
		casting(Vector3(x,.344,.234),Vector3(.025,.235,.021),.011,IRON)
	soft(Vector3(0,.615,0),Vector3(.387,.008,.201),.012,IVORY)
	box(Vector3(0,.62,.062),Vector3(.285,.003,.013),Color("913623"))
	# The existing trolley's handle posts rise at x +/- .19.
	for x in [-.19,.19]:
		rod(Vector3(x,.77,.27),Vector3(x,.85,.27),.021,Color.WHITE,ZINC,14)
		rod(Vector3(x,.847,.27),Vector3(x,.858,.27),.03,Color.WHITE,IRON,16)
	rod(Vector3(-.178,.85,.27),Vector3(.178,.85,.27),.028,Color.WHITE,ORANGE,20)
	pose.origin=Vector3(0,.85,0)
	for side in [-1,1]:
		knurl(side*.095,.27,.069)
		for x in [.021,.17]:
			var q=side*x
			rod(Vector3(q-.004,0,.27),Vector3(q+.004,0,.27),.036,Color.WHITE,COPPER,16)
	pose=Transform3D.IDENTITY

func warning_cage():
	turn(Vector3.ZERO,[Vector2(.144,-.148),Vector2(.151,-.134),Vector2(.151,-.106),Vector2(.122,-.085),Vector2(.12,-.08),Vector2(0,-.08)],Color.WHITE,IRON)
	for y in [-.066,.081,.128]:
		turn(Vector3.ZERO,[Vector2(.118,y-.006),Vector2(.13,y-.006),Vector2(.13,y+.006),Vector2(.118,y+.006)],Color.WHITE,ZINC,20)
	for n in 6:
		var leg=Vector3.FORWARD.rotated(Vector3.UP,n*TAU/6)*.127
		rod(leg-Vector3.UP*.097,leg+Vector3.UP*.135,.007,Color.WHITE,IRON,8)
	rod(Vector3(0,.127,0),Vector3(0,.139,0),.131,Color.WHITE,IRON,20)
