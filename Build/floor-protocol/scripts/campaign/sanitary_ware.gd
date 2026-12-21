extends "res://scripts/campaign/casting_surface.gd"
## Close-coupled ceramic fixtures. Horizontal sections in mm: centre depth,
## two radii, elevation and tint. An offset throat and returning lip keep
## the pedestal, the inside of the pan and the lifted seat a single silhouette.
const PORCELAIN=12
const PULP=13
const POOL=14
const IVY=Color("ecf0ea")
const EDGE=Color("fffff7")
const RECESS=Color("8b9b9b")
const SHADOW=Color("4c5e62")
const SEAT=Color("f5f0dc")
const TISSUE=preload("res://assets/fieldwork/folded_linen.png")
const CLAY=preload("res://assets/fieldwork/rain_limewash.png")

func surface(finish: int) -> StandardMaterial3D:
	if finish not in [PORCELAIN,PULP,POOL]: return super.surface(finish)
	var m=super.surface(GLAZE)
	if finish==POOL:
		m.metallic=.31; m.roughness=.095
		return m
	m.uv1_triplanar=true
	if finish==PORCELAIN:
		m.albedo_texture=CLAY
		m.albedo_color=Color(1.61,1.44,1.37)
		m.uv1_scale=Vector3.ONE*.77
		m.roughness=.23; m.metallic_specular=.61
	else:
		m.albedo_texture=TISSUE
		m.albedo_color=Color(1.24,1.33,1.47)
		m.uv1_scale=Vector3.ONE*1.19
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.roughness=.93
	return m

func rim(profile: Array,finish=PORCELAIN,n=52):
	use(finish)
	for k in profile.size():
		var s=profile[k]
		var a=profile[maxi(0,k-1)]
		var b=profile[mini(profile.size()-1,k+1)]
		for j in n:
			var angle=TAU*j/n
			var u=cos(angle); var v=sin(angle)
			var around=Vector3(-v*s[1],0,u*s[2])
			var rise=Vector3(u*(b[1]-a[1]),b[3]-a[3],(b[0]-a[0])+v*(b[2]-a[2]))
			var at=Vector3(u*s[1],s[3],s[0]+v*s[2])
			point(at*.001,rise.cross(around).normalized(),s[4])
		if k: join(count-2*n,n)

func pan():
	# Gasket, flared foot and the gradual undercut into the bowl.
	rim([[-60,220,336,0,SHADOW],[-60,224,339,7,RECESS],[-60,223,338,12,IVY],
		[-60,224,339,25,EDGE],[-60,221,337,37,IVY],[-62,197,314,51,IVY],
		[-76,188,295,78,IVY],[-87,175,268,136,IVY],[-84,171,246,195,IVY],
		[-56,174,256,232,RECESS],[1,205,290,261,IVY],[49,251,333,284,IVY],
		[86,282,362,327,IVY],[108,304,375,378,IVY],[129,315,384,441,IVY],
		[139,319,384,514,IVY],[145,320,384,535,EDGE],[145,319,384,545,EDGE],
		[145,311,377,554,EDGE],[145,290,349,555,IVY],
		[151,255,311,553,IVY],[153,243,295,544,IVY],[152,239,292,523,RECESS],
		[151,245,295,511,SHADOW],[146,251,302,504,SHADOW],[144,252,302,489,RECESS],
		[131,241,291,458,IVY],[90,207,247,404,IVY],[56,184,207,369,IVY],
		[21,145,154,324,RECESS],[-2,108,116,295,RECESS],[-18,64,79,277,SHADOW]])
	# Throat, waterline and two concentric highlights, never a flat blue disk.
	rim([[6,143,159,315,Color("84a5a4")],[6,126,138,313,Color("a7bfc0")],
		[6,121,133,312,Color("748f96")],[2,100,106,312,Color("69868a")],
		[-15,67,76,312,Color("506d73")],[-16,64,73,312,Color("869da3")],
		[-19,62,71,312,Color("516d73")],[-23,35,44,312,Color("2d4f58")],
		[-23,1,1,312,Color("24474c")]],POOL,40)
	for side in [-1.,1.]:
		var foot=Vector3(.164*side,.046,.025)
		turn(foot,[Vector2(.019,0),Vector2(.02,.009),Vector2(.019,.013),Vector2(.013,.018),Vector2(0,.02)],IVY,PORCELAIN,18)
	# Rectangular return under the cistern and a separate cap with a flush button.
	soft(Vector3(0,.374,-.332),Vector3(.332,.33,.252),.072,IVY,PORCELAIN,Basis.IDENTITY,.027)
	soft(Vector3(0,.496,-.354),Vector3(.507,.117,.327),.064,IVY,PORCELAIN,Basis.IDENTITY,.031)
	soft(Vector3(0,.56,-.392),Vector3(.455,.017,.219),.042,RECESS)
	soft(Vector3(0,.792,-.394),Vector3(.56,.462,.259),.056,IVY,PORCELAIN,Basis.IDENTITY,.036)
	soft(Vector3(0,1.026,-.394),Vector3(.54,.013,.235),.042,SHADOW)
	soft(Vector3(0,1.056,-.394),Vector3(.584,.053,.281),.054,EDGE,PORCELAIN,Basis.IDENTITY,.021)
	var push=Vector3(0,1.081,-.395)
	turn(push,[Vector2(.05,0),Vector2(.049,.006),Vector2(.044,.01),Vector2(.04,.01),Vector2(.037,-.004)],Color.WHITE,ZINC,32)
	rod(push,push+Vector3.UP*.008,.038,SHADOW,ZINC,32)
	rod(push,push+Vector3.UP*.009,.034,Color.WHITE,ZINC,32)
	box(push+Vector3(.001,.009,0),Vector3(.002,.0006,.067),SHADOW)
	# A braided inlet, hex compression fitting and an isolating valve.
	var hose=[Vector3(-.18,.57,-.413),Vector3(-.197,.4,-.396),Vector3(-.259,.291,-.365),
		Vector3(-.294,.268,-.361),Vector3(-.327,.277,-.359),Vector3(-.338,.311,-.37),Vector3(-.337,.39,-.403)]
	tube(hose,.011,IVY,ZINC)
	rod(hose[0],hose[0]+Vector3.DOWN*.041,.023,SHADE,ZINC,6)
	rod(hose[-1],hose[-1]+Vector3.UP*.043,.018,Color.WHITE,ZINC,6)
	rod(Vector3(-.337,.421,-.531),Vector3(-.337,.421,-.357),.017,IVY,ZINC,20)
	rod(Vector3(-.337,.421,-.533),Vector3(-.337,.421,-.518),.041,IVY,ZINC,24)
	casting(Vector3(-.337,.421,-.36),Vector3(.064,.021,.018),.01,JADE)
	stud(Vector3(-.337,.421,-.351),.59)

func seat():
	for side in [-1.,1.]:
		# Polished hinge pins and rubber stops support the seat above the rim.
		var pad=Vector3(side*.151,.554,-.175)
		rod(pad,pad+Vector3.UP*.026,.039,RECESS,ZINC,24)
		rod(pad,pad+Vector3.UP*.049,.024,IVY,ZINC,24)
		rod(pad+Vector3(-.043,.044,-.029),pad+Vector3(.043,.044,-.029),.022,IVY,ZINC,24)
		for foot in [Vector3(.22*side,.562,-.036),Vector3(.206*side,.562,.371)]:
			soft(foot,Vector3(.046,.024,.046),.018,SHADOW)
	# A seat has a softly rolled edge on both the outside and the aperture.
	rim([[157,304,351,570,RECESS],[157,316,363,572,SEAT],[157,322,370,579,SEAT],
		[157,322,370,591,EDGE],[157,316,365,600,EDGE],[157,295,346,604,SEAT],
		[157,263,319,602,SEAT],[158,236,287,596,SEAT],[158,225,276,588,IVY],
		[158,224,275,577,RECESS],[158,231,284,571,RECESS],[157,304,351,570,RECESS]],GLAZE)
	rod(Vector3(-.193,.599,-.204),Vector3(.193,.599,-.204),.013,Color.WHITE,ZINC,24)
	pose=Transform3D(Basis(Vector3.RIGHT,-PI*.5-.039),Vector3(0,.599,-.205))
	# Recessed inside of the raised lid. The local underside faces the room.
	rim([[358,1,1,-5,SEAT],[358,197,223,-5,SEAT],[358,250,285,-7,SEAT],
		[358,267,307,-11,SEAT],[358,274,316,-16,SEAT],[358,287,331,-21,SEAT],
		[358,305,348,-22,SEAT],[358,315,356,-17,EDGE],[358,316,357,-5,EDGE],
		[358,311,352,8,IVY],[358,297,341,14,IVY],[358,218,241,20,IVY],
		[358,1,1,22,IVY]],GLAZE)
	for x in [-.093,.093]:
		soft(Vector3(x,0,.047),Vector3(.039,.032,.102),.016,SEAT,GLAZE)
	for h in [.202,.523]:
		for side in [-1.,1.]:
			var offset=Vector3(.252*side,-.025,h)
			rod(offset,offset+Vector3.UP*.008,.016,IVY,GLAZE,24)
			rod(offset,offset+Vector3.DOWN*.005,.012,Color("b7beb4"),PAINT,20)
	pose=Transform3D.IDENTITY

func roll():
	# Border of the wall bracket sits behind the drum. No tube through
	# the paper: the spindle runs inside its kraft core.
	casting(Vector3(0,0,-.121),Vector3(.244,.072,.018),.02,ZINC)
	casting(Vector3(0,0,-.11),Vector3(.226,.053,.008),.013,IRON)
	rod(Vector3(-.114,0,.014),Vector3(.114,0,.014),.012,SHADE,ZINC,24)
	for x in [-.103,.103]:
		stud(Vector3(x*.61,0,-.106),.52)
		var knee=Vector3(x,0,.013)
		rod(knee,knee-Vector3.BACK*.132,.011,Color.WHITE,ZINC,20)
		rod(knee-Vector3.RIGHT*.012,knee+Vector3.RIGHT*.012,.019,Color.WHITE,ZINC,18)
		rod(knee-Vector3.RIGHT*.017,knee+Vector3.RIGHT*.017,.011,Color.WHITE,COPPER,16)
	var core=Vector3(0,0,.014)
	turn(core,[Vector2(.031,-.078),Vector2(.032,.078),Vector2(.026,.078),Vector2(.026,-.078),Vector2(.031,-.078)],Color("a0825e"),PAINT,32,AXLE)
	turn(core,[Vector2(.031,-.074),Vector2(.080,-.074),Vector2(.089,-.073),
		Vector2(.091,-.071),Vector2(.091,.071),Vector2(.088,.073),
		Vector2(.08,.074),Vector2(.031,.074)],IVY,PULP,48,AXLE)
	for side in [-1.,1.]:
		for rad in [.037,.047,.052,.061,.073,.078,.083]:
			var x=.0743*side
			turn(core,[Vector2(rad,x),Vector2(rad+.0008,x)],Color("dbd3c2"),PULP,36,AXLE)
	# The loose end rolls away from the wall, with a set and two torn corners.
	use(PULP)
	var path=[Vector2(.032,.100),Vector2(.01,.106),Vector2(-.024,.108),
		Vector2(-.076,.113),Vector2(-.104,.11),Vector2(-.124,.103),Vector2(-.138,.095)]
	for i in path.size():
		for j in 19:
			var x=(j/18.-.5)*.146
			var rough=0. if i<path.size()-1 else .002*sin(8.*j)+(.014 if j<2 or j>15 else 0.)
			var bend=.004*i/6.*cos(60.*x)
			point(Vector3(x,path[i].x+rough,path[i].y+bend),Vector3(0,-.09,.96).normalized(),IVY)
		if i: join(count-38,19,false)

func pedal():
	# Folded enamel, black liner tucked under a spring lid; tread down at
	# the front. Stays inside the old rounded bin's navigation footprint.
	soft(Vector3(0,.04,-.031),Vector3(.397,.078,.499),.092,SHADE,RUBBER,Basis.IDENTITY,.012)
	soft(Vector3(0,.306,-.033),Vector3(.417,.484,.535),.099,Color.WHITE,JADE,Basis.IDENTITY,.018)
	soft(Vector3(0,.088,-.033),Vector3(.422,.035,.543),.102,IVY,ZINC,Basis.IDENTITY,.013)
	for side in [-1.,1.]:
		for i in 4:
			var at=Vector3(side*.208,.304,-.153+i*.079)
			rod(at-Vector3.UP*.146,at+Vector3.UP*.146,.007,Color.WHITE,JADE,14)
		rod(Vector3(side*.134,.136,-.303),Vector3(side*.134,.588,-.307),.009,RECESS,ZINC,12)
		var pos=Vector3(side*.132,.594,-.304)
		rod(pos-Vector3.RIGHT*.051,pos+Vector3.RIGHT*.051,.032,IVY,ZINC,28)
	soft(Vector3(0,.538,-.033),Vector3(.435,.039,.551),.108,IVY,ZINC)
	soft(Vector3(0,.564,-.033),Vector3(.431,.026,.544),.111,SHADE,RUBBER)
	rod(Vector3(-.198,.594,-.304),Vector3(.198,.594,-.304),.016,RECESS,ZINC,16)
	soft(Vector3(0,.602,-.036),Vector3(.449,.055,.583),.117,IVY,ZINC,Basis.IDENTITY,.021)
	soft(Vector3(0,.626,-.036),Vector3(.419,.051,.551),.109,Color.WHITE,JADE,Basis.IDENTITY,.024)
	soft(Vector3(0,.647,-.036),Vector3(.364,.036,.491),.099,Color.WHITE,JADE,Basis.IDENTITY,.017)
	soft(Vector3(0,.665,-.036),Vector3(.169,.006,.061),.027,IVY,ZINC)
	soft(Vector3(0,.669,-.036),Vector3(.152,.004,.046),.021,Color.WHITE,IRON)
	soft(Vector3(0,.032,.249),Vector3(.092,.039,.146),.016,RECESS,ZINC)
	soft(Vector3(0,.054,.284),Vector3(.198,.027,.111),.041,IVY,ZINC)
	soft(Vector3(0,.068,.284),Vector3(.183,.014,.095),.032,IVY,RUBBER)
	for i in 6:
		soft(Vector3(0,.075,.252+.013*i),Vector3(.142,.006,.006),.003,Color.WHITE,RUBBER)

static func print_set() -> Array:
	var pottery=new(); pottery.pan(); pottery.seat()
	var holder=new(); holder.roll()
	var waste=new(); waste.pedal()
	return [pottery.bake(),holder.bake(),waste.bake()]

static func mount_part(parent: Node3D,title: String,design: ArrayMesh,frame: Transform3D,layer: int):
	var n=MeshInstance3D.new()
	n.name=title; n.layers=layer; n.mesh=design
	n.transform=frame; n.visibility_range_end=15.
	parent.add_child(n)

static func fit(home: Node3D,visual: Node3D,layer: int):
	if home.has_node("Washrooms"): return
	var set_of=print_set()
	var guide=Node3D.new()
	guide.name="Washrooms"; home.add_child(guide)
	var inv=home.global_transform.affine_inverse()
	for suffix in ["","_001","_003"]:
		var fixture=visual.get_node("Toilet_01"+suffix)
		var seat_ring=visual.get_node("Toilet_Tapa_02"+suffix)
		var lid=visual.get_node("Toilet_Tapa_01"+suffix)
		var china: AABB=inv*fixture.global_transform*fixture.get_aabb()
		var rim_box: AABB=inv*seat_ring.global_transform*seat_ring.get_aabb()
		var mid=china.get_center()
		var front=(rim_box.get_center()-mid).slide(Vector3.UP).normalized()
		var tangent=Vector3.UP.cross(front)
		var facing=Basis(tangent,Vector3.UP,front)
		mid.y=china.position.y
		mount_part(guide,"Pedestal"+suffix,set_of[0],Transform3D(facing.scaled(Vector3.ONE*china.size.y/1.09),mid),layer)
		# The second holder is _002. _001 is a spare on the utility shelf.
		var paper=visual.get_node("Toilet_paper_01"+("_002" if suffix=="_001" else suffix))
		var holder=visual.get_node(str(paper.name).replace("Toilet_paper","Carrier"))
		var center=inv*paper.to_global(paper.get_aabb().get_center())
		var out=tangent*signf((mid-center).dot(tangent))
		mount_part(guide,"Spindle"+suffix,set_of[1],Transform3D(Basis(Vector3.UP.cross(out),Vector3.UP,out),center),layer)
		for n in [fixture,seat_ring,lid,paper,holder]: n.hide()
	for suffix in ["_002","_005","_01_002"]:
		var waste=visual.get_node("Trash_can"+suffix)
		var box: AABB=inv*waste.global_transform*waste.get_aabb()
		var face=Vector3.BACK if box.size.z>box.size.x else Vector3.RIGHT
		var origin=box.get_center(); origin.y=box.position.y
		var scale_factor=box.size.y/.683
		var align=Basis(Vector3.UP.cross(face),Vector3.UP,face).scaled(Vector3.ONE*scale_factor)
		mount_part(guide,"StepBin"+suffix,set_of[2],Transform3D(align,origin),layer)
		waste.hide()
