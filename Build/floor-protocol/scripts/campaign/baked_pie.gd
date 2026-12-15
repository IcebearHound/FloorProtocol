extends RefCounted
## A 42 cm pie in the original serving frame. The palm supports the
## underside at x=.176, and the middle of each bite still reaches the lip.
## Only the mesh changes. Scene, mounting, seating and hand IK stay intact.
const SKIN=preload("res://assets/fieldwork/oven_pie.png")
const STEPS=14
const ARC=PI/4
# Radius, height, normal inclination in degrees (top -> over the blister
# -> underside), and printed radius. Fold the texture back over the rim.
const CRUST=[
	[.172,.033,-12.,.171],[.181,.042,-47.,.179],[.187,.052,-25.,.186],
	[.194,.055,5.,.192],[.201,.052,32.,.198],[.208,.042,69.,.203],
	[.209,.026,92.,.206],[.207,.011,123.,.202],[.198,.002,163.,.193],
	[.179,0.,180.,.19],
]
static var portions={}
var vertices=PackedVector3Array()
var normals=PackedVector3Array()
var uv=PackedVector2Array()
var shades=PackedColorArray()
var indices=PackedInt32Array()

static func portion(number: int,bitten: float) -> ArrayMesh:
	var key=Vector2(number,bitten)
	if not portions.has(key):
		portions[key]=new().bake(number,bitten)
	return portions[key]

func point(at: Vector3,normal: Vector3,tex: Vector2,tint=Color.WHITE) -> int:
	var i=vertices.size()
	vertices.append(at); normals.append(normal); uv.append(tex); shades.append(tint)
	return i

func triangle(a: int,b: int,c: int):
	var face=(vertices[b]-vertices[a]).cross(vertices[c]-vertices[a])
	if face.length_squared()<1.e-17: return
	indices.append(a)
	if face.dot(normals[a]+normals[b]+normals[c])<0:
		indices.append(b); indices.append(c)
	else:
		indices.append(c); indices.append(b)

func quad(a: int,b: int,c: int,d: int):
	triangle(a,b,c); triangle(a,c,d)

func rib(step: int,number: int,bitten: float) -> PackedInt32Array:
	var arc=ARC*(float(step)/STEPS-.5)
	var outward=Vector3(cos(arc),0,sin(arc))
	var theta=arc-number*ARC
	var direction=Vector2(cos(theta),sin(theta))
	var center=Vector2(.5,.5)
	# Small incisors, visible only after the first bite. Keep the contact
	# on axis, with two distinct scallops towards each cut edge.
	var left=absf(arc/ARC)*2.
	var cut=bitten
	if bitten>0.:
		cut+=.004*(1.-cos(left*TAU*2.))+.003*left
	var start=cut/cos(arc)
	var column=PackedInt32Array()
	for f in [0.,.29,.59,.83,1.]:
		var r=lerpf(start,.162,f)
		var h=.03+(.0017*sin(theta*11.+r*57.)+.001*cos(theta*28.-r*82.))*r*6.
		column.append(point(outward*r+Vector3.UP*h,Vector3.UP,center+direction*r*2.37))
	var puff=.0028*sin(19.*theta)+.0017*sin(7.*theta+.7)
	var radius=.0012*sin(13.*theta)+.0013*cos(7.*theta-.4)
	for ring in CRUST:
		var slope=deg_to_rad(ring[2])
		var normal=Vector3.UP*cos(slope)+outward*sin(slope)
		var h=ring[1]+puff*smoothstep(.005,.055,ring[1])
		var at=outward*(ring[0]+radius)+Vector3.UP*h
		column.append(point(at,normal,center+direction*ring[3]*2.37))
	# The corner of the albedo sheet is unprinted crumb.
	column.append(point(outward*.158,Vector3.DOWN,Vector2(.07,.07)+direction*.056,Color("d39c6a")))
	column.append(point(outward*start,Vector3.DOWN,Vector2(.07,.07)+direction*start*.35,Color("d39c6a")))
	return column

func crumb(i: int,normal: Vector3,mouth: bool) -> int:
	var pos=vertices[i]
	var u=(pos.z+.079)*.58 if mouth else pos.x*.48
	var tint=Color("b06643") if pos.y<.005 else Color("fff2d8") if pos.y<.026 else Color("f7a06c")
	return point(pos,normal,Vector2(.009+u,.011+pos.y*1.85),tint)

func cut_side(column: PackedInt32Array,direction: float):
	var wall=PackedInt32Array()
	var path=PackedVector2Array()
	var normal=Vector3(-sin(ARC*.5),0,direction*cos(ARC*.5))
	for index in column:
		var at=vertices[index]
		wall.append(crumb(index,normal,false)); path.append(Vector2(at.x,at.y))
	var triangles=Geometry2D.triangulate_polygon(path)
	for i in range(0,triangles.size(),3):
		triangle(wall[triangles[i]],wall[triangles[i+1]],wall[triangles[i+2]])

func bake(number: int,bitten: float) -> ArrayMesh:
	var previous=rib(0,number,bitten)
	cut_side(previous,-1.)
	for step in range(1,STEPS+1):
		var column=rib(step,number,bitten)
		for i in column.size()-1:
			quad(previous[i],column[i],column[i+1],previous[i+1])
		if bitten>0.:
			var normal=Vector3.UP.cross(vertices[previous[0]]-vertices[column[0]]).normalized()
			quad(crumb(previous[0],normal,true),crumb(column[0],normal,true),crumb(column[-1],normal,true),crumb(previous[-1],normal,true))
		previous=column
	cut_side(previous,1.)
	var skin=StandardMaterial3D.new()
	skin.albedo_texture=SKIN
	skin.vertex_color_use_as_albedo=true; skin.vertex_color_is_srgb=true
	skin.roughness=.59; skin.metallic_specular=.24
	skin.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var data=[]; data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices; data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_TEX_UV]=uv; data[Mesh.ARRAY_COLOR]=shades; data[Mesh.ARRAY_INDEX]=indices
	var pie=ArrayMesh.new()
	pie.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	pie.surface_set_material(0,skin)
	pie.set_meta("sealed_cuts",true)
	return pie
