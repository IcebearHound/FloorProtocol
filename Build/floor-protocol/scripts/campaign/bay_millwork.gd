extends "res://scripts/campaign/casting_surface.gd"
## B01 observation bay. Share the finish batches across the entire assembly;
## the loose end of the privacy screen hangs on its own fixed top edge.
const MINT=Color("93bbb0")
const BONE=Color("eee7cd")
const DYE=Color("72aa99")
const BLUE=Color("254586")
const TRIM=Color("614339")
const HEIGHT=1.022
const CUP=Vector3(-.173,HEIGHT,-.072)
const PHOTO=Vector3(.039,HEIGHT+.179,.012)
const TILT=Basis(Vector3.UP,-2.32)*Basis(Vector3.RIGHT,-.278)
const PRINT_SIZE=Vector2(.404,.303)
const TRACK=2.365
const DROP=2.253

func locker():
	# Caster forks and return lips on the battered enamel drug trolley.
	for x in [-.208,.208]:
		for z in [-.137,.137]:
			var p=Vector3(x,.047,z)
			rod(p-Vector3.RIGHT*.014,p+Vector3.RIGHT*.014,.046,INK,GLAZE,16)
			rod(p-Vector3.RIGHT*.018,p+Vector3.RIGHT*.018,.026,LIGHT,ZINC,16)
			rod(p+Vector3.RIGHT*.017,p+Vector3(.017,.084,0),.011,SHADE,ZINC)
	soft(Vector3(0,.523,0),Vector3(.492,.819,.37),.034,MINT,IRON)
	soft(Vector3(0,.14,0),Vector3(.512,.055,.392),.024,LIGHT,ZINC)
	soft(Vector3(0,.973,0),Vector3(.548,.098,.421),.032,LIGHT,IRON)
	soft(Vector3(0,.935,0),Vector3(.549,.018,.422),.032,MINT,ZINC)
	casting(Vector3(0,.547,.184),Vector3(.454,.734,.009),.023,GLAZE,INK)
	for row in [Vector2(.447,.518),Vector2(.81,.19)]:
		casting(Vector3(0,row.x,.193),Vector3(.44,row.y,.024),.018,IRON,LIGHT)
		var h=Vector3(0,row.x+row.y*.5-.079,.204)
		sweep([h+Vector3(-.093,0,0),h+Vector3(-.09,0,.024),h+Vector3(-.08,0,.04),h+Vector3(.08,0,.04),h+Vector3(.09,0,.024),h+Vector3(.093,0,0)],.009,SHADE,ZINC)
	for j in 4: casting(Vector3(0,.265+.021*j,.205),Vector3(.26,.008,.002),.004,GLAZE,INK)
	for x in [-.271,.271]:
		for j in 2:
			rod(Vector3(x,.973,-.158+j*.3),Vector3(x,1.06,-.158+j*.3),.006,LIGHT,ZINC)
		rod(Vector3(x,1.061,-.158),Vector3(x,1.061,.142),.007,LIGHT,ZINC)

func keepsakes():
	# He brought his own blue cup. A second dry ring next to it, not a
	# second cup. The rolled rim and white enamel continue into the bowl.
	turn(CUP,[Vector2(0,0),Vector2(.044,0),Vector2(.049,.005),Vector2(.05,.011),Vector2(.052,.118)],BLUE,GLAZE,36)
	turn(CUP,[Vector2(.052,.114),Vector2(.055,.116),Vector2(.055,.12),Vector2(.053,.122),Vector2(.049,.12)],INK,GLAZE,36)
	turn(CUP,[Vector2(.049,.12),Vector2(.047,.017),Vector2(.043,.011),Vector2(0,.011)],BONE,GLAZE,36)
	var grip=PackedVector3Array()
	for i in 17:
		var t=PI*i/16.
		grip.append(CUP+Vector3(-.046-.038*sin(t),.064+.036*cos(t),.016*sin(t)))
	sweep(grip,.006,BLUE,GLAZE)
	for i in [.5,1.04,1.17,2.57,3.18]:
		var v=Vector3(cos(i),0,sin(i))
		rod(CUP+v*.048+Vector3.UP*.009,CUP+v*.0505+Vector3.UP*.009,.003+sin(i*3)*.001,SHADE,ZINC)
	var ring=Vector3(-.052,HEIGHT+.0015,-.125)
	turn(ring,[Vector2(.05,0),Vector2(.048,.0005),Vector2(.046,0)],Color("b39571"),GLAZE,32)
	var home=pose
	pose=Transform3D(TILT,PHOTO)
	casting(Vector3(0,0,-.014),Vector3(.454,.358,.021),.01,WOOD,TRIM)
	casting(Vector3(0,0,-.003),Vector3(.433,.337,.005),.004,GLAZE,BONE)
	for side in [-1,1]:
		box(Vector3(.22*side,0,-.001),Vector3(.014,.359,.021),TRIM,WOOD)
		box(Vector3(0,.173*side,-.001),Vector3(.431,.013,.021),TRIM,WOOD)
	# Hinged strut reaches the top behind the tilted frame.
	var toe=TILT.inverse()*Vector3(.085,-.178,.087)
	rod(Vector3(0,.016,-.018),toe,.008,TRIM,WOOD)
	pose=home

func call_strip():
	# The parked call bulb hangs below the rail on its own slack lead.
	casting(Vector3.ZERO,Vector3(2.81,.262,.053),.026,IRON,LIGHT)
	for sign_y in [-1,1]:
		rod(Vector3(-1.39,.118*sign_y,.026),Vector3(1.39,.118*sign_y,.026),.009,SHADE,ZINC)
	for x in [-1.35,1.35]:
		stud(Vector3(x,.082,.026)); stud(Vector3(x,-.082,.026))
	casting(Vector3(.96,0,.032),Vector3(.378,.243,.035),.024,GLAZE,Color("1e5651"))
	casting(Vector3(.53,0,.028),Vector3(.351,.225,.035),.02,ZINC)
	for i in 7:
		casting(Vector3(.557,-.07+.023*i,.047),Vector3(.156,.009,.005),.004,GLAZE,INK)
	for y in [-.05,.05]:
		rod(Vector3(.424,y,.043),Vector3(.424,y,.052),.029,INK,GLAZE,20)
		rod(Vector3(.424,y,.052),Vector3(.424,y,.059),.021,Color("bf5634") if y<0 else MINT,GLAZE,20)
	for x in [-.007,.171]:
		var at=Vector3(x,0,.029)
		turn(at,[Vector2(.07,.0),Vector2(.07,.013),Vector2(.062,.022),Vector2(.043,.022),Vector2(.042,.018),Vector2(0,.018)],SHADE,ZINC,20,FACE)
		rod(at+Vector3.BACK*.018,at+Vector3.BACK*.026,.036,MINT if x>0 else BONE,GLAZE,18)
		rod(at+Vector3.BACK*.026,at+Vector3.BACK*.027,.016,INK,GLAZE,14)
	sweep([Vector3(.7,-.069,.048),Vector3(.7,-.091,.092),Vector3(.702,-.144,.102),Vector3(.735,-.303,.109),Vector3(.79,-.393,.115),Vector3(.855,-.419,.111),Vector3(.949,-.43,.093),Vector3(1.041,-.424,.088),Vector3(1.125,-.389,.101),Vector3(1.163,-.254,.099)],.006,IVORY,GLAZE)
	casting(Vector3(1.166,-.237,.042),Vector3(.106,.156,.061),.032,ZINC)
	casting(Vector3(1.166,-.227,.079),Vector3(.074,.151,.048),.035,IRON,LIGHT)
	rod(Vector3(1.166,-.195,.103),Vector3(1.166,-.195,.112),.026,Color("c34834"),GLAZE,18)
	soft(Vector3(0,.43,.064),Vector3(2.07,.077,.205),.022,LIGHT,IRON)
	soft(Vector3(0,.396,.067),Vector3(2.04,.032,.212),.018,SHADE,ZINC)

func drip():
	# A clamp on the side rail rather than another obstacle in the aisle.
	rod(Vector3(0,.812,-.193),Vector3(0,.812,0),.027,INK,ZINC)
	rod(Vector3(0,.772,0),Vector3(0,1.542,0),.017,LIGHT,ZINC)
	rod(Vector3(0,1.54,0),Vector3(0,2.055,0),.011,LIGHT,ZINC)
	rod(Vector3(0,1.51,0),Vector3(0,1.586,0),.024,INK,GLAZE)
	sweep([Vector3(-.237,2.066,0),Vector3(-.226,2.039,0),Vector3(-.207,2.033,0),Vector3(-.18,2.059,0),Vector3(.144,2.059,0),Vector3(.162,2.036,0),Vector3(.185,2.033,0),Vector3(.201,2.065,0)],.006,LIGHT,ZINC)
	var bag=Vector3(-.211,1.854,0)
	sweep([bag+Vector3(-.041,.131,0),bag+Vector3(0,.185,0),bag+Vector3(.041,.131,0)],.005,BONE,GLAZE)
	casting(bag,Vector3(.154,.273,.011),.025,GLAZE,Color("bacdc9"))
	soft(bag,Vector3(.143,.239,.077),.035,Color("d7e4dd"),GLAZE,FACE,.033)
	casting(bag+Vector3(.007,.013,.04),Vector3(.113,.118,.005),.008,GLAZE,BONE)
	for i in 5:
		box(bag+Vector3(0,.048-.017*i,.044),Vector3(.087 if i==0 else .054,.009 if i==0 else .003,.002),MINT if i==0 else INK,GLAZE)
	rod(bag-Vector3.UP*.115,bag-Vector3.UP*.197,.014,IVORY,GLAZE,14)
	rod(bag-Vector3.UP*.148,bag-Vector3.UP*.167,.018,BLUE,GLAZE,14)
	sweep([Vector3(-.211,1.658,0),Vector3(-.213,1.513,.018),Vector3(-.211,1.269,.031),Vector3(-.203,.949,.023),Vector3(-.185,.758,.031),Vector3(-.159,.675,.027),Vector3(-.107,.634,.027),Vector3(-.058,.659,.031),Vector3(-.019,.762,.018),Vector3(0,1.14,.003)],.0045,BONE,GLAZE)

func track():
	var a=Vector3(-1.115,TRACK,-.708)
	var b=Vector3(1.18,TRACK,-.708)
	var end=Vector3(1.18,TRACK,.715)
	var start=Vector3(-1.115,TRACK,.715)
	sweep([a,b-Vector3.RIGHT*.099,b+Vector3(-.022,0,.022),b+Vector3.BACK*.099,end-Vector3.BACK*.099,end-Vector3(.022,0,.022),end-Vector3.RIGHT*.099,start],.016,LIGHT,ZINC)
	for at in [a,b-Vector3.RIGHT*.099,end-Vector3.RIGHT*.099,start]:
		rod(at,at+Vector3.UP*.131,.013,SHADE,ZINC)
		rod(at+Vector3.UP*.113,at+Vector3.UP*.136,.038,LIGHT,IRON)
	# A small projecting oval-ended number beside the running track.
	rod(Vector3(.919,TRACK,.715),Vector3(.919,TRACK,.994),.011,SHADE,ZINC)
	rod(Vector3(.919,TRACK,.981),Vector3(.919,TRACK-.154,.981),.011,SHADE,ZINC)

func pleats(span: float,folds: int):
	# Gather each panel between real runners. A tightly bunched hem has
	# deeper folds at the floor; its selvedges drift apart under gravity.
	var across=folds*8
	var bands=[0.,.022,.028,.093,.10,.112,.125,.25,.5,.76,.94,.946,.987,1.]
	use(CLOTH)
	for i in across+1:
		var u=float(i)/across
		var phase=TAU*i/8.
		var x=(u-.5)*span
		for j in bands.size():
			var t: float=bands[j]
			var wave=phase+t*.32*sin(u*5.9)
			var gather=.039+.013*t+.005*sin(phase*.153)
			var fold=cos(wave)
			var p=Vector3(x+t*.022*sin(7.*u),-t*2.045+.015*t*sin(u*16.)-.007*(1.-fold),gather*fold+.018*t*sin(8.*u))
			var normal=Vector3(gather*TAU*folds*sin(wave),0,span).normalized()
			var edge=j in [0,1,6,11,12,13] or i in [0,across]
			var c=BONE if j in [3,4] else Color("427c73") if edge else DYE
			point(p,normal,c.darkened(.11*(1.-fold)))
			if i>0 and j>0:
				var k=count-bands.size()-2
				tri(k,k+bands.size(),k+1); tri(k+1,k+bands.size(),k+bands.size()+1)
	for i in folds+1:
		var hook=Vector3((float(i)/folds-.5)*span,0,.039+.005*sin(TAU*i*.153))
		rod(hook-Vector3.UP*.026,Vector3(hook.x,TRACK-DROP,0),.004,LIGHT,ZINC,6)
		rod(hook-Vector3.UP*.017,hook+Vector3(.0,-.017,.014),.011,SHADE,ZINC,8)
