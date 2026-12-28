extends "res://scripts/campaign/casting_surface.gd"
## Metres. The winch, second grip, thumb latch and roller gate each keep
## their own pivot. No animation, collision or timing is baked into the mesh.
const Z=Color("e1e1c7")
const COAL=Color("484141")
const MOSS=Color("386161")
const AMBER=Color("ffbb55")
const SKIN=Color("dad8c1")
const GREY=Color("646a66")
const RUST=Color("9c533b")
const SHOE=Color("323a3a")
const ORCHE=Color("e2a442")
const EAST=Vector3.RIGHT
const UP=Vector3.UP
const OUT=Vector3.BACK

# Both sides of every crossed pair use the same local mesh. An axle on
# the end of each arm meets the channel in the deep flank of the upright.
# One finish and one instance stream per shape, at every distance.
func upright() -> ArrayMesh:
	box(Vector3(0,.018,0),Vector3(.043,1.414,.203),MOSS,ZINC)
	box(Vector3(0,.726,0),Vector3(.051,.044,.246),COAL,ZINC)
	var coarse=sections[ZINC].commit_to_arrays()[Mesh.ARRAY_INDEX].size()
	for sign in [-1,1]:
		box(Vector3(0,.036,.106*sign),Vector3(.028,1.349,.01),COAL,ZINC)
		for edge in [-1,1]:
			box(Vector3(.019*edge,.057,.11*sign),Vector3(.008,1.33,.021),Z,ZINC)
		for y in [-.64,.02,.689]:
			box(Vector3(0,y,.117*sign),Vector3(.05,.076,.03),GREY,ZINC)
			box(Vector3(0,y,.133*sign),Vector3(.034,.052,.004),AMBER if y>.1 else RUST,ZINC)
		rod(Vector3(0,-.695,.086*sign),Vector3(0,-.695,.136*sign),.026,SHOE,ZINC,9)
		rod(Vector3(0,-.695,.136*sign),Vector3(0,-.695,.141*sign),.012,SKIN,ZINC,6)
		box(Vector3(0,.754,.096*sign),Vector3(.04,.012,.046),Z,ZINC)
	return far_strip(coarse)

# The origin is the contact face, not the middle of a motor. Two opposite
# rubber stops meet at x=0 without two housings fighting for one surface.
func carriage():
	var x=-.123
	var middle=EAST*x
	soft(middle+UP*.042,Vector3(.206,1.452,.495),.034,Color.WHITE,JADE)
	soft(middle+UP*.779,Vector3(.236,.065,.547),.032,COAL,ZINC)
	soft(middle+UP*.808,Vector3(.205,.019,.502),.03,Z,ZINC)
	soft(middle-UP*.634,Vector3(.231,.104,.53),.025,Color.WHITE,IRON)
	for y in [-.525,-.405,.648]:
		soft(middle+UP*y,Vector3(.234,.066,.518),.025,BELT,PAINT)
		soft(middle+UP*(y-.035),Vector3(.229,.012,.512),.024,COAL,ZINC)
	for s in [-1.,1.]:
		var normal=OUT*s
		var plane=Basis(EAST,s*PI*.5)
		var side=middle+normal*.248
		var axle=side-UP*.699
		var vent=side+UP*.416
		rod(axle-normal*.048,axle+normal*.038,.097,SKIN,RUBBER,20)
		rod(axle+normal*.038,axle+normal*.047,.055,Z,ZINC,16)
		rod(axle+normal*.047,axle+normal*.061,.026,COAL,ZINC,6)
		casting(vent,Vector3(.173,.317,.036),.018,IRON)
		casting(vent+normal*.018,Vector3(.146,.275,.008),.014,ZINC,COAL)
		for j in 6:
			var flap=vent+normal*.031+UP*(.107-j*.04)
			box(flap,Vector3(.133,.026,.021),SKIN,ZINC,Basis(EAST,s*.72))
		casting(side-UP*.059,Vector3(.175,.423,.024),.022,ZINC,SHADE)
		casting(side-UP*.059+normal*.012,Vector3(.156,.397,.011),.018,IRON)
		for i in 4:
			var base=side+normal*.02+UP*(-.059+(1 if i<2 else -1)*.171)
			stud(base+EAST*(.061 if i%2==0 else -.061),.69,plane)
		for i in 3:
			var y=-.136+i*.075
			for k in [-1,1]:
				box(side+normal*.019+Vector3(.029*k,y,0),Vector3(.071,.031,.004),BELT,PAINT,Basis(OUT,-k*.59))
	for z in [-.19,.19]:
		# Overlapping brush lip; a sliver of light remains along the seam.
		box(Vector3(-.019,.036,z),Vector3(.025,1.235,.05),SHADE,ZINC)
		for y in [-.35,.426]:
			box(Vector3(-.006,y,z),Vector3(.011,.258,.058),Color.WHITE,RUBBER)

func crossbar() -> ArrayMesh:
	box(Vector3(0,0,.011),Vector3(.045,1.,.021),Z,ZINC)
	var coarse=sections[ZINC].commit_to_arrays()[Mesh.ARRAY_INDEX].size()
	box(Vector3(0,0,.022),Vector3(.018,.909,.003),Color("9ba7a8"),ZINC)
	for end in [-.5,.5]:
		var tip=UP*end
		rod(tip-OUT*.002,tip+OUT*.054,.024,GREY,ZINC,8)
		rod(tip+OUT*.054,tip+OUT*.06,.016,AMBER,ZINC,6)
	rod(OUT*.023,OUT*.035,.032,MOSS,ZINC,10)
	rod(OUT*.035,OUT*.044,.021,AMBER,ZINC,8)
	return far_strip(coarse)

func far_strip(index_count: int) -> ArrayMesh:
	var arrays=sections[ZINC].commit_to_arrays()
	var mesh=ArrayMesh.new()
	var reduced=arrays[Mesh.ARRAY_INDEX].slice(0,index_count)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{.021:reduced})
	var patina=surface(ZINC)
	patina.albedo_color=Color(1.26,1.27,1.24)
	patina.uv1_scale=Vector3.ONE*1.91
	patina.roughness=.45; patina.metallic=.42
	mesh.surface_set_material(0,patina)
	return mesh

# Ribbed handgrips have a soft rolled lip and a pressed yellow ferrule.
func grip(at: Vector3,plane: Basis,r: float,half: float,n: int):
	var profile=[Vector2(0,-half),Vector2(r*.81,-half),Vector2(r,-half+.004)]
	for i in range(1,n):
		var x=lerpf(-half+.006,half-.006,float(i)/n)
		profile.append_array([Vector2(r,x-.0013),Vector2(r*.93,x),Vector2(r,x+.0013)])
	profile.append_array([Vector2(r,half-.004),Vector2(r*.86,half),Vector2(0,half)])
	turn(at,profile,Color("f3f0d6"),RUBBER,14,plane)
	for side in [-1,1]:
		var end=at+plane.y*half*side
		rod(end-plane.y*.003,end+plane.y*.003,r*1.06,Color.WHITE,ORANGE,16)

func housing():
	casting(Vector3(0,-.459,-.254),Vector3(.286,.948,.27),.019,IRON)
	soft(Vector3(0,-.892,-.26),Vector3(.49,.092,.387),.039,Color.WHITE,IRON)
	soft(Vector3(0,-.837,-.26),Vector3(.409,.045,.33),.031,Color.WHITE,JADE)
	for sign in [-1,1]:
		for z in [-.4,-.139]:
			stud(Vector3(sign*.178,-.814,z),1.16,Basis.IDENTITY)
		for x in [-.19,.19]:
			stud(Vector3(x,.044+sign*.26,-.078),1.12)
	for y in [-.732,-.326]:
		casting(Vector3(0,y,-.109),Vector3(.273,.053,.024),.008,ZINC,SHADE)
		for x in [-.105,.105]: stud(Vector3(x,y,-.094),.79)
	for j in 7:
		casting(Vector3(0,-.431-.036*j,-.115),Vector3(.186,.017,.021),.006,RUBBER)
	casting(Vector3(0,.04,-.24),Vector3(.475,.635,.271),.039,JADE)
	casting(Vector3(0,.037,-.106),Vector3(.459,.617,.027),.036,RUBBER)
	casting(Vector3(0,.037,-.094),Vector3(.447,.598,.025),.03,JADE)
	casting(Vector3(0,.286,-.078),Vector3(.323,.087,.021),.012,COPPER)
	casting(Vector3(0,.286,-.066),Vector3(.293,.072,.007),.008,PAINT,Color("e1d7b1"))
	# Rotating shaft nested in three enamel flanges.
	turn(Vector3.ZERO,[Vector2(0,-.095),Vector2(.154,-.084),Vector2(.161,-.078),
		Vector2(.161,-.061),Vector2(.127,-.058),Vector2(.106,-.031),Vector2(.102,-.018),Vector2(0,-.018)],LIGHT,IRON,36,FACE)
	rod(OUT*(-.02),OUT*.002,.082,Color.WHITE,COPPER,28)
	for i in 8:
		var angle=TAU*i/8.
		stud(Vector3(.143*sin(angle),.143*cos(angle),-.061),.76)
	# Fixed left hand outside the wheel sweep.
	for x in [-.412,-.255]:
		casting(Vector3(x,.047,-.119),Vector3(.042,.122,.052),.015,IRON)
		rod(Vector3(x,.048,-.128),Vector3(x,.048,.092),.021,SHADE,ZINC,12)
		stud(Vector3(x,.048,.113))
	casting(Vector3(-.312,.049,-.13),Vector3(.234,.086,.082),.012,JADE)
	rod(Vector3(-.414,.048,.092),Vector3(-.247,.048,.092),.02,Color.WHITE,COPPER,16)
	grip(Vector3(-.334,.048,.092),AXLE,.023,.065,9)
	soft(Vector3(0,.386,-.236),Vector3(.186,.064,.182),.03,LIGHT,IRON)
	for sign in [-1,1]:
		# Airway ribs, rubber grommets and two line loops on the service side.
		var x=sign*.239
		for i in 6: box(Vector3(x,.032+.032*i,-.229),Vector3(.01,.017,.17),Color.WHITE,RUBBER)
		rod(Vector3(x,-.196,-.23),Vector3(sign*.262,-.196,-.23),.032,Color.WHITE,ZINC)
		sweep([Vector3(sign*.261,-.196,-.23),Vector3(sign*.271,-.264,-.245),
			Vector3(sign*.263,-.315,-.236),Vector3(sign*.239,-.377,-.211),Vector3(sign*.186,-.413,-.203),
			Vector3(sign*.142,-.398,-.226)],.016,Color.WHITE,RUBBER,10)

func crank():
	var ring=[]
	for i in 13:
		var pos=Vector2.from_angle(TAU*i/12.)
		ring.append(Vector2(.213+pos.x*.023,pos.y*.02))
	turn(Vector3.ZERO,ring,LIGHT,ORANGE,48,FACE)
	turn(Vector3.ZERO,[Vector2(.236,-.002),Vector2(.2365,.004)],SKIN,COPPER,48,FACE)
	for i in 3:
		pose.basis=Basis(OUT,i*TAU/3.)
		casting(Vector3(0,.123,0),Vector3(.037,.167,.034),.01,JADE)
		casting(Vector3(0,.118,.017),Vector3(.015,.109,.006),.004,ZINC,SHADE)
		rod(Vector3(0,.207,-.023),Vector3(0,.207,.023),.031,Color.WHITE,COPPER,20)
		stud(Vector3(0,.207,.023))
	pose=Transform3D.IDENTITY
	rod(OUT*(-.009),OUT*.026,.067,Color.WHITE,JADE,24)
	rod(OUT*.025,OUT*.038,.049,Color.WHITE,ZINC,20)
	rod(OUT*.038,OUT*.052,.031,Color.WHITE,COPPER,6)
	stud(OUT*.052,1.2)
	rod(Vector3(0,.212,.023),Vector3(0,.212,.148),.019,Color.WHITE,ZINC,12)
	grip(Vector3(0,.212,.092),FACE,.026,.058,11)
	stud(Vector3(0,.212,.151))

func deputy():
	soft(Vector3(.12,.515,.583),Vector3(.097,1.03,.105),.012,Color.WHITE,IRON)
	soft(Vector3(.12,.054,.583),Vector3(.234,.106,.23),.019,Color.WHITE,JADE)
	for x in [.039,.201]:
		for z in [.502,.664]: stud(Vector3(x,.114,z),1.,Basis.IDENTITY)
	for y in [.21,.873]:
		soft(Vector3(.12,y,.583),Vector3(.113,.059,.128),.014,Color.WHITE,COPPER)
	for x in [.065,.174]:
		box(Vector3(x,.545,.532),Vector3(.011,.585,.019),SHADE,ZINC)
	casting(Vector3(0,1.045,.583),Vector3(.476,.12,.085),.015,JADE)
	for sign in [-1,1]:
		var x=sign*.222
		casting(Vector3(x,1.045,.481),Vector3(.047,.065,.223),.018,ZINC,SHADE)
		for y in [1.,1.086]: stud(Vector3(sign*.163,y,.626),.81)
		grip(Vector3(sign*.137,1.045,.395),AXLE,.028,.065,10)
		rod(Vector3(x,1.045,.395),Vector3(x+sign*.039,1.045,.395),.019,SKIN,COPPER,6)
	rod(Vector3(-.245,1.045,.395),Vector3(.245,1.045,.395),.024,LIGHT,ORANGE,16)

func latch_tower():
	casting(Vector3(0,-.31,-.214),Vector3(.147,1.265,.216),.017,IRON)
	soft(Vector3(0,-.899,-.214),Vector3(.239,.084,.296),.026,Color.WHITE,JADE)
	for y in [-.462,-.789]:
		casting(Vector3(0,y,-.214),Vector3(.165,.054,.24),.009,ZINC,SHADE)
		for x in [-.054,.054]: stud(Vector3(x,y,-.094),.85)
	casting(Vector3(0,.012,-.125),Vector3(.24,.665,.099),.033,JADE)
	casting(Vector3(0,-.045,-.073),Vector3(.123,.465,.026),.022,IRON)
	casting(Vector3(0,-.041,-.063),Vector3(.082,.431,.024),.019,RUBBER)
	for y in [-.235,.183]:
		casting(Vector3(0,y,-.041),Vector3(.208,.042,.074),.014,ZINC,SKIN)
		for x in [-.072,.072]: stud(Vector3(x,y,-.002),.92)
	for sign in [-1.,1.]:
		for i in 6:
			box(Vector3(.089*sign,.079-i*.047,-.074),Vector3(.024,.014,.01),BELT,PAINT,Basis(OUT,sign*.56))
	casting(Vector3(0,.275,-.07),Vector3(.215,.092,.031),.017,COPPER)
	casting(Vector3(0,.275,-.053),Vector3(.199,.078,.014),.016,IRON)
	for x in [-.083,.083]: stud(Vector3(x,.275,-.046),.68)

func slide():
	casting(Vector3(0,-.076,-.033),Vector3(.044,.545,.033),.01,ZINC)
	casting(Vector3(0,.001,.003),Vector3(.123,.096,.081),.023,ORANGE)
	rod(OUT*.039,OUT*.064,.032,Color.WHITE,COPPER,12)
	rod(Vector3(-.151,0,.065),Vector3(.151,0,.065),.022,ORCHE,PAINT,12)
	for sign in [-1,1]:
		grip(Vector3(.085*sign,0,.065),AXLE,.026,.056,9)
		rod(Vector3(.143*sign,0,.065),Vector3(.159*sign,0,.065),.032,SHADE,ZINC,14)

# Separate lens surface: emission is driven by the original alarm envelope.
func beacon():
	var base=Vector3.ZERO
	turn(base,[Vector2(.034,-.066),Vector2(.055,-.066),Vector2(.062,-.045),
		Vector2(.062,.018),Vector2(.059,.041),Vector2(.049,.057),Vector2(.022,.068),Vector2(0,.07)],LIGHT,GLAZE,24)
	for j in 5:
		var y=-.052+.018*j
		turn(base,[Vector2(.062,y),Vector2(.064,y+.003),Vector2(.062,y+.005)],Color("c19b86"),GLAZE,24)

func cage():
	turn(Vector3.ZERO,[Vector2(0,-.091),Vector2(.075,-.091),Vector2(.079,-.082),Vector2(.079,-.059),
		Vector2(.064,-.053),Vector2(.047,-.059),Vector2(0,-.059)],Color.WHITE,IRON,24)
	for y in [-.052,.022]:
		turn(Vector3.ZERO,[Vector2(.066,y),Vector2(.071,y+.001),Vector2(.071,y+.007),Vector2(.066,y+.008)],SHADE,ZINC,24)
	for j in 5:
		var angle=TAU*j/5.
		var d=Vector3(sin(angle),0,cos(angle))
		sweep([d*.068-UP*.065,d*.069+UP*.034,d*.055+UP*.063,d*.02+UP*.076],.0045,LIGHT,ZINC,8)
	rod(UP*.072,UP*.08,.028,LIGHT,COPPER,18)
