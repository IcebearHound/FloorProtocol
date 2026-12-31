extends Node3D
## A single local instrument, rigidly attached to Hull (never to Wheel).
## The glass is a real recessed mesh, so the hands and rim occlude it.
const Cars=preload("res://scripts/campaign/road_models.gd")
const Face=preload("res://scripts/campaign/cluster_face.gd")
var panel: SubViewport
var face
var aperture: Vector2
var brow: Vector3

# In the two original bakes, proximity sorting included static instruments
# in the steering mesh. Exclude only complete clock triangles in hub space;
# never mutate the shared resource or the paint on other car instances.
static func separate_clocks(wheel: MeshInstance3D,klomp: bool):
	var data=wheel.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var keep=PackedInt32Array()
	for i in range(0,indices.size(),3):
		var clock=true
		for j in 3:
			var p=vertices[indices[i+j]]
			if klomp:
				clock=absf(absf(p.x)-.180)<.001 and p.y>.027 and p.z<-.020
			else:
				clock=p.z<-.015 and p.y<-.018
			if not clock: break
		if not clock:
			keep.append(indices[i]); keep.append(indices[i+1]); keep.append(indices[i+2])
	if keep.size()==indices.size(): return
	data[Mesh.ARRAY_INDEX]=keep
	var rim=ArrayMesh.new()
	rim.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	rim.surface_set_material(0,wheel.mesh.surface_get_material(0))
	wheel.mesh=rim

static func fit_column(v):
	if v.code in ["bwcklomp","frackcruiser91baero"]:
		separate_clocks(v.steering,v.code=="bwcklomp")
	var fit: Vector4=Cars.COCKPITS[v.code][1]
	if v.code!="elva":
		var stripe=1. if v.code in ["spagattishu","frackstampede","bwc360"] else 0.
		v.steering.set_instance_shader_parameter("grip_seam",Vector4(fit.w*.001,v.wheel_axis.y,v.wheel_axis.z,stripe))
	var extension=fit.z*.001
	if extension<=0.: return
	# Extend the column itself, not the camera's copy of the hands.
	# The remote pose and the local skin both reach this same pivot.
	v.steering.position.z+=extension
	var sleeve=CylinderMesh.new()
	sleeve.radial_segments=24; sleeve.rings=0
	sleeve.height=extension+.052
	sleeve.top_radius=.029; sleeve.bottom_radius=.039
	sleeve.material=finish(Color("25242a"),.17,.52)
	var post=piece(v.hull,"SteeringColumn",sleeve)
	post.position=v.steering.position-Vector3.BACK*(extension*.5+.016)
	post.rotation.x=PI*.5
	post.visibility_parent=v.steering.visibility_parent

static func finish(tint: Color,metal: float,rough: float) -> StandardMaterial3D:
	var mat=StandardMaterial3D.new()
	mat.albedo_color=tint; mat.metallic=metal; mat.roughness=rough
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	return mat

static func piece(parent: Node3D,title: String,mesh: Mesh) -> MeshInstance3D:
	var part=MeshInstance3D.new()
	part.name=title; part.mesh=mesh
	part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.set_meta("optical_only",true)
	parent.add_child(part)
	return part

func mount(v):
	name="DriverCluster"
	v.hull.add_child(self)
	var fit=Cars.COCKPITS[v.code]
	var glass: Vector4=fit[0]*.001
	position=Vector3(v.steering.position.x,glass.x,glass.y)
	rotation.x=-fit[1].x
	aperture=Vector2(glass.z,glass.w)
	brow=Vector3(0.,aperture.y*.5+.014,.008)
	var classic=v.code in ["spagattialfresco","spagattivongola","bwcdiligence","frackcruiser91baero","frackstampede"]
	var skirt=.024
	match v.code:
		"frackhearth": skirt=.110
		"frackstampede": skirt=.045
		"frackhomestead","frackwarden": skirt=.059
	panel=SubViewport.new()
	panel.size=Vector2i(1024,roundi(1024.*glass.w/glass.z))
	panel.disable_3d=true; panel.gui_disable_input=true
	panel.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(panel)
	face=Face.new()
	face.classic=classic
	panel.add_child(face)
	# A padded, overhanging hood, a satin reveal and a recessed glass
	# window. The lower return follows the dash, covering the old artwork.
	var shell=ArrayMesh.new()
	var back=contour(.009,-.077,skirt)
	var crest=contour(.013,.002,skirt)
	var lip=contour(.006,.006)
	var edge=contour(.003,.006)
	var window=contour(0.,0.)
	var coat=finish(Color("302521" if classic else "20212a"),.06,.68)
	var trim=finish(Color("dbc098" if classic else "aab8ca"),.72,.28)
	strip(shell,[back,crest,lip],coat)
	strip(shell,[lip,edge],trim)
	strip(shell,[edge,window],finish(Color("0b0c11"),.12,.37))
	piece(self,"Binnacle",shell).layers=2
	var dial=finish(Color.WHITE,0.,.2)
	dial.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	dial.albedo_texture=panel.get_texture()
	dial.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var lens=SurfaceTool.new()
	lens.begin(Mesh.PRIMITIVE_TRIANGLES)
	lens.set_material(dial)
	for i in window.size():
		for point in [Vector3.ZERO,window[(i+1)%window.size()],window[i]]:
			lens.set_normal(Vector3.BACK)
			lens.set_uv(Vector2(.5+point.x/glass.z,.5-point.y/glass.w))
			lens.add_vertex(point)
	piece(self,"Instruments",lens.commit()).layers=2

# Counterclockwise loops of matching vertices. Round the upper shoulders
# more than the lower corners and taper toward the windscreen.
func contour(margin: float,depth: float,skirt=0.) -> PackedVector3Array:
	var half=aperture*.5+Vector2.ONE*margin
	var out=PackedVector3Array()
	for corner in 4:
		var top=corner<2
		var side=1. if corner in [0,3] else -1.
		var radius=aperture.y*(.39 if top else .18)+margin
		var centre=Vector2(side*(half.x-radius),half.y-radius if top else -half.y+radius-skirt)
		for step in 9:
			var xy=centre+Vector2.from_angle((corner+step/8.)*PI*.5)*radius
			xy.x-=side*maxf(0.,xy.y)*.20
			out.append(Vector3(xy.x,xy.y,depth))
	return out

static func strip(mesh: ArrayMesh,rings: Array,material: Material):
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	for k in range(1,rings.size()):
		var outer=rings[k-1]; var inner=rings[k]
		for i in outer.size():
			var j=(i+1)%outer.size()
			surface.set_normal((outer[j]-outer[i]).cross(inner[i]-outer[i]).normalized())
			for point in [outer[i],inner[i],inner[j],outer[i],inner[j],outer[j]]:
				surface.add_vertex(point)
	surface.commit(mesh)

func refresh(chapter,v):
	if face.sample(v,chapter.rides.service.level(chapter,v)):
		panel.render_target_update_mode=SubViewport.UPDATE_ONCE
