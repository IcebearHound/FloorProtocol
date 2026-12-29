extends "res://scripts/campaign/casting_surface.gd"
## All moving parts use the station's local XY service plane. The front of
## the glass and the face of the rack share the same calibrated depth.
const BAKELITE=21
const OXBLOOD=preload("res://assets/ward_castings/oxblood.png")
const FACEPLANE=.288
const SET=Vector3(.626,.079,.288)
const POST=Vector3(.426,-.275,.209)
const TAIL=Vector3(0,-.266,.025)
const RACK=Vector3(-.244,-.256,FACEPLANE)
# Printed insert index follows the travel centre and the physical width.
const KEYS={
	"back":[Vector3(-.614,-.363,.261),.306,0],
	"next":[Vector3(-.276,-.363,.261),.306,1],
	"replay":[Vector3(.114,-.363,.261),.366,2],
	"end":[Vector3(.735,.662,.132),.267,3],
}
const JEWEL=Vector3(.545,.444,.19)
const STEEL=Color("9ba19d")
const SHADOW=Color("506589")
const OLD=Color("dbc095")

func surface(finish: int) -> StandardMaterial3D:
	if finish!=BAKELITE: return super.surface(finish)
	var m=super.surface(GLAZE)
	m.albedo_texture=OXBLOOD
	m.albedo_color=Color(1.18,1.11,1.13)
	m.uv1_triplanar=true; m.uv1_scale=Vector3.ONE*4.1
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness=.32
	m.clearcoat_enabled=true; m.clearcoat=.47; m.clearcoat_roughness=.23
	return m

func lip(center: Vector3,w: float,h: float,r: float,wire: float,tone: Color,finish: int):
	var path=PackedVector3Array()
	for k in 4:
		var pivot=Vector3((w-r)*(1 if k in [0,3] else -1),(h-r)*(1 if k<2 else -1),0)
		for i in 7:
			var a=(k+i/6.)*PI*.5
			path.append(center+pivot+Vector3(cos(a),sin(a),0)*r)
	path.append(path[0])
	sweep(path,wire,tone,finish,8)

func cabinet(center: Vector3):
	soft(Vector3(0,.11,-.36),Vector3(2.12,.695,1.578),.119,Color.WHITE,IRON,FACE,.049)
	casting(Vector3(0,.11,-.011),Vector3(2.074,1.541,.059),.102,ZINC,STEEL)
	casting(Vector3(0,.11,.022),Vector3(2.059,1.525,.030),.099,RUBBER)
	casting(Vector3(0,.11,.044),Vector3(2.021,1.499,.048),.091,IRON)
	lip(Vector3(0,.11,.068),.98,.717,.068,.004,LIGHT,ZINC)
	for side in [-1,1]:
		for y in [-.551,.108,.772]: stud(Vector3(.924*side,y,.068),1.18)
	for i in 3:
		var at=Vector3(-.91+.069*i,.848,-.403)
		rod(at,at+Vector3.UP*.96,.021,STEEL,ZINC,16)
		rod(at,at+Vector3.UP*.087,.029,Color.WHITE,COPPER,12)
	# The pressed-metal hood steps down to a soft black light trap.
	soft(center-Vector3.BACK*.112,Vector3(1.215,.216,.754),.075,Color.WHITE,JADE,FACE,.025)
	casting(center-Vector3.BACK*.006,Vector3(1.172,.719,.027),.060,ZINC,STEEL)
	casting(center+Vector3.BACK*.004,Vector3(1.15,.701,.010),.052,RUBBER)
	lip(center+Vector3.BACK*.012,.556,.339,.041,.010,Color.WHITE,RUBBER)
	lip(center+Vector3.BACK*.009,.537,.324,.021,.005,STEEL,ZINC)
	# Number plate and acoustic grille, rather than printed vent lines.
	casting(Vector3(-.779,.674,.087),Vector3(.195,.162,.036),.027,COPPER)
	casting(Vector3(-.779,.674,.108),Vector3(.179,.145,.012),.021,RUBBER)
	for side in [-1,1]:
		stud(Vector3(-.779+side*.074,.674,.114),.5)
	for i in 7:
		var y=.674+(i-3)*.018
		casting(Vector3(.018,y,.069),Vector3(.327-.006*i*i,.010,.005),.005,RUBBER,SHADOW)
	# Two brass cheeks and a padded seat carry the weight of the receiver.
	casting(Vector3(.628,.112,.105),Vector3(.464,.843,.098),.064,RUBBER)
	casting(Vector3(.628,.112,.142),Vector3(.438,.816,.066),.051,JADE)
	casting(Vector3(.628,.082,.176),Vector3(.305,.597,.024),.070,RUBBER)
	for side in [-1,1]:
		for y in [-.224,.455]: stud(Vector3(.628+side*.177,y,.174),.88)
		casting(Vector3(.628+side*.103,.036,.202),Vector3(.074,.411,.039),.027,IRON)
		for row in 6:
			casting(Vector3(.628+side*.103,.124-.039*row,.224),Vector3(.045,.009,.009),.004,RUBBER)
		casting(Vector3(.628+side*.105,-.157,.244),Vector3(.046,.068,.129),.017,COPPER)
		casting(Vector3(.628+side*.105,-.129,.263),Vector3(.041,.020,.083),.009,RUBBER)
	turn(POST,[Vector2(.035,-.111),Vector2(.035,-.022),Vector2(.030,-.017),Vector2(.022,-.014),Vector2(.016,0),Vector2(0,0)],Color.WHITE,COPPER,12,FACE)
	# The short service apron ends above the dialogue-safe band.
	casting(Vector3(-.244,-.313,.157),Vector3(1.217,.248,.197),.047,IRON)
	casting(Vector3(-.244,-.316,.250),Vector3(1.186,.222,.028),.031,RUBBER)
	casting(RACK+Vector3(0,-.007,-.016),Vector3(1.024,.061,.016),.009,RUBBER)
	casting(RACK+Vector3(0,0,-.011),Vector3(1.015,.030,.010),.009,ZINC,STEEL)
	casting(RACK+Vector3(0,0,-.006),Vector3(1.,.015,.005),.005,RUBBER,SHADOW)
	turn(JEWEL,[Vector2(.041,-.023),Vector2(.041,-.014),Vector2(.035,.001),Vector2(.024,.001),Vector2(.024,-.005),Vector2(0,-.005)],Color.WHITE,COPPER,28,FACE)
	casting(Vector3(.735,.662,.097),Vector3(.337,.168,.066),.035,JADE)
	for key in KEYS:
		var at=KEYS[key][0]; var width=KEYS[key][1]
		casting(at,Vector3(width+.023,.120,.024),.021,ZINC,STEEL)
		casting(at+Vector3.BACK*.011,Vector3(width+.014,.11,.016),.016,RUBBER)

func ticks(span: float,last: int,rate: int):
	for i in last+1:
		var major=i%rate==0 or i==last
		var x=span*(float(i)/last-.5)
		var h=.018 if major else .008
		box(RACK+Vector3(x,-.019-h*.5,-.007),Vector3(.003,h,.002),IVORY if major else STEEL,PAINT)

func jewel():
	turn(Vector3.ZERO,[Vector2(.024,-.005),Vector2(.024,.002),Vector2(.021,.009),Vector2(.015,.014),Vector2(0,.016)],Color.WHITE,GLAZE,28,FACE)

func button(id: String):
	var width=KEYS[id][1]
	casting(Vector3.ZERO,Vector3(width,.098,.033),.013,BAKELITE if id=="end" else JADE if id=="replay" else IRON)
	casting(Vector3(0,-.042,.015),Vector3(width-.027,.005,.006),.002,COPPER if id=="end" else ZINC,STEEL)

func shuttle():
	# The fine orange index sits on the glass's seek plane, not a full
	# graduation ahead of the scale at either end.
	casting(Vector3(0,0,-.004),Vector3(.055,.055,.012),.011,COPPER)
	casting(Vector3(0,0,.002),Vector3(.043,.042,.005),.007,ORANGE)
	for side in [-1,1]:
		casting(Vector3(.012*side,0,.005),Vector3(.003,.030,.002),.001,RUBBER)
	box(Vector3(0,-.029,.002),Vector3(.004,.015,.002),IVORY,PAINT)

func hook():
	rod(Vector3(-.134,0,0),Vector3(.134,0,0),.018,Color.WHITE,ZINC,20)
	for side in [-1,1]:
		var elbow=Vector3(side*.121,0,0)
		rod(elbow,elbow+Vector3.BACK*.088,.015,LIGHT,COPPER,16)
		rod(elbow+Vector3.BACK*.088,elbow+Vector3(0,.046,.105),.016,LIGHT,COPPER,16)
		rod(elbow+Vector3(0,.03,.100),elbow+Vector3(0,.058,.110),.018,Color.WHITE,RUBBER,16)
		rod(elbow-Vector3.RIGHT*.012,elbow+Vector3.RIGHT*.012,.029,LIGHT,COPPER,18)

func phone():
	# Bowed grip, rounded-square section, flared shoulders. Keep the palm
	# clear of the cradle even with the two transducers seated.
	use(BAKELITE)
	const N=28
	# Descend inside both bells behind their perforated face plates.
	var rows=[
		[-.218,.043,.033,.011],[-.172,.076,.043,-.002],[-.138,.067,.041,0.],
		[-.108,.047,.042,.018],[-.080,.037,.036,.047],[-.051,.035,.033,.059],
		[0.,.034,.032,.063],[.060,.035,.034,.059],[.092,.039,.038,.038],
		[.118,.053,.042,.011],[.150,.070,.043,-.002],[.182,.077,.043,-.002],
		[.214,.049,.034,.010],
	]
	for i in rows.size():
		var row=rows[i]
		var low=rows[maxi(0,i-1)]; var high=rows[mini(rows.size()-1,i+1)]
		for k in N:
			var angle=TAU*k/N
			var x=signf(cos(angle))*pow(absf(cos(angle)),.73)
			var z=signf(sin(angle))*pow(absf(sin(angle)),.73)
			var along=Vector3(x*(high[1]-low[1]),high[0]-low[0],high[3]-low[3]+z*(high[2]-low[2]))
			var normal=Vector3(x/row[1],0,z/row[2]).slide(along.normalized()).normalized()
			point(Vector3(x*row[1],row[0],row[3]+z*row[2]),normal,Color.WHITE)
		if i: join(count-N*2,N)
	cap(count-N*rows.size(),N,false); cap(count-N,N,true)
	for side in [-1,1]:
		var at=Vector3(0,.168*side,.011)
		var axis=Basis(Vector3.RIGHT,side*.17)*FACE
		var ear=side>0
		var r=.103 if ear else .092
		turn(at,[Vector2(0,-.067),Vector2(r-.018,-.067),Vector2(r-.007,-.061),Vector2(r,-.049),Vector2(r,-.035),Vector2(r-.003,-.033),Vector2(r-.003,-.030),Vector2(r,-.026),Vector2(r,.014),Vector2(r-.005,.032),Vector2(r-.018,.046),Vector2(r-.039,.054),Vector2(0,.054)],Color.WHITE,BAKELITE,44,axis)
		turn(at,[Vector2(r,-.034),Vector2(r+.001,-.033),Vector2(r+.001,-.029),Vector2(r,-.028)],OLD,COPPER,44,axis)
		turn(at,[Vector2(r-.009,.035),Vector2(r-.011,.042),Vector2(r-.015,.044),Vector2(r-.02,.044)],LIGHT,BAKELITE,44,axis)
		var face=at+axis.y*.054
		var aperture=.048 if ear else .041
		turn(face,[Vector2(aperture+.006,-.004),Vector2(aperture+.004,.004),Vector2(aperture,.006),Vector2(aperture-.002,.002)],Color.WHITE,BAKELITE,36,axis)
		# Small perforations are dark bores with a fine moulded return.
		for band in 3:
			var count_in_ring=[1,6,12][band]
			for h in count_in_ring:
				var angle=TAU*h/count_in_ring
				var bore=face+axis*Vector3(sin(angle),0,cos(angle))*(.016*band)
				turn(bore,[Vector2(.006,0),Vector2(.004,.0015),Vector2(0,.0015)],SHADOW,RUBBER,10,axis)
	for i in 5:
		var y=-.213-i*.011
		var r=.022-i*.002
		rod(Vector3(0,y,.025),Vector3(0,y-.011,.025),r,Color.WHITE,RUBBER,14)
		rod(Vector3(0,y,.025),Vector3(0,y-.005,.025),r+.002,SHADE,RUBBER,14)

func flex():
	# One continuous helix around a hanging return curve. The transform is
	# stretched between the fixed gland and the handset, not a pile of rings.
	var end=SET+TAIL-POST
	var a=Vector3(.011,-.025,.022)
	var d=end+Vector3(0,-.038,.003)
	var b=Vector3(-.011,-.185,.098)
	var c=end+Vector3(-.025,-.241,.041)
	var path=PackedVector3Array([Vector3.ZERO])
	const SAMPLES=240
	for i in SAMPLES+1:
		var t=float(i)/SAMPLES
		var p=a.bezier_interpolate(b,c,d,t)
		var tangent=a.bezier_derivative(b,c,d,t).normalized()
		var side=tangent.cross(Vector3.BACK).normalized()
		var angle=TAU*17*t
		var radius=.018*smoothstep(0.,.07,t)*smoothstep(0.,.07,1.-t)
		path.append(p+(side*cos(angle)+side.cross(tangent)*sin(angle))*radius)
	path.append(end)
	sweep(path,.0057,Color.WHITE,RUBBER,8)
