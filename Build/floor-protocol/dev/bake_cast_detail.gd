extends SceneTree
## Offline refinement of the imported skin, not a second rig. All positions in
## the sculpt pass are in fitted, standing millimetres (+Z towards the viewer).
const Cast=preload("res://scripts/cast.gd")
const Library=preload("res://scripts/asset_library.gd")
const DIR="res://assets/cast_detail/"
# nose Y/Z, half-width and height scale; plate mouth centre X/Y and half pupil span.
const FACES={
	"29_Female":[1662,160,1.13,1.08,270,371,65],
	"23_Female_Doctor":[1665,132,.96,.94,775,378,66],
	"07":[1673,107,.97,1.04,1288,368,67],
	"03":[1659,78,.99,.94,273,888,66],
	"04":[1653,82,.99,.93,775,881,70],
	"30":[1665,152,1.,1.13,1289,886,71],
	"24_Female_Doctor":[1673,138,1.,.98,158,260,50],
	"17_Police":[1666,94,1.,1.,470,255,48],
	"08":[1676,107,.96,1.06,786,261,49],
	"35_Female":[1651,123,1.1,1.15,1104,260,47],
	"25_Doctor":[1653,82,1.,.93,161,559,51],
	"30_Female":[1650,153,1.12,1.,477,563,48],
	"09":[1673,119,1.02,1.08,787,557,48],
	"13":[1670,77,1.,1.,1100,541,54],
	"10":[1676,109,.96,1.04,161,873,48],
	"31":[1661,130,1.04,1.,470,878,46],
	"Male_34":[1583,204,1.24,1.19,787,865,48],
	"18_Police":[1653,82,1.,.93,1100,875,49],
	"Female_03":[1665,115,.96,.94,163,1196,48],
	"17_Female_Police":[1679,108,.96,1.,472,1201,49],
	"01":[1658,86,1.,.99,786,1194,48],
	"18_Female_Police":[1670,139,1.,.98,1100,1198,49],
}

var points: PackedVector3Array
var uv: PackedVector2Array
var influences: Array
var indices: PackedInt32Array
var edges: Dictionary
var face: Array
var tip: Vector3
var size: Vector3

func _initialize(): call_deferred("run")

func run():
	var stage=Node3D.new()
	root.add_child(stage)
	var library=Library.new()
	var count=0
	for entry in Cast.employees():
		var id=entry.key.get_file().trim_prefix("Character_")
		if not OS.get_cmdline_user_args().is_empty() and not id in OS.get_cmdline_user_args(): continue
		face=FACES.get(id,[])
		var model=library.instantiate(entry.key)
		stage.add_child(model)
		Cast.fit(model,entry.key)
		var meshes=model.find_children("*","MeshInstance3D",true,false)
		if meshes.size()!=1 or meshes[0].mesh.get_surface_count()!=1:
			push_error("Unexpected body topology "+id); quit(1); return
		var node=meshes[0]
		var rig=node.get_node(node.skeleton)
		var bone=node.skin.get_bind_bone(0)
		if bone<0: bone=rig.find_bone(node.skin.get_bind_name(0))
		var rest=rig.global_transform*rig.get_bone_global_pose(bone)*node.skin.get_bind_pose(0)
		var mesh=refine(node.mesh.surface_get_arrays(0),rest)
		if not face.is_empty():
			mesh.surface_set_material(0,material(id))
		if id in ["30","24_Female_Doctor"]: spectacles(mesh,node,rig,rest)
		var error=ResourceSaver.save(mesh,DIR+id+".res",ResourceSaver.FLAG_COMPRESS)
		if error!=OK: push_error("Failed to bake "+id); quit(1); return
		count+=1
		print(id," vertices=",points.size()," triangles=",indices.size()/3)
		model.free()
	print("BAKED_CAST ",count)
	quit()

func material(id: String) -> ShaderMaterial:
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/cast_detail.gdshader")
	var sheet=0 if FACES.keys().find(id)<6 else 1
	var plate=load(DIR+"plates_"+str(sheet)+".res")
	mat.set_shader_parameter("atlas",load("res://assets/library/cast/psx/textures/Character_"+id+".png"))
	mat.set_shader_parameter("plate",plate)
	if sheet==0:
		var cell=FACES.keys().find(id)
		mat.set_shader_parameter("tailoring",load(DIR+"plates_2.res"))
		mat.set_shader_parameter("panel",Vector4(256+cell%3*512,512*(cell/3),face[2],face[3]))
		mat.set_shader_parameter("collar",float(face[0]-[1550,1596,1612,1604,1572,1598][cell]))
	var dims=plate.get_size()
	var pitch=face[6]/32.5
	var row=512. if sheet==0 else 313.5
	var start=floorf(face[5]/row)*row
	mat.set_shader_parameter("registration",Vector4(face[4]/dims.x,(face[5]-30.*pitch)/dims.y,pitch/dims.x,-pitch/dims.y))
	mat.set_shader_parameter("vertical_bounds",Vector2(start+6,start+row-6)/dims.y)
	return mat

func refine(arr: Array,rest: Transform3D) -> ArrayMesh:
	points=arr[Mesh.ARRAY_VERTEX]
	uv=arr[Mesh.ARRAY_TEX_UV]
	indices=arr[Mesh.ARRAY_INDEX]
	influences=[]
	var stride=arr[Mesh.ARRAY_BONES].size()/points.size()
	for i in points.size():
		points[i]=(rest*points[i])*1000.
		var weights={}
		for j in stride:
			var w=arr[Mesh.ARRAY_WEIGHTS][i*stride+j]
			if w>0: weights[arr[Mesh.ARRAY_BONES][i*stride+j]]=w
		influences.append(weights)
	if not face.is_empty():
		tip=Vector3(0,face[0],face[1])
		size=Vector3(face[2],face[3],1)
	# Only the region around the face gets the two densest levels.
	for level in (4 if not face.is_empty() else 2):
		divide(level)
		relax(level)
	var projection=PackedVector2Array()
	var colors=PackedColorArray()
	var bones=PackedInt32Array()
	var weights=PackedFloat32Array()
	for i in points.size():
		if not face.is_empty():
			var p=(points[i]-tip)/size
			var x=absf(p.x)
			var front=smoothstep(-80,-45,p.z)*smoothstep(-80,-56,p.y)*(1.-smoothstep(84,122,p.y))
			var blend=front*(1.-smoothstep(37,77,x))
			points[i].z=lerpf(points[i].z,tip.z+profile(x,p.y),blend)
			projection.append(Vector2(p.x,p.y))
			var shade=.61+.39*smoothstep(-108,-52,p.y) if p.y>-125 else .61+.39*smoothstep(125,210,-p.y)
			var cloth=smoothstep(-15.,38.,points[i].z)*(1.-smoothstep(135.,205.,absf(points[i].x)))
			colors.append(Color(0,front*(1.-smoothstep(45,74,x)),shade,cloth))
		var inf=influences[i]
		var binds=inf.keys()
		binds.sort_custom(func(a,b): return inf[a]>inf[b])
		var total=0.
		for k in mini(8,binds.size()): total+=inf[binds[k]]
		for k in 8:
			bones.append(binds[k] if k<binds.size() else 0)
			weights.append(inf[binds[k]]/total if k<binds.size() else 0.)
	if not face.is_empty():
		relax(3)
	var normals=welded_normals()
	var inverse=rest.affine_inverse()
	for i in points.size():
		points[i]=inverse*(points[i]*.001)
		normals[i]=(inverse.basis*normals[i]).normalized()
	var out=[]
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX]=points
	out[Mesh.ARRAY_NORMAL]=normals
	out[Mesh.ARRAY_TEX_UV]=uv
	out[Mesh.ARRAY_INDEX]=indices
	out[Mesh.ARRAY_BONES]=bones
	out[Mesh.ARRAY_WEIGHTS]=weights
	if not face.is_empty():
		out[Mesh.ARRAY_TEX_UV2]=projection
		out[Mesh.ARRAY_COLOR]=colors
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,out,[],{},Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	return mesh

func bell(x: float,y: float) -> float:
	return exp(-x*x-y*y)

func profile(x: float,y: float) -> float:
	# Convex muzzle and cheek, paired orbital hollows, brow, bridge, alae,
	# philtrum and a double lip ridge. Keep the imported jaw below the chin.
	var z=-21.-.0062*x*x-.0013*y*y
	z+=5.*bell((x-36)/24.,(y-8)/20.)
	z-=8.*bell((x-32)/22.,(y-41)/13.)
	z+=3.*bell((x-32)/13.,(y-41)/6.)+4.*bell((x-27)/24.,(y-59)/10.)
	z+=11.*bell(x/11.,(y-19)/26.)+14.*bell(x/11.,y/10.)
	z+=7.*bell((x-13)/6.,(y+3)/6.)-2.5*bell((x-9)/4.,(y+8)/3.)
	z-=1.7*bell(x/3.,(y+16)/6.)
	z+=3.*bell(x/23.,(y+26)/15.)+3.*bell(x/20.,(y+26)/3.5)+4.*bell(x/18.,(y+35)/4.)
	z+=4.*bell(x/22.,(y+54)/11.)
	return z

func split(a: int,b: int,level: int) -> int:
	var p=(points[a]+points[b])*.5
	if level==1 and p.y<1500.: return -1
	if level>=2 and (p.y<tip.y-90. or p.z<tip.z-90. or absf(p.x)>95.): return -1
	var key=Vector2i(mini(a,b),maxi(a,b))
	if edges.has(key): return edges[key]
	var index=points.size()
	edges[key]=index
	points.append(p)
	uv.append((uv[a]+uv[b])*.5)
	var weights={}
	for v in [a,b]:
		for bone in influences[v]:
			weights[bone]=weights.get(bone,0.)+.5*influences[v][bone]
	influences.append(weights)
	return index

func divide(level: int):
	edges={}
	var old=indices
	indices=PackedInt32Array()
	for i in range(0,old.size(),3):
		var a=old[i]; var b=old[i+1]; var c=old[i+2]
		var u=split(a,b,level); var v=split(b,c,level); var w=split(c,a,level)
		if u<0 and v<0 and w<0: indices.append_array([a,b,c])
		elif u>=0 and v>=0 and w>=0: indices.append_array([a,u,w,u,b,v,w,v,c,u,v,w])
		else:
			# Rotate so u is split and w is not. Adjacent triangles share
			# the same edge decision even at a density transition.
			if u<0 and v>=0: indices.append_array(partial(b,c,a,v,w))
			elif w>=0: indices.append_array(partial(c,a,b,w,u))
			else: indices.append_array(partial(a,b,c,u,v))

func partial(a: int,b: int,c: int,u: int,v: int) -> PackedInt32Array:
	return PackedInt32Array([a,u,c,u,b,c]) if v<0 else PackedInt32Array([a,u,c,u,b,v,u,v,c])

func weld_key(p: Vector3) -> Vector3i:
	return Vector3i((p*100.).round())

func relax(level: int):
	var sums={}
	for i in range(0,indices.size(),3):
		var a=points[indices[i]]; var b=points[indices[i+1]]; var c=points[indices[i+2]]
		for v in [a,b,c]:
			var key=weld_key(v)
			var d=a+b+c-3.*v
			sums[key]=sums.get(key,Vector4.ZERO)+Vector4(d.x,d.y,d.z,2)
	for i in points.size():
		var p=points[i]
		if level>0 and p.y<1500: continue
		var d=sums[weld_key(p)]
		var strength=.58 if p.y>1560 else .30*smoothstep(5,75,p.y)
		points[i]+=Vector3(d.x,d.y,d.z)*strength/d.w

func welded_normals() -> PackedVector3Array:
	var sums={}
	for i in range(0,indices.size(),3):
		var a=points[indices[i]]; var b=points[indices[i+1]]; var c=points[indices[i+2]]
		var n=(c-a).cross(b-a).normalized()
		for p in [a,b,c]:
			var key=weld_key(p)
			sums[key]=sums.get(key,Vector3.ZERO)+n
	var result=PackedVector3Array()
	for p in points: result.append(sums[weld_key(p)].normalized())
	return result

# Thin wire frames follow the same head bind as the face; no loose props or
# per-frame tracking nodes. Units here are the same as the sculpt profile.
func spectacles(mesh: ArrayMesh,node: MeshInstance3D,rig: Skeleton3D,rest: Transform3D):
	var head=-1
	for i in node.skin.get_bind_count():
		var bone=node.skin.get_bind_bone(i)
		if bone<0: bone=rig.find_bone(node.skin.get_bind_name(i))
		if preload("res://scripts/actor_motion.gd").tag(rig.get_bone_name(bone))=="head":
			head=i; break
	assert(head>=0)
	var wire=SurfaceTool.new()
	wire.begin(Mesh.PRIMITIVE_TRIANGLES)
	wire.set_bones(PackedInt32Array([head,0,0,0]))
	wire.set_weights(PackedFloat32Array([1.,0.,0.,0.]))
	var inv=rest.affine_inverse()
	for side in [-1.,1.]:
		var rim=[]
		for i in 41:
			var t=i*TAU/40.
			rim.append(Vector3(side*(34.+25.*cos(t)),37.+18.*sin(t),-6.-4.*cos(t)))
		tube(wire,inv,rim,1.25)
		tube(wire,inv,[Vector3(side*59,39,-10),Vector3(side*70,40,-14),Vector3(side*79,42,-88),Vector3(side*78,39,-148),Vector3(side*75,22,-163)],1.6)
	tube(wire,inv,[Vector3(-10,42,-2),Vector3(-5,45,0),Vector3(5,45,0),Vector3(10,42,-2)],1.4)
	var metal=StandardMaterial3D.new()
	metal.albedo_color=Color("523b29")
	metal.metallic=.78; metal.roughness=.33; metal.cull_mode=BaseMaterial3D.CULL_DISABLED
	wire.set_material(metal)
	wire.commit(mesh)

func tube(wire: SurfaceTool,inv: Transform3D,path: Array,radius: float):
	var previous=[]
	for i in path.size():
		var tangent=(path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
		var axis=tangent.cross(Vector3.BACK if path.size()>5 else Vector3.UP).normalized()
		var ring=[]
		for j in 8:
			var normal=axis.rotated(tangent,j*TAU/8.)
			var p=tip+size*(path[i]+normal*radius+Vector3(0,8,-13))
			ring.append([inv*(p*.001),(inv.basis*normal).normalized()])
		if i>0:
			for j in 8:
				var k=(j+1)%8
				for v in [previous[j],ring[j],ring[k],previous[j],ring[k],previous[k]]:
					wire.set_normal(v[1]); wire.add_vertex(v[0])
		previous=ring
