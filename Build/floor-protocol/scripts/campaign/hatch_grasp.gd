extends Node3D
## Near-view hand. The palm follows the skinned arm, the other end of
## the forearm stays in the gap. No separate clock for the escape pose.
const SKIN=Color("78827c")
const COLD=Color("485157")
const JOINT=Color("574145")
const NAIL=Color("281f26")
const WRIST=Vector3(-.063,0,-.09)
const RING=9
var limb: MeshInstance3D
var vertices=0

func build(parent: Node3D):
	parent.add_child(self)
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Cross-sections in mm: centre, half width, depth, tint. Positive
	# Z is the side facing the player's eyes, Y runs towards their wrist.
	sweep(surface,[
		[WRIST*1000.,30.,24.,COLD],[Vector3(-30,0,-66),45.,23.,SKIN],
		[Vector3(4,0,-55),51.,20.,COLD],[Vector3(35,0,-42),42.,14.,COLD],
		[Vector3(43,0,-36),25.,3.,JOINT]])
	for i in 4:
		var y=-34.+i*23.
		var tip=[-8.,10.,19.,12.][i]
		var spread=[-8.,-5.,2.,9.][i]
		var root=Vector3(-39,y,-52)
		var end=Vector3(tip,y+spread,45.-i)
		sweep(surface,[
			[root,12.,14.,COLD],[Vector3(-52,y,-18),11.,12.,SKIN],
			[Vector3(-55,y,8),11.,11.,JOINT],[Vector3(-48,y,30),9.,10.,SKIN],
			[Vector3(-35,y+spread*.4,43),10.,11.,COLD],
			[Vector3(-18,y+spread*.7,48),8.,8.,SKIN],
			[end,7.,7.,JOINT],[end+Vector3(5,0,-4),5.,4.,COLD]])
		sweep(surface,[[end+Vector3(-9,0,6),5.,1.,NAIL],[end+Vector3(2,0,5),6.,3.,NAIL],
			[end+Vector3(11,1,-6),.4,.5,Color("30171b")]])
	sweep(surface,[[Vector3(17,22,-52),20.,20.,COLD],[Vector3(48,17,-30),17.,16.,SKIN],
		[Vector3(54,9,-5),13.,14.,JOINT],[Vector3(51,3,18),12.,12.,SKIN],
		[Vector3(41,-4,32),10.,9.,COLD],[Vector3(32,-6,36),5.,3.,NAIL]])
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true; mat.vertex_color_is_srgb=true
	mat.roughness=.9; mat.metallic_specular=.12; mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var hand=MeshInstance3D.new(); add_child(hand)
	hand.mesh=surface.commit(); hand.material_override=mat
	vertices=0
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	sweep(surface,[[Vector3.ZERO,26.,24.,COLD],[Vector3(14,-3,2),33.,29.,SKIN],
		[Vector3(26,-4,6),35.,29.,COLD],[Vector3(33,-8,4),39.,36.,JOINT],
		[Vector3(35,-9,4),40.,36.,COLD],[Vector3(57,-14,6),51.,43.,SKIN],
		[Vector3(65,-16,5),53.,48.,COLD],[Vector3(83,-11,4),44.,47.,NAIL],
		[Vector3(92,-7,2),50.,43.,Color("171315")],
		[Vector3(106,0,0),33.,37.,Color("08070b")]],true)
	limb=MeshInstance3D.new(); add_child(limb)
	limb.mesh=surface.commit(); limb.material_override=mat

func sweep(surface: SurfaceTool,rings: Array,parallel: bool=false):
	var start=vertices
	vertices+=rings.size()*RING
	for i in rings.size():
		var section=rings[i]
		# The connecting arm is stretched along X after generation. Keep
		# those rings parallel so the narrow folds cannot turn inside out.
		var axis: Vector3=Vector3.RIGHT if parallel else (rings[mini(i+1,rings.size()-1)][0]-rings[maxi(0,i-1)][0]).normalized()
		var front=axis.cross(Vector3.UP).normalized()
		var side=front.cross(axis)
		for j in RING:
			var a=TAU*j/RING
			var point: Vector3=section[0]+side*cos(a)*section[1]+front*sin(a)*section[2]
			surface.set_normal(side*cos(a)+front*sin(a))
			surface.set_color(section[3].darkened(.22 if j%3==0 else 0.))
			surface.add_vertex(point*.001)
			if i==0: continue
			var l=start+(i-1)*RING+j
			var r=start+(i-1)*RING+(j+1)%RING
			for index in [l,l+RING,r,r,l+RING,r+RING]: surface.add_index(index)

func anchor(gap: Vector3):
	var delta=to_local(gap)-WRIST
	var turn=Basis(Quaternion(Vector3.RIGHT,delta.normalized()))
	limb.transform=Transform3D(turn*Basis.from_scale(Vector3(delta.length()/.1,1,1)),WRIST)
