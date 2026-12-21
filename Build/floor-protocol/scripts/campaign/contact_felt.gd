extends RefCounted
## Penumbra directly below permanent assemblies. Keep the narrow occlusion
## at the feet when a renderer, flashlight or circuit has no shadow map.
## One transparent draw for a whole collection; never on a moving mesh.
var pigment=SurfaceTool.new()
var offset=0
const EDGES=20

func _init():
	pigment.begin(Mesh.PRIMITIVE_TRIANGLES)

func patch(at: Vector3,rx: float,rz: float,strength: float,square:=false):
	for ring in [Vector2(.26,1),Vector2(.54,.72),Vector2(.75,.26),Vector2(1,0)]:
		for i in EDGES:
			var a=TAU*i/EDGES
			var x=cos(a)
			var z=sin(a)
			var wide=ring.x*(pow(pow(x,6.)+pow(z,6.),-1./6.) if square else 1.)
			pigment.set_color(Color(0,0,0,ring.y*strength))
			pigment.add_vertex(at+Vector3(x*rx*wide,.0018,z*rz*wide))
	for i in EDGES:
		var p=offset+i; var q=offset+(i+1)%EDGES
		if i>0 and i<EDGES-1:
			pigment.add_index(offset); pigment.add_index(p); pigment.add_index(q)
		for k in 3:
			for index in [p,p+EDGES,q,q,p+EDGES,q+EDGES]: pigment.add_index(index)
			p+=EDGES; q+=EDGES
	offset+=EDGES*4

func lay(parent: Node3D,key: String,layer: int):
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo=true; m.cull_mode=BaseMaterial3D.CULL_DISABLED
	pigment.set_material(m)
	var sheet=MeshInstance3D.new(); sheet.name=key
	sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.layers=layer; sheet.mesh=pigment.commit()
	sheet.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	sheet.visibility_range_end=12.; sheet.visibility_range_end_margin=2.
	parent.add_child(sheet)
