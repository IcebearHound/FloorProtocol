extends Node3D
## One fitted sheet and one rail batch for the whole ward. Fit only original
## panes at ground level, not the pharmacy partitions or the treatment bays.
const Iron=preload("res://scripts/campaign/residential_mesh.gd")
const ENDS=Color("53665c")
const ROD=Color("a7aea3")
const DROP=.096
const DEPTH=.161
var panes=[]
var count=0

func mount(map: Node3D):
	var house=map.get_node_or_null("Buildings/B01")
	if not house or house.has_node("WardRails"):
		queue_free()
		return
	name="WardRails"; house.add_child(self)
	var iron=Iron.new()
	var sheets=SurfaceTool.new()
	sheets.begin(Mesh.PRIMITIVE_TRIANGLES)
	var local=global_transform.affine_inverse()
	var corners_by_mesh={}
	for piece in map.get_meta("transparent_building_windows",[]):
		if not str(piece.path).begins_with("Buildings/B01/"): continue
		var pane=map.get_node_or_null(piece.path) as MeshInstance3D
		if not pane or not pane.mesh: continue
		var pose=local*pane.global_transform
		if not corners_by_mesh.has(pane.mesh):
			corners_by_mesh[pane.mesh]=pane.mesh.surface_get_arrays(piece.surface)[Mesh.ARRAY_VERTEX]
		var corners=corners_by_mesh[pane.mesh]
		var bounds=AABB(pose*corners[0],Vector3.ZERO)
		for q in corners: bounds=bounds.expand(pose*q)
		var at=bounds.get_center()
		if at.y>2.4: continue
		var z_wall=bounds.size.x>bounds.size.z
		var outward=Vector3.BACK*signf(at.z) if z_wall else Vector3.RIGHT*signf(at.x)
		var frame=Transform3D(Basis(Vector3.UP.cross(outward),Vector3.UP,outward),at)
		var width=maxf(bounds.size.x,bounds.size.z)
		var height=bounds.size.y
		iron.pose=frame
		panes.append([frame,width,height,pane])
		# The rear corner piers stand in front of the outermost strip of
		# these two panes. Shorten the track only; glass and palm stay put.
		if at.z< -9.9 and absf(at.x)>10.8:
			iron.pose.origin.x-=.15*signf(at.x)
			width-=.3
		hang(sheets,iron,width,height,panes.size())
	if panes.is_empty():
		queue_free()
		return
	var cloth=ShaderMaterial.new()
	cloth.shader=preload("res://shaders/ward_veil.gdshader")
	cloth.set_shader_parameter("roll",preload("res://assets/fieldwork/clinic_linen.png"))
	sheets.set_material(cloth)
	var panels=MeshInstance3D.new()
	panels.name="Screens"; panels.mesh=sheets.commit()
	add_child(panels)
	for node in [iron.mount(self,"Runners"),panels]:
		node.set_meta("optical_only",true)
		# Match WardSills. DistantWard must cover the openings before the
		# curtain drops out, even at the far end of its 49 +/- 5 m blend.
		node.visibility_range_end=64.
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func hang(st: SurfaceTool,iron,width: float,height: float,index: int):
	var rail=Vector3(0,height*.5+.037,-DEPTH)
	var reach=width*.5+.021
	iron.rod(rail-Vector3.RIGHT*reach,rail+Vector3.RIGHT*reach,.011,ROD)
	var seed_angle=sin(index*7.62)
	for side in [-1.,1.]:
		var end=rail+Vector3.RIGHT*side*(reach-.011)
		iron.box(end+Vector3.BACK*.032,Vector3(.036,.059,.093),ENDS,Iron.METAL)
		# Keep gaps of different widths. Both pieces still have the same
		# number of pleats as they gather around the rail's stops.
		var fraction=.29+.121*seed_angle+side*.071*cos(index*8.17)
		var length=width*fraction
		var centre=side*(width-length)*.5
		var folds=maxi(4,roundi(width*3.3))
		var tone=.48+.37*sin(index*1.96)
		var start=count
		var across=folds*10
		var top=rail+Vector3(centre,-DROP,0)
		for i in across+1:
			var cut=float(i)/across-.5
			var phase=TAU*i*.1
			var rib=Vector3(cut*length,0,.023*cos(phase))
			if i%10==0:
				iron.rod(top+rib,Vector3(top.x+rib.x,rail.y,rail.z),.0046,ROD,Iron.METAL,6)
				iron.box(top+rib,Vector3(.021,.027,.011),ENDS,Iron.METAL)
			var normal=Vector3(.023*TAU*folds*sin(phase),0,length).normalized()
			for j in 4:
				var down=j/3.
				var drift=.012*sin(cut*6.+index+side)*down
				var vertex=top+rib+Vector3(drift,-(height-.075+drift*.4)*down,drift)
				st.set_normal(iron.pose.basis*normal)
				st.set_color(Color(tone,.5+.5*cos(phase),1. if length>.47 and side<0. else 0.))
				st.set_uv(Vector2(cut*width*.53,down*(height-.075)))
				st.set_uv2(Vector2((.5-absf(cut))*width*.53,down))
				st.add_vertex(iron.pose*vertex)
				if j<3 and i<across:
					var k=start+i*4+j
					for a in [k,k+4,k+1,k+1,k+4,k+5]: st.add_index(a)
				count+=1

# Only the second double can leave a mark. The pane itself still uses the
# original shared glass, has the same collisions and occludes normally.
func impression(at: Vector3) -> MeshInstance3D:
	var best=2.5
	var place: Transform3D
	var point=to_local(at+Vector3.UP*1.62)
	for row in panes:
		var frame: Transform3D=row[0]
		var offset=frame.affine_inverse()*point
		if offset.z<0.: continue
		var span=row[1]*.5-.19
		var contact=Vector3(clampf(offset.x,-span,span),clampf(offset.y,.19-row[2]*.5,row[2]*.5-.19),.005)
		var gap=offset.distance_to(contact)
		if gap>=best: continue
		best=gap; place=frame.translated_local(contact)
	if best>=2.5: return null
	var film=ShaderMaterial.new()
	film.shader=preload("res://shaders/ward_breath.gdshader")
	film.set_shader_parameter("print_tex",preload("res://assets/fieldwork/behind_glass.png"))
	film.set_shader_parameter("mist",preload("res://assets/fieldwork/carriage_condensation.png"))
	film.render_priority=2
	var spot=MeshInstance3D.new(); spot.name="ColdPalm"
	spot.mesh=QuadMesh.new(); spot.mesh.size=Vector2(.329,.413)
	spot.transform=place.rotated_local(Vector3.BACK,-.19)
	spot.mesh.material=film
	spot.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spot.set_meta("optical_only",true)
	add_child(spot)
	return spot
