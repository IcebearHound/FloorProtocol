extends "res://scripts/campaign/sanitary_ware.gd"
## Hand-formed china in the two upstairs baths. The room origin is in
## house metres; the bath maker's sections are half dimensions in mm.
const RIM_HEIGHT=.696
const SUMP=.185
const ROOM=Vector3(4.80322,3.78994,-.59515)
const NICKEL=Color("bfc4bf")
const JASPER=Color("42685f")
const LIMESTONE=Color("eee1d2")
const CAMEO=Color("d59562")
const INSET=Color("89948f")
const MOSS=Color("254d4e")

# The back rises away from the waste. Each section is independently
# rounded, from the square outer skirt to the almost oval shoulder.
func corner(p: Array,side: Vector3,ray: Vector3) -> Vector3:
	return Vector3(p[0]+side.x*(p[1]-p[3])+ray.x*p[3],p[4],side.z*(p[2]-p[3])+ray.z*p[3])*.001

func bath():
	var profiles=[
		[0,923,417,66,0,SHADOW],[0,924,418,68,53,SHADOW],
		[0,955,449,82,67,RECESS],[0,958,452,85,74,IVY],
		[0,966,456,87,440,IVY],[0,964,455,88,617,INSET],
		[0,966,456,88,626,SHADOW],[0,977,466,95,633,RECESS],
		[0,986,475,97,644,IVY],[0,990,478,99,655,EDGE],
		[0,990,478,99,681,EDGE],[0,982,472,96,692,IVY],
		[0,975,466,94,696,EDGE],[0,950,456,99,696,IVY],
		[-35,879,418,239,696,IVY],[-35,870,411,235,691,EDGE],
		[-35,859,400,224,680,IVY],[-35,852,393,215,665,IVY],
		[-34,848,390,210,633,IVY],[-18,815,385,209,488,IVY],
		[14,759,361,198,278,Color("dbe4df")],
		[23,732,342,188,233,Color("d3dfd9")],[24,715,325,176,214,Color("d6e0d9")],
		[27,682,296,166,197,IVY],[28,647,276,153,188,IVY],
		[28,601,257,153,185,IVY],[28,537,198,113,185,IVY]]
	use(PORCELAIN)
	const ARC=9
	for i in profiles.size():
		var prev=profiles[maxi(0,i-1)]
		var after=profiles[mini(i+1,profiles.size()-1)]
		for j in 4:
			var side=Vector3(1. if j in [0,3] else -1.,0,1. if j<2 else -1.)
			for k in ARC:
				var angle=(j+k/float(ARC-1))*PI*.5
				var ray=Vector3(cos(angle),0,sin(angle))
				var rise=corner(after,side,ray)-corner(prev,side,ray)
				var around=Vector3(-ray.z,0,ray.x)
				point(corner(profiles[i],side,ray),rise.cross(around).normalized(),profiles[i][5])
		if i:join(count-8*ARC,4*ARC)
	cap(count-4*ARC,4*ARC,true)
	# The removable wood apron is separate from the rolled lip.
	casting(Vector3(0,.344,.457),Vector3(1.719,.533,.013),.026,WOOD,Color("957358"))
	for i in 14:
		casting(Vector3((i-6.5)*.121,.344,.465),Vector3(.118,.513,.013),.009,WOOD,Color("f4d5aa").darkened(.047*sin(i*2.37)+.048))
	for side in [-1.,1.]:
		casting(Vector3(0,.343+.245*side,.473),Vector3(1.738,.039,.012),.009,WOOD,IVORY)
		for x in [-.815,.815]:stud(Vector3(x,.343+.245*side,.478),.81)
	# Two rows of metro tile, lapped behind the bath, under the towel rail.
	box(Vector3(-.006,.913,-.481),Vector3(2.001,.474,.026),RECESS,GLAZE)
	for row in 3:
		var x=-1.004
		for i in 9:
			var end=minf(x+(.124 if i==0 and row==1 else .25),.993)
			if end<=x+.007:break
			casting(Vector3((x+end)*.5,.770+row*.15,-.463),Vector3(end-x-.004,.146,.016),.009,GLAZE,JASPER.lightened(.022*((i*11+row)%4)))
			x=end
	casting(Vector3(-.004,1.146,-.457),Vector3(2.009,.026,.028),.01,IRON,LIMESTONE)

func waste():
	var center=Vector3(.514,SUMP,.015)
	turn(center,[Vector2(.063,0.),Vector2(.058,.003),Vector2(.042,.004),Vector2(.034,.002)],NICKEL,METAL,36)
	turn(center,[Vector2(.036,.001),Vector2(0.,.001)],INK,RUBBER,32)
	for j in 3:
		var rot=Basis(Vector3.UP,j*PI/3.)
		box(center+Vector3.UP*.0026,Vector3(.073,.002,.0047),NICKEL,METAL,rot)
	stud(center+Vector3.UP*.003,.47,Basis.IDENTITY)
	var spill=Vector3(.798,.538,0.)
	turn(spill,[Vector2(.047,0.),Vector2(.046,.019),Vector2(.043,.022),Vector2(.037,.024),Vector2(0,.024)],NICKEL,METAL,28,AXLE)
	# Turn towards the foot, not into the porcelain.
	turn(spill,[Vector2(.047,0.),Vector2(.043,.01),Vector2(.037,.014),Vector2(0,.014)],NICKEL,METAL,28,AXLE.inverse())
	for i in 4: box(spill+Vector3(-.014,-.013+.009*i,0),Vector3(.002,.004,.047),INK)
	var stop=Vector3(.624,.191,.151)
	turn(stop,[Vector2(.037,0),Vector2(.041,.016),Vector2(.043,.018),Vector2(.043,.025),Vector2(0.,.027)],Color("514443"),RUBBER)
	rod(stop+Vector3.UP*.027,stop+Vector3.UP*.036,.012,BRASS,COPPER,12)
	var a=spill+Vector3(-.013,-.025,.021)
	var b=stop+Vector3.UP*.036
	var key=[a,Vector3(.772,.484,.015),Vector3(.722,.316,.052),Vector3(.682,.232,.093),b]
	tube(key,.0016,NICKEL,METAL)
	for h in range(1,key.size()):
		var p: Vector3=key[h-1];var q: Vector3=key[h]
		var n=maxi(1,roundi(p.distance_to(q)/.015))
		for i in n:
			var y=p.lerp(q,i/float(n))
			turn(y,[Vector2(.001,-.0034),Vector2(.0038,0),Vector2(.001,.0034)],IVORY,METAL,7)

func filler():
	var mix=Vector3(.908,RIM_HEIGHT,0)
	rod(mix+Vector3(0,.093,-.127),mix+Vector3(0,.093,.127),.023,IVORY,METAL,18)
	for side in [-1.,1.]:
		var stand=mix+Vector3(0,0,.127*side)
		turn(stand,[Vector2(.051,-.001),Vector2(.051,.005),Vector2(.046,.008),Vector2(.043,.018),Vector2(.03,.023),Vector2(.025,.043),Vector2(.025,.07),Vector2(.032,.079),Vector2(.032,.107),Vector2(.027,.118),Vector2(.018,.121),Vector2(.015,.153)],NICKEL,METAL,26)
		var valve=stand+Vector3.UP*.149
		turn(valve,[Vector2(.021,-.018),Vector2(.029,-.012),Vector2(.029,.014),Vector2(.025,.021),Vector2(.016,.021)],BRASS,COPPER,16)
		turn(valve,[Vector2(.016,.019),Vector2(.016,.021),Vector2(.013,.023),Vector2(0.,.023)],Color("9c3126" if side<0 else "257290"),GLAZE,18)
		for j in 4:
			var rot=Basis(Vector3.UP,j*PI*.5+.343*side)*AXLE
			turn(valve,[Vector2(.009,.019),Vector2(.008,.048),Vector2(.012,.058),Vector2(.011,.067),Vector2(.007,.071),Vector2(0,.072)],IVY,GLAZE,12,rot)
	turn(mix,[Vector2(.03,.062),Vector2(.037,.081),Vector2(.037,.104),Vector2(.028,.118),Vector2(.025,.121),Vector2(.025,.171)],NICKEL,METAL,24)
	# Bent spout. Use tangent rings for a continuous reflection at the bend.
	var curve=[]
	for j in 19:
		var t=j/18.
		var pos=Vector3(0,.168,0).bezier_interpolate(Vector3(0,.344,0),Vector3(-.248,.344,0),Vector3(-.248,.154,0),t)
		curve.append(mix+pos)
	use(METAL)
	for j in curve.size():
		var d=(curve[mini(j+1,18)]-curve[maxi(j-1,0)]).normalized()
		var u=Vector3(d.y,-d.x,0.)
		for i in 16:
			var ang=TAU*i/16.
			var n=u*cos(ang)+Vector3.BACK*sin(ang)
			point(curve[j]+n*.023,n,NICKEL)
		if j:join(count-32,16)
	turn(curve.back(),[Vector2(.02,-.041),Vector2(.028,-.04),Vector2(.028,-.014),Vector2(.026,-.007),Vector2(.025,.005),Vector2(.021,.006)],NICKEL,METAL)
	turn(curve.back(),[Vector2(0,-.04),Vector2(.02,-.04)],INK,PAINT)
	for r in [.024,.036]:
		turn(curve.back(),[Vector2(.029,-r),Vector2(.029,-r+.004)],BRASS,COPPER)

func bottles():
	var tones=[Color("446663"),Color("bd8238"),Color("7c4e37")]
	for i in 3:
		var z=[-.305,.314,.226][i]
		var s=[1.,.87,.75][i]
		var base=Vector3(.899,RIM_HEIGHT,z)
		pose=Transform3D(Basis(Vector3.UP,-2.+i*.312).scaled(Vector3.ONE*s),base)
		turn(Vector3.ZERO,[Vector2(.04,0.),Vector2(.05,.009),Vector2(.05,.163),Vector2(.048,.178),Vector2(.04,.188),Vector2(.02,.203),Vector2(.02,.226)],tones[i],GLAZE,20)
		for row in [[.041,.141,IVORY],[.048,.052,JASPER],[.108,.135,JASPER]]:
			turn(Vector3.ZERO,[Vector2(.0505 if row[0]==.041 else .0509,row[0]),Vector2(.0505 if row[0]==.041 else .0509,row[1])],row[2],PAINT,24)
		turn(Vector3(0,.08,.051),[Vector2(.022,0),Vector2(.018,.002),Vector2(0.,.002)],tones[i],PAINT,16,FACE)
		turn(Vector3.ZERO,[Vector2(.023,.203),Vector2(.025,.21),Vector2(.025,.232),Vector2(0,.234)],MOSS,GLAZE,20)
		if i!=1:
			rod(Vector3(0,.233,0),Vector3(0,.264,0),.009,INSET,METAL,14)
			casting(Vector3(0,.267,.021),Vector3(.029,.014,.081),.006,GLAZE,MOSS)
			rod(Vector3(0,.262,.055),Vector3(0,.253,.055),.006,MOSS,GLAZE,12)
	pose=Transform3D.IDENTITY

func stall():
	# Collisions still live on the old enclosure. These U channels meet
	# the edges of both fixed lights and the return next to the cabinet.
	for y in [3.839,6.299]:
		box(Vector3(-2.777,y,-2.678),Vector3(.041,.036,1.344),NICKEL,ZINC)
		box(Vector3(-3.337,y,-3.354),Vector3(1.119,.036,.043),NICKEL,ZINC)
	for v in [Vector2(-2.775,-2.026),Vector2(-2.775,-3.328),Vector2(-3.833,-3.354)]:
		soft(Vector3(v.x,5.068,v.y),Vector3(.049,2.483,.048),.01,NICKEL,ZINC)
	for z in [-2.652,-3.281]:
		box(Vector3(-2.79,5.069,z),Vector3(.023,2.438,.012),MOSS,GLAZE)
	for y in [4.215,5.919]:
		var hinge=Vector3(-2.758,y,-2.661)
		rod(hinge+Vector3.UP*.069,hinge-Vector3.UP*.069,.017,SHADE,ZINC,14)
		for side in [-1.,1.]:
			box(hinge+Vector3(0,0,.052*side),Vector3(.026,.128,.082),NICKEL,METAL)
			for dy in [-.041,.041]:stud(hinge+Vector3(.014,dy,.065*side),.62,AXLE)
	for dx in [-1.,1.]:
		var post=Vector3(-2.792+.069*dx,5.068,-3.211)
		for dy in [-.154,.154]:
			var anchor=Vector3(-2.791,5.068+dy,-3.211)
			rod(anchor,anchor+Vector3.RIGHT*.069*dx,.014,NICKEL,METAL,16)
			turn(anchor,[Vector2(.032,0.),Vector2(.032,.02),Vector2(.026,.026),Vector2(.015,.028)],SHADE,ZINC,18,AXLE if dx>0 else AXLE.inverse())
		turn(post,[Vector2(0,-.173),Vector2(.018,-.173),Vector2(.021,-.167),Vector2(.021,.167),Vector2(.018,.173),Vector2(0,.173)],NICKEL,METAL,20)
		rod(post-Vector3.UP*.127,post+Vector3.UP*.127,.022,MOSS,GLAZE,20)
	var base=Vector3(-3.328,5.086,-2.129)
	pose=Transform3D(Basis(Vector3.UP,PI),base)
	for y in [.0,.851]:
		turn(Vector3.UP*y,[Vector2(.047,-.12),Vector2(.047,.023),Vector2(.038,.027),Vector2(.016,.031),Vector2(.016,.106)],NICKEL,METAL,18,FACE)
	rod(Vector3(0,0,.091),Vector3(0,.977,.091),.017,NICKEL,METAL,16)
	var hub=Vector3(0,.007,.091)
	rod(hub-Vector3.RIGHT*.178,hub+Vector3.RIGHT*.178,.041,NICKEL,METAL,24)
	for x in [-1.,1.]:
		var handle=hub+Vector3.RIGHT*x*.16
		turn(handle,[Vector2(.043,-.026),Vector2(.046,-.022),Vector2(.046,.018),Vector2(.042,.021),Vector2(0.,.021)],IVY,GLAZE,22,AXLE if x>0. else AXLE.inverse())
		box(handle+Vector3(0,.007,.046),Vector3(.021,.01,.003),Color("8f362d" if x>0. else "396478"))
	var showerhead=Vector3(0,.936,.544)
	tube([Vector3(0,.96,.091),Vector3(0,1.011,.103),Vector3(0,1.034,.136),
		Vector3(0,1.034,.506),Vector3(0,1.018,.54),showerhead],.017,NICKEL,METAL)
	turn(showerhead,[Vector2(0.,-.037),Vector2(.169,-.037),Vector2(.177,-.032),Vector2(.177,-.023),Vector2(.079,.002),Vector2(.027,.031),Vector2(.015,.035)],NICKEL,METAL,40)
	rod(showerhead+Vector3.DOWN*.036,showerhead+Vector3.DOWN*.041,.163,INSET,RUBBER,36)
	for j in 4:
		var n=(j+1)*6
		var r=(j+1)*.035
		for i in n:
			var angle=i*TAU/n+j*.65
			var at=showerhead+Vector3(r*cos(angle),-.04,r*sin(angle))
			turn(at,[Vector2(0,-.007),Vector2(.004,-.006),Vector2(.005,0.)],IVY,GLAZE,6)
	pose=Transform3D.IDENTITY

static func install(home: Node3D,visual: Node3D,layer: int):
	if home.has_node("SlipperBath"):return
	var tub=new()
	tub.bath(); tub.waste(); tub.filler(); tub.bottles()
	tub.mount(home,"SlipperBath",layer,16.).position=ROOM
	for key in ["bathtub","Manija_Washbasin_03_001","Manija_Washbasin_04_001","Washbasin_02_001","Shampoo","Shampoo_01","Shampoo_02","Watering_can_06","Watering_can_Manija"]:
		visual.get_node(key).hide()
	var enclosure=new();enclosure.stall()
	var frame=enclosure.mount(home,"Frosted",layer,14.)
	var inv=home.global_transform.affine_inverse()
	for key in ["Shower_Door","Glass_Shower","Glass_Shower_02"]:
		var old=visual.get_node(key)
		var glass=old.mesh.get_surface_count()-1
		var local=inv*old.global_transform
		var vertices=old.mesh.surface_get_arrays(glass)[Mesh.ARRAY_VERTEX]
		var b=AABB(local*vertices[0],Vector3.ZERO)
		for point_on_pane in vertices:b=b.expand(local*point_on_pane)
		var shape=QuadMesh.new()
		shape.size=Vector2(maxf(b.size.x,b.size.z),b.size.y)
		var panel=MeshInstance3D.new()
		panel.mesh=shape;panel.position=b.get_center()
		panel.name=key;panel.layers=layer;panel.visibility_range_end=14.
		panel.rotation.y=PI if b.size.x>b.size.z else PI*.5
		panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var coat=ShaderMaterial.new()
		coat.shader=preload("res://shaders/inside_pane.gdshader")
		coat.set_shader_parameter("span",shape.size)
		coat.set_shader_parameter("mist",preload("res://assets/fieldwork/carriage_condensation.png"))
		coat.set_shader_parameter("palm",preload("res://assets/ui/registry/rain/palm.png"))
		panel.material_override=coat; frame.add_child(panel)
		old.hide()
