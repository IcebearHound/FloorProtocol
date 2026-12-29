extends "res://scripts/campaign/night_forge.gd"
## Six different silhouettes. Build a pivot once, reuse its mesh for
## neighbours. Faces look down +Z; all dimensions in metres.
func face(at: Vector3,veil: bool):
	var flesh=Color("ede1c3") if veil else Color("bbceb6")
	orb(at,Vector3(.137,.181,.123),flesh,WAX,20)
	var front=at+Vector3.BACK*.116
	for s in [-1,1]:
		orb(front+Vector3(.058*s,.027,-.004),Vector3(.05,.029,.014),SOOT,RUBBER)
		orb(front+Vector3(.05*s,.027,.008),Vector3(.011,.01,.006),LEMON if veil else BRIGHT,LIT,8)
		for j in 3:
			var tip=front+Vector3((.042+.009*j)*s,.01,.002)
			sweep([tip,tip+Vector3(.009*s,-.035,-.004),tip+Vector3(-.004*s,-.10+j*.012,-.015)],.004,LIVER)
		rod(at+Vector3(.12*s,-.012,0),at+Vector3(.138*s,-.209,-.006),.008,HONEY,COPPER)
		orb(at+Vector3(.138*s,-.209,-.006),Vector3(.013,.037,.013),RED,LACQUER,8)
	orb(front+Vector3(0,-.016,.005),Vector3(.02,.043,.021),flesh,WAX)
	orb(front+Vector3(0,-.089,-.014),Vector3(.035,.061,.023),LIVER,PAINT)
	orb(front+Vector3(0,-.096,0),Vector3(.025,.053,.013),SOOT,RUBBER)
	for n in 5: box(front+Vector3((n-2)*.008,-.058,.016),Vector3(.006,.011,.012),IVORY)

func hand(at: Vector3,signum: float,length: float):
	var skin=Color("acb3a7")
	orb(at,Vector3(.107,.152,.057),skin,WAX)
	for n in 5:
		var x=(n-1.85)*signum
		var h=length*[.78,.96,1.,.85,.46][n]
		var a=at+Vector3(x*.039,-.069,0)
		var b=a+Vector3(x*.048,-h*.43,.061)
		var tip=b+Vector3(-x*.017,-h*.48,.088)
		sweep([a,b,tip],.017,skin,WAX)
		sweep([tip,tip+Vector3(.011,-h*.16,.082),tip+Vector3(.017,-h*.14,.115)],.012,LIVER,RUBBER)
		rod(at+Vector3(x*.011,.117,.034),a+Vector3.BACK*.04,.007,PEARL,WAX,6)
	orb(at+Vector3(0,0,.055),Vector3(.042,.022,.013),LIVER,PAINT)
	orb(at+Vector3(0,0,.068),Vector3(.012,.016,.007),HONEY,LIT,8)

func hook():
	# Ceiling root. A subway strap ongoing into a wrist the wrong way up.
	ring(Vector3(0,-.19,0),.155,.028,STEEL,ZINC,FACE)
	rod(Vector3(0,-.22,0),Vector3(0,-.57,0),.078,COAL,CLOTH)
	turn(Vector3.ZERO,[Vector2(.098,-.78),Vector2(.12,-.56),Vector2(.078,-.35),Vector2(.032,-.23)],NIGHT,CLOTH,14)
	var elbow=Vector3(0,-.73,0)
	sweep([elbow,Vector3(.065,-.96,.02),Vector3(-.01,-1.32,0)],.061,Color("afbdac"),WAX,14)
	for n in 5: ring(elbow+Vector3(0,n*.051,0),.115,.015,RUST,COPPER)
	for n in 3: ring(Vector3(0,-1.19+n*.031,0),.071,.012,LIVER,PAINT)
	hand(Vector3(-.01,-1.41,0),1.,.59)
	# The passenger's head grows out of the elbow seam.
	face(Vector3(.09,-.71,.152),false)
	for n in 9:
		var a=Vector3((n-4)*.026+.09,-.655,.106)
		sweep([a,a+Vector3(.01,-.22,0),a+Vector3(.035,-.62+.095*cos(n),.029)],.022,SOOT,RUBBER)

func lantern():
	rod(Vector3.UP*.31,Vector3.UP*.86,.016,LIVER,CLOTH)
	orb(Vector3.ZERO,Vector3(.245,.32,.245),Color("fa371b"),LIT,16)
	for n in 12:
		var spoke=Vector3.RIGHT.rotated(Vector3.UP,TAU*n/12.)
		sweep([spoke*.122+Vector3.UP*.283,spoke*.224+Vector3.UP*.156,spoke*.25,spoke*.224-Vector3.UP*.156,spoke*.122-Vector3.UP*.283],.011,LIVER,CLOTH)
	for s in [-1,1]:
		rod(Vector3(0,.25*s,0),Vector3(0,.313*s,0),.145,HONEY,COPPER,16)
		ring(Vector3(0,.266*s,0),.149,.011,LEMON,LIT)
	turn(Vector3.DOWN*.356,[Vector2(.064,-.271),Vector2(.019,-.034),Vector2(.027,.07)],RED,CLOTH,12)

func wedding_gown():
	turn(Vector3.ZERO,[Vector2(0,.05),Vector2(.5,.05),Vector2(.405,.39),Vector2(.196,1.08),Vector2(.31,1.51),Vector2(.117,1.67)],RED,CLOTH,24)
	for i in 19:
		var d=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/19.)
		sweep([d*.491+Vector3.UP*(.049+.04*sin(i)),d*.391+Vector3.UP*.39,d*.197+Vector3.UP*1.08,d*.295+Vector3.UP*1.51],.016,RED.darkened(.31),CLOTH)
	for y in [.122,.19,1.048,1.114]:
		ring(Vector3.UP*y,.522-y*.269 if y<1. else .212,.021,LEMON,COPPER)
	for s in [-1,1]:
		var a=Vector3(s*.203,1.47,0)
		var b=a+Vector3(s*.284,-.528,.081)
		var w=b+Vector3(s*.141,-.279,.386)
		sweep([a,b,w],.107,RED,CLOTH)
		sweep([w,w+Vector3(0,-.117,.03)],.08,LEMON,LACQUER)
		hand(w+Vector3(0,-.187,.062),s,.265)
		sweep([Vector3(0,1.16,.235),Vector3(.17*s,1.53,.259),a],.02,LEMON,COPPER)
	for j in 4: orb(Vector3(0,1.21+j*.078,.248+j*.018),Vector3.ONE*.027,SOOT,ZINC,8)
	face(Vector3(0,1.748,.068),true)
	for i in 20:
		var d=Vector3.RIGHT.rotated(Vector3.UP,PI*i/19.)
		sweep([Vector3(0,1.91,.03),d*.172+Vector3.UP*1.794,d*.204+Vector3.UP*1.466,d*.323+Vector3.UP*(.67+.294*sin(i*4.54))],.028,SOOT,RUBBER)

func orderly():
	# A ward trolley running backwards. The chart has grown over the
	# patient's face; a second set of limbs operates the steel handles.
	var gown=Color("b6c4ae")
	for s in [-1,1]:
		for t in [-1,1]:
			var at=Vector3(.427*s,.161,.308*t)
			rod(at+Vector3.LEFT*.062,at+Vector3.RIGHT*.062,.152,SOOT,RUBBER,16)
			rod(at,at+Vector3.UP*.673,.037,STEEL,ZINC)
			orb(at+Vector3.UP*.211,Vector3(.075,.041,.073),COAL,IRON,8)
		sweep([Vector3(s*.392,.582,-.271),Vector3(s*.481,1.194,-.572),Vector3(s*.487,1.382,.163),Vector3(s*.377,.741,.321)],.035,STEEL,ZINC)
		var post=Vector3(.604*s,1.79,-.206)
		rod(post-Vector3.UP*1.294,post+Vector3.UP*(.44+.117*s),.021,STEEL,ZINC)
		box(post+Vector3.UP*(.44+.117*s),Vector3(.42,.021,.026),STEEL,ZINC)
		for n in [-1,1]:
			var bag=post+Vector3(.116*n,.235+.117*s,.022)
			soft(bag,Vector3(.177,.32,.116),.044,LIVER if n==1 else Color("967b6c"),LACQUER)
			box(bag+Vector3.BACK*.061,Vector3(.142,.109,.013),PEARL)
			for l in 4: box(bag+Vector3(0,l*.017-.023,.07),Vector3(.086,.008,.006),COAL)
			sweep([bag+Vector3.DOWN*.16,bag+Vector3(.076*n,-.641,.098),Vector3(s*.764,1.036,.126),Vector3(s*.193,1.479,.24)],.011,RUST if n==1 else COAL)
		for n in 2:
			var joint=Vector3(s*.26,1.412-.198*n,.091)
			var elbow=joint+Vector3(s*(.19+.137*n),.09-.207*n,.115)
			var cuff=elbow+Vector3(s*(.02-.19*n),-.079,.373)
			sweep([joint,elbow,cuff],.082,gown,CLOTH,10)
			hand(cuff+Vector3(0,-.079,.04),s,.227)
	soft(Vector3(0,.481,0),Vector3(1.11,.148,.893),.058,MINT,IRON)
	soft(Vector3(0,.642,.031),Vector3(1.,.207,.856),.079,gown,CLOTH,Basis.IDENTITY,.043)
	turn(Vector3.ZERO,[Vector2(.417,.686),Vector2(.246,1.079),Vector2(.339,1.39),Vector2(.133,1.622)],gown,CLOTH,18)
	for y in [1.07,1.28,1.48]:
		ring(Vector3.UP*y,.339 if y>1.15 else .283,.036,LIVER,CLOTH)
		box(Vector3(.077,y,.357),Vector3(.089,.074,.038),STEEL,ZINC)
	var head=Vector3(0,1.782,.011)
	orb(head,Vector3(.186,.263,.17),SOOT,RUBBER)
	for i in 9:
		var scar=head+Vector3(0.,.18-.042*i,.164)
		box(scar,Vector3(.36,.049,.029),gown.darkened(.036*(i%4)),CLOTH,Basis(Vector3.BACK,.107*sin(i*3.921)))
		if i==4: continue
		for k in 5:
			box(scar+Vector3((k-2)*.049,.008,.019),Vector3(.033,.007,.009),LIVER if k==1 else COAL)
	var aperture=head+Vector3.BACK*.187
	orb(aperture,Vector3(.147,.051,.04),SOOT,RUBBER)
	for i in 6: orb(aperture+Vector3((i-2.5)*.039,.004,.036),Vector3(.011,.021,.012),COLD,LIT,8)
	soft(head+Vector3(0,.22,.06),Vector3(.48,.172,.276),.041,PEARL,CLOTH)
	for size in [Vector3(.114,.032,.019),Vector3(.033,.127,.02)]: box(head+Vector3(0,.219,.203),size,RUST)

func veil():
	# A bell with a pleated cloth fringe, raised off the face on the chime.
	turn(Vector3.ZERO,[Vector2(0,-.375),Vector2(.364,-.375),Vector2(.21,.109),Vector2(.14,.197),Vector2(0,.241)],RED,CLOTH,28)
	for i in 28:
		var d=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/28.)
		sweep([d*.155+Vector3.UP*.182,d*.354-Vector3.UP*.372,d*.36-Vector3.UP*(.437+.054*cos(i*3.))],.015,RUST if i%2 else HONEY,CLOTH)
	for y in [-.247,-.339]: ring(Vector3.UP*y,.253-y*.316,.017,LEMON,COPPER)
	orb(Vector3.UP*.24,Vector3(.093,.069,.093),LEMON,COPPER)

func lamprey():
	orb(Vector3.ZERO,Vector3(.375,.296,.455),Color("234646"),SCALES,16)
	orb(Vector3(0,-.022,.354),Vector3(.32,.26,.176),LIVER,SCALES,16)
	orb(Vector3(0,-.022,.388),Vector3(.255,.22,.178),SOOT,PAINT,16)
	for i in 27:
		var d=Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/27.)
		sweep([Vector3(0,-.022,.41)+d*.244,Vector3(0,-.022,.54)+d*.196,Vector3(0,-.022,.59)+d*(.104+.035*cos(i*1.74))],.014,PEARL,WAX,6)
	for s in [-1,1]:
		for i in 3:
			var at=Vector3(.287*s,.162,.22-.14*i)
			orb(at,Vector3.ONE*(.051-.006*i),COLD,LIT,8)
			sweep([at,at+Vector3(.041*s,.07,-.11),at+Vector3(.127*s,.134,-.58)],.013,SOOT)
		var jaw=Vector3(.27*s,-.086,.291)
		sweep([jaw,jaw+Vector3(.216*s,.027,.179),jaw+Vector3(.406*s,-.202,.284),jaw+Vector3(.525*s,-.294,.533)],.018,SOOT,SCALES)

func luggage(at: Vector3,size: Vector3,dye: Color,yaw: float=0.):
	var b=Basis(Vector3.UP,yaw)
	soft(at,size,.06,dye,CLOTH,b,.017)
	for side in [-1,1]:
		var end=at+b*Vector3(size.x*.313*side,0,0)
		soft(end,Vector3(.047,size.y+.015,size.z+.017),.02,COAL,RUBBER,b)
		box(end+b*Vector3(0,size.y*.311,size.z*.5+.011),Vector3(.072,.09,.027),PARCHMENT,COPPER,b)
		for signum in [-1,1]:
			orb(at+b*Vector3((size.x*.5-.085)*side,-size.y*.5,(size.z*.5-.059)*signum),Vector3.ONE*.049,SOOT,RUBBER,8)
	var h=at+Vector3.UP*(size.y*.5+.03)
	box(h,Vector3(.192,.07,.055),COAL,RUBBER,b)
	box(h+b*Vector3(.116,-.16,size.z*.5+.014),Vector3(.082,.18,.01),PEARL,PAINT,b*Basis(Vector3.BACK,.34))

func porter():
	for i in 4:
		var at=Vector3(.061*sin(i*4.5),.256+i*.419,-.104)
		luggage(at,Vector3(.71-.048*i,.412,.562),[NIGHT,LIVER,COAL,Color("685331")][i],sin(i*4.5)*.48)
		for side in [-1,1]:
			var arm=at+Vector3(.23*side,.022,.006)
			var knee=arm+Vector3(side*(.53-.044*i),.385,.221)
			var wrist=knee+Vector3(side*.135,-.61,.221)
			sweep([arm,knee,wrist],.053,SOOT,SCALES)
			hand(wrist,side,.32)
	face(Vector3(0,1.86,.116),true)
	turn(Vector3.UP*1.946,[Vector2(0,-.048),Vector2(.38,-.048),Vector2(.16,.012),Vector2(.153,.256),Vector2(0,.236)],COAL,CLOTH,19)
	for i in 17:
		var at=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/17.)*.27+Vector3.UP*1.895
		rod(at,at+Vector3.DOWN*.174,.004,RED)
		box(at+Vector3.DOWN*.269,Vector3(.06,.194,.012),PARCHMENT,PAINT,Basis(Vector3.BACK,.42*sin(i)))

func furnace():
	# A huge set of breathing bellows, riveted to the factory wall.
	turn(Vector3.ZERO,[Vector2(0,-1.),Vector2(.83,-.94),Vector2(1.223,-.23),Vector2(1.09,.06),Vector2(.73,.133),Vector2(0,.076)],RUST,LACQUER,32,FACE)
	ring(Vector3.BACK*.106,.88,.116,SOOT,RUBBER,FACE,32)
	ring(Vector3.BACK*.177,.78,.054,HONEY,LIT,FACE,32)
	orb(Vector3.BACK*.088,Vector3(.75,.75,.139),LIVER,SCALES,22)
	for i in 27:
		var d=Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/27.)
		rod(d*1.056+Vector3.BACK*.079,d*1.056+Vector3.BACK*.153,.065,STEEL,ZINC,6)
		var at=d*.721
		rod(at+Vector3.BACK*.14,at*.574+Vector3.BACK*(.326+.163*cos(i)),.05,PEARL,WAX,6)
	for s in [-1,1]:
		for i in 4:
			var elbow=Vector3(s*(1.7+i*.079),i*1.07-1.82,-.318)
			sweep([Vector3(.8*s,(i-1.5)*.41,-.39),elbow,elbow+Vector3(s*1.904,.41,-.141)],.147,RUST,ZINC)
			ring(elbow,.214,.025,HONEY,LIT,FACE)
		var at=Vector3(s*.527,.889,.218)
		orb(at,Vector3(.297,.237,.163),SOOT,RUBBER)
		for n in 3: orb(at+Vector3(.098*(n-1),0,.153),Vector3(.031,.086,.047),LEMON,LIT,8)

func valve():
	rod(Vector3(0,0,-.216),Vector3.BACK*.06,.068,RUST,COPPER)
	ring(Vector3.ZERO,.253,.044,LEMON,LIT,FACE,22)
	ring(Vector3.BACK*.037,.253,.02,HONEY,COPPER,FACE,20)
	for n in 6: rod(Vector3.ZERO,Vector3.RIGHT.rotated(Vector3.BACK,n*TAU/6.)*.245,.02,LEMON,LACQUER)
	rod(Vector3(.22,0,.028),Vector3(.22,0,.171),.034,SOOT,RUBBER)

func ticket():
	soft(Vector3.ZERO,Vector3(.34,.073,.558),.053,LEMON,LIT,FACE)
	for y in [.13,.089,.053,-.036,-.146]:
		box(Vector3(0,y,.043),Vector3(.241,.017,.013),SOOT)
	for x in [-.094,.085]: box(Vector3(x,-.041,.041),Vector3(.018,.225,.013),SOOT)
	ring(Vector3.UP*.232,.093,.017,HONEY,COPPER,FACE)

func detail(key: String) -> ArrayMesh:
	match key:
		"hooks": hook()
		"veil": veil()
		"bride": wedding_gown()
		"lamp": lantern()
		"flood": lamprey()
		"ward": orderly()
		"kiln": furnace()
		"claim": porter()
		"valve": valve()
		"ticket": ticket()
		"coil":
			orb(Vector3.ZERO,Vector3(.283,.251,.414),Color("364c4b"),SCALES)
			ring(Vector3.ZERO,.263,.036,SOOT,RUBBER,FACE)
			rod(Vector3.UP*.145,Vector3(0,.366,-.26),.047,COLD,LIT)
		"iris":
			orb(Vector3.ZERO,Vector3(.484,.484,.175),HONEY,LIT)
			for s in [-1,1]: orb(Vector3(.083*s,0,.178),Vector3(.046,.302,.04),SOOT,RUBBER,8)
	return bake()
