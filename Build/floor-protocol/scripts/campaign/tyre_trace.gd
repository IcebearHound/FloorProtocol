extends MultiMeshInstance3D
## Two tread ribbons, one draw and a bounded ring. A stationary or distant
## car never allocates this node. No physics, replication or save entries.
const LIMIT=224
var last=[Vector3.INF,Vector3.INF]
var cursor=0
var age=0.
var ink=StandardMaterial3D.new()

func attach(body: Node3D):
	name="TyreTraces"
	top_level=true
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	visibility_range_end=36.; visibility_range_end_margin=3.
	set_meta("optical_only",true)
	var plane=PlaneMesh.new(); plane.size=Vector2.ONE
	var patch=GradientTexture2D.new()
	patch.width=64; patch.height=4; patch.fill_to=Vector2.RIGHT
	patch.gradient=Gradient.new()
	patch.gradient.offsets=PackedFloat32Array([0.,.12,.27,.32,.37,.66,.71,.76,.91,1.])
	var colors=PackedColorArray()
	for a in [0.,.91,.84,.41,.86,.91,.52,.87,.93,0.]: colors.append(Color(1.,1.,1.,a))
	patch.gradient.colors=colors
	ink.albedo_texture=patch
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.vertex_color_use_as_albedo=true
	ink.albedo_color=Color("111416")
	plane.material=ink
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_colors=true
	multimesh.mesh=plane
	multimesh.instance_count=LIMIT
	multimesh.visible_instance_count=0
	body.add_child(self)
	global_position=body.global_position
	set_process(false)

func sample(v,strength: float):
	if strength<=.015:
		last.fill(Vector3.INF); return
	var ax=v.spec.axles
	var up=v.frame.basis.y
	for i in 2:
		var point=v.frame*Vector3(ax.x*(-1. if i==0 else 1.),v.shocks[2+i]+.009,ax.w)
		var start=last[i]
		if not start.is_finite() or start.distance_squared_to(point)>2.25:
			last[i]=point; continue
		var run=point-start
		if run.length_squared()<.026: continue
		var axis=run.normalized()
		var across=up.cross(axis).normalized()
		var surface=Basis(across*.202,axis.cross(across),axis*(run.length()+.021))
		multimesh.set_instance_transform(cursor,Transform3D(surface,(point+start)*.5-global_position))
		multimesh.set_instance_color(cursor,Color(1.,1.,1.,.38*strength))
		if multimesh.visible_instance_count<LIMIT: multimesh.visible_instance_count+=1
		cursor=(cursor+1)%LIMIT
		last[i]=point
	if age>4.: ink.albedo_color.a=1.
	age=0.; set_process(true)

func _process(dt):
	age+=dt
	if age<4.: return
	ink.albedo_color.a=1.-smoothstep(4.,6.5,age)
	if age>=6.5:
		multimesh.visible_instance_count=0; cursor=0
		last.fill(Vector3.INF); set_process(false)
