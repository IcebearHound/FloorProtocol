extends "res://scripts/campaign/field_hardware.gd"
## Wrist, nail beds and a cuff caught in the opening. Each finger pivots
## at the heel of the palm; the arm stays rooted in the actual split.
const SKIN=Color("99a599")
const COLD=Color("586576")
const JOINT=Color("80585d")
const NAIL=Color("35222b")
const WRIST=Vector3(-.063,0,-.09)
const RING=16
var limb: MeshInstance3D
var digits=[]
var spacer: Node3D
var shoulder: Node3D
var vertices=0

func build(parent: Node3D):
	parent.add_child(self)
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true; mat.vertex_color_is_srgb=true
	mat.roughness=.51; mat.metallic_specular=.33; mat.cull_mode=BaseMaterial3D.CULL_DISABLED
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
		var tip=[-8.,10.,19.,12.][i]
		var spread=[-8.,-4.,2.,10.][i]
		var heel=Vector3(-39,y,-52)
		var end=Vector3(tip,y+spread,46.-i)
		var knuckle=Vector3(-35,y+spread*.4,43)
		sweep(surface,[
			[heel,12.,14.,COLD],[Vector3(-52,y,-18),11.,12.,SKIN],
			[Vector3(-55,y,8),11.,11.,JOINT],[Vector3(-48,y,30),8.,9.,SKIN],
			[knuckle+Vector3(-6,0,-5),10.,11.,COLD],[knuckle,11.,12.,SKIN],
			[knuckle+Vector3(4,0,2),10.,10.,JOINT],[knuckle+Vector3(6,0,3),9.,10.,COLD],
			[knuckle.lerp(end,.54)+Vector3(0,0,5),7.,8.,SKIN],
			[end+Vector3(-11,0,3),8.8,9.5,JOINT],[end+Vector3(-8,0,3),8.,8.4,SKIN],
			[end,7.,7.,JOINT],[end+Vector3(5,0,-4),5.,4.,NAIL]])
		sweep(surface,[[end+Vector3(-10,0,10),4.,1.,JOINT],[end+Vector3(-7,0,11),6.,1.6,NAIL],
			[end+Vector3(1,0,8),6.,2.8,Color("443034")],[end+Vector3(9,1,0),4.,2.,Color("24171a")],
			[end+Vector3(13+i,2,-10),.3,.5,Color("7f493c")]])
		var digit=part(surface,mat)
		digits.append([digit,heel*.001])
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Bow and ridges run along the connecting arm rather than the camera.
	# The torn sleeve darkens into the gap, not into a visible flat cap.
	var cloth=Color("292532")
	sweep(surface,[[Vector3(-1,0,0),29.,26.,COLD],[Vector3(4,-3,4),32.,30.,SKIN],
		[Vector3(8,-5,7),29.,27.,JOINT],[Vector3(10,-6,8),31.,28.,SKIN],
		[Vector3(14,-9,11),29.,25.,COLD],[Vector3(20,-13,16),31.,27.,SKIN],
		[Vector3(31,-19,23),35.,30.,COLD],[Vector3(44,-22,30),41.,34.,SKIN],
		[Vector3(51,-22,32),46.,40.,COLD],[Vector3(61,-19,31),50.,43.,JOINT],
		[Vector3(64,-18,30),51.,43.,Color("31222e")],[Vector3(65,-17,29),58.,52.,cloth],
		[Vector3(68,-15,26),60.,54.,Color("504353")],[Vector3(72,-13,21),54.,46.,cloth],
		[Vector3(74,-12,19),58.,49.,Color("40333c")],[Vector3(80,-7,12),57.,50.,cloth],
		[Vector3(92,-2,3),52.,46.,Color("16111c")],[Vector3(106,0,0),38.,37.,Color("08070b")]],true)
	limb=part(surface,mat)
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

func sweep(surface: SurfaceTool,rings: Array,parallel: bool=false):
	var start=vertices
	# Extra sections interpolate the creases without faceted fingers.
	var steps=3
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
			var radius=1.+(.066*ridge+.032*fold if parallel else .026*ridge)
			var point=center+(side*cos(angle)*width+front*sin(angle)*depth)*radius
			if parallel and center.x>61.: point.x+=fold*1.65
			var mottling=sin(j*17.5+i*6.7)*cos(j*1.34-i*.54)
			surface.set_normal((side*cos(angle)*depth+front*sin(angle)*width).normalized())
			surface.set_color(tint.darkened(clampf(.17-.15*ridge+.13*mottling,0.,.5)))
			surface.add_vertex(point*.001)
			if i==0: continue
			var l=start+(i-1)*RING+j
			var r=start+(i-1)*RING+(j+1)%RING
			for index in [l,l+RING,r,r,l+RING,r+RING]: surface.add_index(index)

# Both sides use the same measured effort, including pauses and slipping.
func loosen(escape: Dictionary):
	var effort=float(escape.get("phase",0))+float(escape.get("progress",0))/1.5
	spacer.visible=escape.get("tool_spent",false)
	var help=.22 if escape.get("support","")=="tool" else .10 if spacer.visible else 0.
	spacer.rotation.y=-help
	for i in digits.size():
		var pivot: Vector3=digits[i][1]
		var start=2.55-.61*i
		var peel=smoothstep(start,start+.69,effort)
		var twist=Basis(Vector3.UP,-.52*peel-help)
		digits[i][0].transform=Transform3D(twist,pivot-twist*pivot)

func anchor(gap: Vector3):
	var delta=to_local(gap)-WRIST
	var turn=Basis(Quaternion(Vector3.RIGHT,delta.normalized()))
	limb.transform=Transform3D(turn*Basis.from_scale(Vector3(delta.length()/.1,1,1)),WRIST)
