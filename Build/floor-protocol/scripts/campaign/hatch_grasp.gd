extends "res://scripts/campaign/field_hardware.gd"
## Wrist, nail beds and a cuff caught in the opening. Each finger pivots
## at the heel of the palm; the arm stays rooted in the actual split.
const SKIN=Color("c6ad92")
const COLD=Color("9a8978")
const JOINT=Color("966c66")
const NAIL=Color("8f7054")
const WRIST=Vector3(-.063,0,-.09)
const RING=16
var limb: MeshInstance3D
var digits=[]
var spacer: Node3D
var shoulder: Node3D
var vertices=0
var extension=1.

func build(parent: Node3D):
	parent.add_child(self)
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/under_oak.gdshader")
	mat.set_shader_parameter("salt",preload("res://assets/fieldwork/rain_limewash.png"))
	mat.set_shader_parameter("twill",preload("res://scripts/campaign/residential_mesh.gd").LINEN)
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Millimetres, Y towards the patient's wrist. The thumb hooks around
	# from the far side; the four nails close towards it.
	sweep(surface,[
		[WRIST*1000.,30.,26.,COLD],[Vector3(-34,0,-66),45.,24.,SKIN],
		[Vector3(4,0,-55),52.,21.,COLD],[Vector3(35,0,-42),42.,15.,COLD],
		[Vector3(43,0,-36),25.,3.,JOINT]])
	sweep(surface,[[Vector3(17,22,-52),20.,20.,COLD],[Vector3(48,17,-30),17.,16.,SKIN],
		[Vector3(54,9,-5),13.,14.,JOINT],[Vector3(51,3,18),12.,12.,SKIN],
		[Vector3(41,-4,32),10.,9.,COLD],[Vector3(32,-6,36),5.,3.,NAIL]])
	part(surface,mat)
	for i in 4:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var y=-34.+i*23.
		var tip=[-6.,12.,20.,9.][i]
		var spread=[-11.,-3.,3.,13.][i]
		var heel=Vector3(-39,y,-52)
		var end=Vector3(tip,y+spread,46.-.62*i)
		var knuckle=Vector3(-31-absf(i-1.65)*4.,y+spread*.4,47.-absf(i-1.7)*4.)
		sweep(surface,[
			[heel,12.,14.,COLD],[Vector3(-52,y,-18),11.,12.,SKIN],
			[Vector3(-55,y,8),11.,11.,JOINT],[Vector3(-48,y,30),8.,9.,SKIN],
			[knuckle+Vector3(-6,0,-5),10.,11.,COLD],[knuckle,11.,12.,SKIN],
			[knuckle+Vector3(4,0,2),10.,10.,JOINT],[knuckle+Vector3(6,0,3),9.,10.,COLD],
			[knuckle.lerp(end,.44)+Vector3(0,0,5),7.,8.,SKIN],
			[end+Vector3(-12,0,4),8.7,9.5,JOINT],[end+Vector3(-8,0,3),8.,8.4,SKIN],
			[end,7.,7.,JOINT],[end+Vector3(5,0,-4),5.,4.,NAIL]])
		sweep(surface,[[end+Vector3(-10,0,10),4.,1.,JOINT],[end+Vector3(-7,0,11),6.,1.6,NAIL],
			[end+Vector3(1,0,8),6.,2.8,Color("443034")],[end+Vector3(9,1,0),4.,2.,Color("24171a")],
			[end+Vector3(13+i,2,-10),.3,.5,Color("cfb18e")]],false,false,true)
		var digit=part(surface,mat)
		digits.append([digit,heel*.001])
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Taper the forearm from the two carpal bones into a skewed elbow.
	# The axial coordinate follows the gap. Cross sections stay millimetres.
	var cloth=Color("4b5555")
	var fold=Color("27232a")
	sweep(surface,[[Vector3(-1,0,0),26.,22.,COLD],[Vector3(1,1,-2),29.,26.,SKIN],
		[Vector3(3,3,-4),34.,26.,SKIN],[Vector3(4,3,-4),31.,24.,JOINT],
		[Vector3(6,3,-3),28.,22.,SKIN],[Vector3(10,3,0),25.,22.,COLD],
		[Vector3(14,1,7),29.,25.,SKIN],[Vector3(18,-3,13),36.,33.,SKIN],
		[Vector3(21,-8,17),43.,40.,JOINT],[Vector3(25,-13,19),46.,42.,SKIN],
		[Vector3(28,-16,19),50.,43.,COLD],[Vector3(33,-18,16),51.,44.,COLD]],true)
	# Frayed serge, a turned-back edge, crushed cuff, sleeve and elbow.
	sweep(surface,[[Vector3(26,-15,19),44.,39.,JOINT],[Vector3(26.4,-15,19),49.,47.,fold],
		[Vector3(26.7,-15,19),52.,49.,cloth],[Vector3(27,-14,19),56.,51.,Color("81725f")],
		[Vector3(28,-14,19),61.,55.,cloth],[Vector3(29,-12,20),60.,54.,fold],
		[Vector3(31,-11,21),68.,61.,Color("717164")],[Vector3(32,-11,21),66.,61.,cloth],
		[Vector3(34,-12,22),64.,57.,fold],[Vector3(35,-13,22),69.,64.,cloth],
		[Vector3(36,-14,23),70.,65.,Color("bc874d")],[Vector3(37,-16,23),70.,65.,Color("b59766")],
		[Vector3(38,-17,23),70.,65.,cloth],[Vector3(40,-19,23),67.,63.,fold],
		[Vector3(42,-20,22),71.,66.,cloth],[Vector3(44,-21,22),69.,64.,fold],
		[Vector3(47,-22,20),77.,71.,Color("585758")],[Vector3(50,-24,19),73.,68.,cloth],
		[Vector3(55,-23,18),67.,59.,Color("3c3b39")],[Vector3(60,-20,15),69.,62.,cloth],
		[Vector3(66,-19,14),71.,63.,fold],[Vector3(69,-18,13),78.,72.,Color("69625f")],
		[Vector3(75,-15,11),66.,65.,Color("333740")],[Vector3(82,-11,8),68.,61.,cloth],
		[Vector3(91,-3,2),58.,47.,Color("262329")],[Vector3(106,0,0),37.,30.,Color("070609")]],true,true)
	for i in [-1,1]:
		var path=[]
		for segment in [[0,0,20,1.],[3,4,22,2.],[6,4,19.5,1.7],[10,3,22.4,1.9],[14,1,31.,1.2],[18,-3,43,.6]]:
			var a=Vector3(segment[0],segment[1]+i*(6.+segment[0]*.33),segment[2])
			path.append([a,segment[3],segment[3],Color("bea580")])
		sweep(surface,path,true)
	limb=part(surface,mat.duplicate())
	limb.extra_cull_margin=.35
	# Folded tab at the exposed end of the shim. One installed part,
	# independent of which rescuer is currently holding it open.
	spacer=mount(self,Vector3(.062,.012,.05)); spacer.hide()
	plate(spacer,Vector3(-.046,0,0),Vector3(.117,.038,.007),TRIM)
	for y in [-.019,.019]:
		plate(spacer,Vector3(-.043,y,0),Vector3(.112,.004,.01),CAST)
	for i in 3:
		plate(spacer,Vector3(-.021-i*.011,0,.004),Vector3(.004,.02,.002),INK)
	plate(spacer,Vector3(.009,0,.01),Vector3(.027,.05,.025),PAINT)
	plate(spacer,Vector3(.009,0,.023),Vector3(.018,.052,.002),INK)
	lit(plate(spacer,Vector3(.01,0,.025),Vector3(.006,.041,.003),GOLD),GOLD)
	for y in [-.024,.024]:
		plate(spacer,Vector3(.009,y,.011),Vector3(.03,.007,.029),CAST)
	shoulder=mount(self,Vector3.ZERO)
	shoulder.top_level=true

func part(surface: SurfaceTool,material: Material) -> MeshInstance3D:
	var node=MeshInstance3D.new(); add_child(node)
	node.mesh=surface.commit(); node.material_override=material
	vertices=0
	return node

func sweep(surface: SurfaceTool,rings: Array,parallel: bool=false,fabric: bool=false,hard: bool=false):
	var start=vertices
	# Extra sections interpolate the creases without faceted fingers.
	var steps=2 if fabric else 3
	var count=(rings.size()-1)*steps+1
	vertices+=count*RING
	for i in count:
		var k=mini(rings.size()-2,floori(float(i)/steps))
		var t=float(i-k*steps)/steps
		var before: Vector3=rings[maxi(k-1,0)][0]
		var after: Vector3=rings[mini(k+2,rings.size()-1)][0]
		var a: Vector3=rings[k][0]; var b: Vector3=rings[k+1][0]
		var center=a.lerp(b,t) if parallel else a.cubic_interpolate(b,before,after,t)
		var axis=Vector3.RIGHT if parallel else (b-before).lerp(after-a,t).normalized()
		var front=axis.cross(Vector3.UP).normalized()
		var side=front.cross(axis)
		var width=lerpf(rings[k][1],rings[k+1][1],t)
		var depth=lerpf(rings[k][2],rings[k+1][2],t)
		var tint: Color=rings[k][3].lerp(rings[k+1][3],t)
		for j in RING:
			var angle=TAU*j/RING
			var ridge=cos(5.*angle+center.x*.039)
			var fold=sin(angle*3.+center.x*.05)
			var radius=1.+(.054*ridge+.029*fold if fabric else .018*ridge+.022*fold)
			var point=center+(side*cos(angle)*width+front*sin(angle)*depth)*radius
			if fabric:
				point.x+=sin(angle*2.+.3)*1.46+fold*.81
				if center.x<33.: point.x+=sin(angle*6.)*1.26
			if parallel and not fabric and width>12.:
				# Roll the fleshy inside towards the ulna at the cuff.
				var angle_offset=.72*smoothstep(4.,28.,center.x)
				point=center+(point-center).rotated(axis,angle_offset)
			if not fabric and not hard and not parallel:
				# Slightly flatten the pads; leave more volume on the back.
				point+=side*(cos(angle)*.41+sin(angle*4.)*.34)
			var mottling=sin(j*17.5+i*6.7)*cos(j*1.34-i*.54)
			var n=(side*cos(angle)*depth+front*sin(angle)*width).normalized()
			if parallel and not fabric and width>12.: n=n.rotated(axis,.72*smoothstep(4.,28.,center.x))
			surface.set_normal(n)
			var dye=tint.darkened(clampf(.125-.10*ridge+.062*mottling,0.,.36)).srgb_to_linear()
			dye.a=.18 if fabric else 1. if hard else .54 if parallel else .7
			surface.set_color(dye)
			surface.add_vertex(point*.001)
			if i==0: continue
			var l=start+(i-1)*RING+j
			var r=start+(i-1)*RING+(j+1)%RING
			for index in [l,l+RING,r,r,l+RING,r+RING]: surface.add_index(index)

# Both sides use the same measured effort, including pauses and slipping.
func loosen(escape: Dictionary):
	var effort=float(escape.get("phase",0))+float(escape.get("progress",0))/1.5
	if escape.get("beat","")=="drag": effort*=1.-smoothstep(0.,.13,float(escape.clock))
	spacer.visible=escape.get("tool_spent",false)
	var help=.22 if escape.get("support","")=="tool" else .10 if spacer.visible else 0.
	spacer.rotation.y=-help
	for i in digits.size():
		var pivot: Vector3=digits[i][1]
		var start=2.55-.61*i
		var peel=maxf(smoothstep(start,start+.69,effort),1.-smoothstep(.76+.035*i,1.,extension))
		var sway=sin(PI*peel)
		var spread=1.-smoothstep(.66,.94,extension)
		var twist=Basis(Vector3.UP,-.52*peel-help-.42*spread)*Basis(Vector3.RIGHT,(sway+spread)*(.06-.042*i))
		digits[i][0].transform=Transform3D(twist,pivot-twist*pivot)

func anchor(split: Node3D):
	# The cuff belongs to the patient (parent). Move only the intruder:
	# lead with the nails, roll the wrist over the edge, then close on skin.
	visible=extension>0.
	if not visible: return
	if extension>=1.:
		transform=Transform3D.IDENTITY
	else:
		var target: Transform3D=get_parent().global_transform
		var crawl=smoothstep(0.,.31,extension)
		var hook=smoothstep(.25,.59,extension)
		var close_in=smoothstep(.50,.94,extension)
		var wrist=split.to_global(Vector3(-.028*hook,.024+.134*hook,-.17+.163*crawl+.119*hook))
		wrist=wrist.lerp(target*WRIST,close_in)
		var palm=split.global_basis*Basis(Vector3.DOWN,Vector3.RIGHT,Vector3.BACK)
		var facing=palm.slerp(target.basis,smoothstep(.29,.91,extension))
		global_transform=Transform3D(facing,wrist-facing*WRIST)
	var delta=to_local(split.global_position)-WRIST
	var turn=Basis(Quaternion(Vector3.RIGHT,delta.normalized()))
	limb.transform=Transform3D(turn*Basis.from_scale(Vector3(delta.length()/.1,1,1)),WRIST)
	# A teammate's wrist can be over the far side of the plank. Route
	# the sleeve up and over its lip rather than straight through the wood.
	var behind=smoothstep(.0,.48,-split.to_local(to_global(WRIST)).z)
	var arc=Vector3(0,.05+.16*behind,.066+.16*behind)*smoothstep(.34,.69,extension)
	limb.material_override.set_shader_parameter("elbow_arc",limb.global_basis.inverse()*arc)
