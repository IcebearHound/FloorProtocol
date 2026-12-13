extends RefCounted
## Authored in the same 100 px / unit frame as the interactive glass.
## One indexed surface for all static hardware, one independent OLED.
const GRAPHITE=Color("38414b")
const GLASS=Color("0b101b")
const CUT=Color("c6bcae")
const DARK=Color("05060a")
const EDGE=Color("837f79")
const STEEL=Color("726e69")
const OPTIC=Color("173355")
var points=PackedVector3Array()
var normals=PackedVector3Array()
var colors=PackedColorArray()
var faces=PackedInt32Array()

func build(parent: Node3D):
	# Bead-blasted sidewall, bright machined line, gasket, glass and back.
	shell(Vector3(0,0,.028),5.22,8.39,.603,.292,.056,STEEL)
	shell(Vector3(0,0,.148),5.207,8.376,.594,.051,.023,CUT)
	shell(Vector3(0,0,.175),5.135,8.304,.568,.062,.023,Color("24252a"))
	shell(Vector3(0,0,.202),5.066,8.235,.539,.054,.026,GLASS)
	shell(Vector3(0,0,-.104),5.13,8.30,.56,.037,.017,GRAPHITE)
	# Tiny speaker grille in the lip, not a painted slot across the display.
	shell(Vector3(0,4.033,.231),1.04,.058,.029,.009,.003,DARK)
	for i in 19: dot(Vector3(-.45+.05*i,4.033,.238),.021,.004,EDGE)
	for side in [-1,1]:
		var flank=Basis(Vector3.UP,side*PI*.5)
		for y in [-3.25,3.25]:
			shell(Vector3(2.608*side,y,.028),.244,.064,.013,.009,.004,Color("272830"),flank)
		for y in ([2.91,2.05,1.18] if side<0 else [1.93]):
			var length=.39 if y>2.5 else (.91 if side>0 else .68)
			shell(Vector3(2.613*side,y,0),.194,length+.044,.089,.035,.016,DARK,flank)
			shell(Vector3(2.642*side,y,0),.159,length,.076,.09,.027,Color("e37839") if y>2.5 else EDGE,flank)
	var bottom=Basis(Vector3.RIGHT,PI*.5)
	shell(Vector3(0,-4.195,0),.68,.162,.079,.017,.008,DARK,bottom)
	shell(Vector3(0,-4.206,0),.52,.038,.014,.01,.004,EDGE,bottom)
	for side in [-1,1]:
		for i in 6: dot(Vector3(side*(.71+.171*i),-4.195,0),.086,.014,DARK,bottom)
	# Aperture and sensor remain in register with the in-world selfie camera.
	shell(Vector3(0,3.54,.256),1.32,.36,.179,.025,.01,DARK)
	dot(Vector3(.48,3.54,.282),.168,.034,GRAPHITE)
	dot(Vector3(.48,3.54,.303),.128,.022,OPTIC)
	dot(Vector3(.48,3.54,.317),.079,.007,DARK)
	dot(Vector3(.465,3.557,.323),.026,.005,Color("acc8fa"))
	dot(Vector3(-.47,3.54,.277),.072,.014,GLASS)
	build_optics()
	var arrays=[]; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points; arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors; arrays[Mesh.ARRAY_INDEX]=faces
	var metal=MeshInstance3D.new(); metal.name="HandsetFrame"
	var mesh=ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	metal.mesh=mesh
	var finish=ShaderMaterial.new(); finish.shader=preload("res://scripts/campaign/handset_finish.gdshader")
	metal.material_override=finish; parent.add_child(metal)
	var display=MeshInstance3D.new(); display.name="HandsetOLED"
	var panel=QuadMesh.new(); panel.size=Vector2(4.84,7.90)
	display.mesh=panel; display.position.z=.246; parent.add_child(display)
	var ink=ShaderMaterial.new(); ink.shader=preload("res://scripts/campaign/handset_display.gdshader")
	ink.resource_local_to_scene=true
	display.material_override=ink; display.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func build_optics():
	var rear=Basis(Vector3.UP,PI)
	var island_start=points.size()
	shell(Vector3(1.065,2.67,-.228),2.51,2.50,.69,.148,.063,Color("525762"),rear)
	shell(Vector3(1.065,2.67,-.304),2.392,2.382,.64,.046,.022,Color("232831"),rear)
	for xy in [Vector2(1.635,3.245),Vector2(1.635,2.098),Vector2(.52,2.67)]:
		var o=Vector3(xy.x,xy.y,0)
		for layer in [[.353,1.083,.131,Color("757778")],[.42,1.024,.079,CUT],[.459,.936,.04,DARK],[.481,.754,.028,Color("272933")],[.496,.67,.014,Color("101c2d")],[.507,.514,.014,OPTIC],[.516,.42,.009,GLASS],[.522,.293,.005,DARK]]:
			dot(o+Vector3(0,0,-layer[0]),layer[1],layer[2],layer[3],rear)
		dot(o+Vector3(.098,.105,-.53),.079,.009,Color("89a9d7"),rear)
		dot(o+Vector3(-.144,-.13,-.53),.04,.012,Color("af80ba"),rear)
	dot(Vector3(.52,3.505,-.343),.364,.041,EDGE,rear)
	dot(Vector3(.52,3.505,-.369),.293,.017,Color("f4e4bb"),rear)
	dot(Vector3(.52,1.858,-.34),.364,.035,GLASS,rear)
	dot(Vector3(.855,1.88,-.34),.082,.032,DARK,rear)
	# Leave the centre clear for the charging puck. At 25 mm per unit
	# the island starts beyond its 52 mm raised collar.
	for i in range(island_start,points.size()):
		var v=points[i]
		points[i]=Vector3(1.325+.747*(v.x-1.065),3.05+.747*(v.y-2.67),v.z*.55)
		normals[i]=(normals[i]/Vector3(.747,.747,.55)).normalized()
	# Embossed twin rings echo the mark under the thirteenth bowl.
	for d in [.695,.425]:
		dot(Vector3(0,-.13,-.124 if d>.5 else -.128),d,.002,EDGE,rear)
		dot(Vector3(0,-.13,-.126 if d>.5 else -.13),d-.067,.002,GRAPHITE,rear)

func dot(center: Vector3,diameter: float,depth: float,color: Color,axis=Basis.IDENTITY):
	shell(center,diameter,diameter,diameter*.5,depth,minf(depth*.42,diameter*.14),color,axis)

func vertex(point: Vector3,n: Vector3,tint: Color):
	points.append(point); normals.append(n); colors.append(tint)

func shell(center: Vector3,w: float,h: float,r: float,depth: float,bevel: float,tint: Color,axis=Basis.IDENTITY):
	var rays=[]; var centers=[]
	var steps=12 if r>.28 else (5 if r>.05 else 3)
	var circle=is_equal_approx(w,2.*r) and is_equal_approx(h,2.*r)
	for quadrant in 4:
		var origin=Vector2(1. if quadrant in [0,3] else -1.,1. if quadrant<2 else -1.)*(Vector2(w,h)*.5-Vector2.ONE*r)
		for i in (steps if circle else steps+1):
			var angle=(quadrant+float(i)/steps)*PI*.5
			centers.append(origin); rays.append(Vector2(cos(angle),sin(angle)))
	var count=rays.size()
	var base=points.size()
	var half=depth*.5
	var profile=[-PI*.5,-.78,0.,0.,.78,PI*.5] if r>.25 else [-PI*.5,0.,0.,PI*.5]
	for row in profile.size():
		var a=profile[row]
		var z=(-1 if row<profile.size()/2 else 1)*(half-bevel)+sin(a)*bevel
		for j in count:
			var at=centers[j]+rays[j]*(r-bevel*(1.-cos(a)))
			var n=Vector3(rays[j].x*cos(a),rays[j].y*cos(a),sin(a))
			vertex(center+axis*Vector3(at.x,at.y,z),axis*n,tint)
			if row==0: continue
			var left=base+(row-1)*count+j
			var right=base+(row-1)*count+(j+1)%count
			faces.append_array(PackedInt32Array([left,left+count,right,right,left+count,right+count]))
	var back=points.size()
	vertex(center+axis*Vector3.FORWARD*half,axis*Vector3.FORWARD,tint)
	vertex(center+axis*Vector3.BACK*half,axis*Vector3.BACK,tint)
	var front=base+(profile.size()-1)*count
	for j in count:
		var next=(j+1)%count
		faces.append_array(PackedInt32Array([back,base+j,base+next,back+1,front+next,front+j]))
