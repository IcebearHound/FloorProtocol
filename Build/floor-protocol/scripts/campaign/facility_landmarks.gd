extends "res://scripts/campaign/safe07_joinery.gd"
## Public face of the municipal night office. The existing worktop, brass
## plates, bell, tape, observation subject and their sightlines stay live.
const CELADON=Color("8cafa1")
const EBONY=Color("352928")
const TEAK=Color("844e31")
const HORN=Color("d6b677")
const FLINT=Color("284348")

func night_hall():
	# The lip of the original slab projects 100 mm past the carcase.
	# Keep the middle bay flush for the registration plate on the fascia.
	locate(Vector3(-4.,0,6.425))
	box(Vector3(0,.634,.006),Vector3(6.036,1.239,.019),OXIDE,SHEET)
	for edge in [[.068,.136,.127,EBONY],[.158,.06,.089,BRASS],[.205,.036,.071,MOSS],[1.183,.078,.083,TEAK],[1.24,.029,.148,BRASS]]:
		box(Vector3(0,edge[0],edge[2]*.5-.019),Vector3(6.078,edge[1],edge[2]),edge[3],BRUSH)
	box(Vector3(0,1.31,.105),Vector3(6.146,.031,.019),HORN,METAL)
	# Curved apron ventilators with pressed louvres and through-fasteners.
	for side in [-1.,1.]:
		var center=Vector3(side*2.069,.69,.031)
		soft(center,Vector3(1.513,.041,.852),.087,MOSS,SHEET,FACE)
		soft(center+Vector3.BACK*.021,Vector3(1.436,.013,.772),.068,OXIDE,GLAZED,FACE)
		grille(center+Vector3.BACK*.029)
		for j in [-1.,1.]:
			for i in 4:
				var x=j*(.411+i*.068)
				var h=.483-i*.073
				rod(center+Vector3(x,-h*.5,.027),center+Vector3(x,h*.5,.027),.015,HORN if i==0 else SAGE,BRUSH,8)
			for y in [-.332,.332]:
				var pin=center+Vector3(j*.652,y,.025)
				rod(pin,pin+Vector3.BACK*.019,.023,BRASS,METAL,6)
		for x in [1.141,2.944]:
			flute(side*x,.679,.043,1.019)
		# Rolled corner capping on the two supporting posts.
		flute(side*3.094,1.969,.074,1.186)
		var bracket=PackedVector3Array()
		for i in 11:
			var angle=PI*.05*i
			bracket.append(Vector3(side*(2.513+.524*cos(angle)),2.061+.524*sin(angle),.101))
		sweep(bracket,.032,BRASS,METAL)
		box(Vector3(side*3.086,2.541,.088),Vector3(.198,.093,.281),TEAK,WOOD)
	# Recessed return slot under the central brass registration badge.
	soft(Vector3(0,.454,.038),Vector3(1.432,.043,.253),.055,TEAK,WOOD,FACE)
	soft(Vector3(0,.459,.064),Vector3(1.348,.022,.192),.034,BRASS,BRUSH,FACE)
	box(Vector3(0,.462,.077),Vector3(1.237,.121,.012),RUBBER)
	box(Vector3(0,.498,.086),Vector3(1.205,.065,.011),EBONY,BRUSH,Basis(Vector3.RIGHT,-.17))
	box(Vector3(0,.397,.092),Vector3(1.255,.021,.055),HORN,BRUSH)
	for x in [-2.771,-.921,.921,2.771]:
		rod(Vector3(x,.254,.019),Vector3(x,.254,.148),.023,BRASS,BRUSH)
	rod(Vector3(-2.819,.254,.146),Vector3(2.819,.254,.146),.029,HORN,BRUSH,12)
	pediment()
	# The queue end repeats the compass rose in the observation floor.
	locate(Vector3(-4.,0,9.629))
	rose(.728,16)
	# Coffers carry the counter cornice out over the waiting line. They
	# stop short of the entry door track, lamps and east route board.
	for x in [-3.116,3.116]:
		box(Vector3(x,3.073,-1.056),Vector3(.183,.252,3.911),OXIDE,GLAZED)
		box(Vector3(x,2.938,-1.056),Vector3(.221,.028,3.911),BRASS,BRUSH)
	for z in [-2.459,-.641,.721]:
		box(Vector3(0,3.122,z),Vector3(6.139,.151,.181),MOSS,SHEET)
		for d in [-1.,1.]:
			box(Vector3(0,3.045,z+d*.092),Vector3(6.139,.044,.037),HORN,METAL)
			for i in 3:
				box(Vector3(d*(2.857-i*.221),3.016+i*.023,z),Vector3(.247,.13-i*.044,.223),OXIDE,GLAZED)

func grille(p: Vector3):
	rod(p,p+Vector3.BACK*.009,.331,RUBBER,PAINT,32)
	turn(p,[Vector2(.358,-.006),Vector2(.358,.025),Vector2(.343,.042),Vector2(.298,.042),Vector2(.294,.03)],HORN,BRUSH,36,FACE)
	for i in range(-5,6):
		var y=i*.05
		var w=2.*sqrt(.287*.287-y*y)
		box(p+Vector3(0,y,.023),Vector3(w,.021,.027),ALLOY,BRUSH,Basis(Vector3.RIGHT,.35))
	for j in [-1.,1.]:
		box(p+Vector3(.119*j,0,.016),Vector3(.023,.536,.026),BRASS,METAL)

func flute(x: float,y: float,z: float,height: float):
	box(Vector3(x,y,z),Vector3(.152,height,.097),TEAK,WOOD)
	for j in [-1.,0.,1.]:
		rod(Vector3(x+j*.046,y-height*.5,z+.048),Vector3(x+j*.046,y+height*.5,z+.048),.014,BRASS if j==0. else EBONY,BRUSH,8)
	for side in [-1.,1.]:
		box(Vector3(x,y+side*(height*.5-.033),z),Vector3(.183,.066,.149),HORN,BRUSH)

func pediment():
	# Set the two lightboxes into a dark projecting pelmet rather than
	# leaving a pair of thin, brightly lit plates floating above the glass.
	box(Vector3(0,2.982,.105),Vector3(6.227,.443,.374),EBONY,WOOD)
	box(Vector3(0,3.115,.191),Vector3(6.392,.171,.411),MOSS,SHEET)
	for y in [2.999,3.051]:
		rod(Vector3(-3.18,y,.332),Vector3(3.18,y,.332),.022,HORN,BRUSH,10)
	for i in 4:
		var x=(i-1.5)*1.555
		for j in range(-3,4):
			var slat=Vector3(x+j*.166,2.429,-.777)
			box(slat,Vector3(.021,.277,.032),BRASS,BRUSH)
		box(Vector3(x,2.284,-.774),Vector3(1.54,.031,.046),OXIDE,GLAZED)
		box(Vector3(x,2.321,-.774),Vector3(1.54,.012,.046),HORN,METAL)
	# A cast sunburst in the unlettered space between the two lightboxes.
	var peak=Vector3(-.508,2.649,.307)
	for j in range(-4,5):
		var d=Vector3.UP.rotated(Vector3.BACK,j*.32)
		rod(peak+d*.086,peak+d*(.32 if j%2==0 else .258),.019,BRASS,BRUSH,8)
	rod(peak,peak+Vector3.BACK*.038,.089,HORN,BRUSH,20)

func rose(radius: float,n: int):
	for r in [radius,radius*.913]:
		turn(Vector3.ZERO,[Vector2(r,.002),Vector2(r,.007),Vector2(r-.026,.007)],BRASS,METAL,48)
	for i in n:
		var rot=Basis(Vector3.UP,i*TAU/n)
		var d=rot.z
		var len=radius*(.153 if i%4 else .278)
		box(d*(radius*1.061)+Vector3.UP*.005,Vector3(.053,.008,len),BRASS if i%4 else HORN,BRUSH,rot)

func rotunda():
	locate(Vector3(-1.,0,-6.))
	rose(2.225,32)
	# The chair and cage are not rebuilt. The suspended octagonal plenum
	# is on four legs, contained within the footprint of the old plinth.
	for x in [-1.167,1.167]:
		for z in [-1.167,1.167]:
			rod(Vector3(x,.343,z),Vector3(x,3.129,z),.079,OXIDE,BRUSH,12)
			for h in [.381,.666,2.716,2.939]:
				rod(Vector3(x,h-.035,z),Vector3(x,h+.044,z),.112,BRASS,BRUSH,12)
	for i in 4:
		var face=Basis(Vector3.UP,i*PI*.5)
		for h in [.124,.294,2.694]:
			box(face*Vector3(0,h,1.26),Vector3(2.531,.044,.061),BRASS,BRUSH,face)
		for end in [-1.,1.]:
			var p=face*Vector3(end*1.183,2.887,1.181)
			rod(p,face*Vector3(end*1.533,3.286,1.534),.047,ALLOY,BRUSH,8)
	# Section changes from an open lantern to a bank of canted extractor
	# blades. Keep the centre open around the original suspended lamp.
	var oct=Basis(Vector3.UP,PI/8.)
	turn(Vector3.ZERO,[Vector2(1.196,3.233),Vector2(1.196,3.057),Vector2(1.841,2.903),Vector2(1.923,2.903),Vector2(1.923,3.117),Vector2(2.332,3.31),Vector2(2.332,3.492)],FLINT,SHEET,8,oct)
	turn(Vector3.ZERO,[Vector2(1.768,2.901),Vector2(1.951,2.901),Vector2(1.951,2.951),Vector2(1.914,2.973)],BRASS,BRUSH,8,oct)
	turn(Vector3.ZERO,[Vector2(1.953,3.104),Vector2(2.319,3.265),Vector2(2.319,3.333)],MILK,STRIP,8,oct)
	turn(Vector3.ZERO,[Vector2(2.317,3.312),Vector2(2.462,3.312),Vector2(2.462,3.412),Vector2(2.197,3.47),Vector2(2.099,3.823),Vector2(1.463,4.101),Vector2(1.463,4.298)],OXIDE,GLAZED,8,oct)
	for j in 5:
		turn(Vector3.UP*(3.466+j*.081),[Vector2(2.16,.014),Vector2(2.369-j*.015,-.035),Vector2(2.369-j*.015,-.008)],ALLOY if j==4 else CELADON,BRUSH,8,oct)
	for i in 8:
		var side=Basis(Vector3.UP,i*PI*.25)
		box(side*Vector3(0,3.269,2.146),Vector3(1.78,.076,.091),HORN,BRUSH,side)
		for j in [-1.,1.]:
			var hanger=side*Vector3(j*.714,3.339,2.184)
			rod(hanger,hanger+Vector3.UP*.949,.028,ALLOY,BRUSH,8)
			box(hanger+Vector3.UP*.888,Vector3(.193,.133,.193),OXIDE,GLAZED,side)
			rod(side*Vector3(j*.672,2.954,1.766),hanger,.033,BRASS,BRUSH,8)
		for j in range(-3,4):
			box(side*Vector3(.227*j,3.613,2.165),Vector3(.034,.498,.09),FLINT,BRUSH,side)
