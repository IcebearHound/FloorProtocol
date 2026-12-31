extends Node3D
## An ordinary clerk at the third-floor nurses' desk. No service, target,
## navigation obstacle or dialogue actor. All coordinates in metres, +Z
## down the gallery, with the existing work chair immediately behind.
const Staff=preload("res://scripts/staff_avatar.gd")
const Ground=preload("res://scripts/campaign/home_footprints.gd")
const PRINTS=preload("res://assets/neighborhood_life/effects.png")
const ROOM="Buildings/B01/HospitalUpper/Floor3/Clinic2013"
const POST="WardHandover"
const SKIN="cast/psx/Character_Male_36"
# Midpoint of the two fitted globes, in this portrait's lip_socket frame.
const EYE_OFFSET=Vector3(0.,.0754,-.0214)
const BED=Vector3(6.96,0,3.567)
var station: Node3D
var watch=VisibleOnScreenNotifier3D.new()
var bay=VisibleOnScreenNotifier3D.new()
var timer=Timer.new()
var scheduled=false
var staffed=false
var day_bay=false
var cloth: MeshInstance3D
var actor
var rig: Skeleton3D
var bones={}
var rest={}
var slip: MeshInstance3D
var page=Transform3D(Basis(Vector3.RIGHT,.785),Vector3(0,1.324,.382))
var hinge: Vector3
var tick=0.
var elapsed=0.
var greeting=0.
var following=0.
var leaving=0.
var ready_to_look=true
var turn=0.
var pitch=0.
var passer=Vector3.ZERO
var reading_close=false

func install(room: Node3D):
	name=POST
	station=room
	# Under the warm surveyed tube, facing the aisle beside the cool
	# terminal. Between the worktop (3.802) and chair edge (4.116).
	position=Vector3(.216,0,3.97)
	rotation.y=PI
	room.add_child(self)
	set_process(false)
	watch.aabb=AABB(Vector3(-.36,-.02,-.235),Vector3(.72,1.89,.81))
	add_child(watch)
	watch.screen_entered.connect(reconcile,CONNECT_DEFERRED)
	watch.screen_exited.connect(reconcile,CONNECT_DEFERRED)
	# The curtain and treatment room can occlude one but not the other.
	bay.position=transform.affine_inverse()*(BED+Vector3(.40,.89,.111))
	bay.aabb=AABB(Vector3(-.34,-.28,-.42),Vector3(.68,.56,.84))
	add_child(bay)
	bay.screen_entered.connect(reconcile,CONNECT_DEFERRED)
	bay.screen_exited.connect(reconcile,CONNECT_DEFERRED)
	timer.wait_time=.22
	timer.timeout.connect(reconcile)
	add_child(timer)

func shift(active: bool):
	if active==scheduled: return
	scheduled=active
	reconcile()

func on_deck() -> bool:
	var camera=get_viewport().get_camera_3d()
	if not camera: return false
	var at=station.to_local(camera.global_position)
	# The upper flight clears the aperture before a head at normal
	# walking height reaches floor zero. The deck below is 3.2 m down.
	return at.y>-1.18 and at.y<3.25 and absf(at.x)<14.2 and absf(at.z)<12.4

func reconcile():
	if not is_inside_tree(): return
	var here=on_deck()
	# A change in either direction takes effect only after a cut away.
	# Crossing the stairs is not a change in the roster.
	if not here or not watch.is_on_screen(): staffed=scheduled
	if not here or not bay.is_on_screen(): day_bay=scheduled
	if here and staffed:
		if not actor: fit()
	elif actor:
		actor.free()
		slip.free()
		actor=null
		slip=null
		rig=null
		bones.clear()
		rest.clear()
	if here and day_bay and not cloth: lay_throw()
	if cloth: cloth.visible=day_bay and here
	var in_frame=here and staffed and watch.is_on_screen()
	set_process(in_frame and get_viewport().get_camera_3d().global_position.distance_squared_to(global_position)<10.*10.)
	if not is_processing(): tick=0.
	if scheduled or staffed or day_bay:
		if timer.is_stopped(): timer.start()
	else: timer.stop()

func pose(id: int) -> Transform3D:
	return rig.global_transform*rig.get_bone_global_pose(id)

func joint(key: String) -> Transform3D:
	return global_transform.affine_inverse()*pose(bones[key])

func bend(key: String,offset: Basis):
	var parent=global_transform.affine_inverse()*pose(rig.get_bone_parent(bones[key]))
	var local: Basis=parent.basis.inverse()*offset*rest[key].basis
	rig.set_bone_pose_rotation(bones[key],local.orthonormalized().get_rotation_quaternion())

# Fit once. The clerk's two elbows share a hinge line. Hands, cuffs and
# register travel together about it; no per-frame two-link solve or mixer.
func grip(side: String,sign_x: float) -> Vector3:
	var upper=side+"arm"
	var lower=side+"forearm"
	var hand=side+"hand"
	var mirror=Basis.FLIP_X if sign_x<0. else Basis.IDENTITY
	# Thumb against the written face and four fingers under the corner.
	# Fitted on the tailored Male_36 skin, including its separate phalanges.
	var pinch=Basis(Vector3(-.078883,.081306,.993563),Vector3(.478628,-.871189,.109292),Vector3(.874467,.484168,.029807)).orthonormalized()
	var wrist=page*Vector3(sign_x*.127,-.221,-.00665)
	var palm=page.basis*mirror*pinch*mirror
	var start=joint(upper).origin
	var a: Vector3=rest[lower].origin-rest[upper].origin
	var b: Vector3=rest[hand].origin-rest[lower].origin
	var line=wrist-start
	var reach=line.length()
	var axis=line/reach
	var run=(a.length_squared()-b.length_squared()+reach*reach)/(2.*reach)
	var pole=Vector3(.59*sign_x,-.79,-1.)
	var elbow=start+axis*run+pole.slide(axis).normalized()*sqrt(maxf(0.,a.length_squared()-run*run))
	bend(upper,Basis(Quaternion(a.normalized(),(elbow-start).normalized())))
	bend(lower,Basis(Quaternion((palm*b).normalized(),(wrist-elbow).normalized()))*palm)
	bend(hand,palm)
	rest[lower]=joint(lower)
	return elbow

func fit():
	actor=Staff.new()
	actor.name="WardClerk"
	add_child(actor)
	actor.build_double(SKIN)
	actor.scale=Vector3.ONE*.968
	actor.position.y=.002
	rig=actor.skeleton
	for id in rig.get_bone_count():
		var tag=actor.Motion.tag(rig.get_bone_name(id))
		if tag=="": continue
		bones[tag]=id
		rest[tag]=global_transform.affine_inverse()*pose(id)
	bend("spine",Basis(Vector3.RIGHT,.149))
	hinge=(grip("left_",1.)+grip("right_",-1.))*.5
	var stock=QuadMesh.new()
	stock.size=Vector2(.278,.242)
	stock.subdivide_depth=8
	stock.subdivide_width=2
	var paper=ShaderMaterial.new()
	paper.shader=preload("res://shaders/clinic_handover.gdshader")
	paper.set_shader_parameter("prints",PRINTS)
	stock.material=paper
	slip=MeshInstance3D.new()
	slip.name="CarbonLeaf"
	slip.mesh=stock
	slip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(slip)
	var fittings=actor.find_children("*","MeshInstance3D",true,false)
	fittings.append(slip)
	for part in fittings:
		part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_end=23.
	plant()
	ready_to_look=true
	reading_close=false
	following=0.
	greeting=0.
	leaving=0.
	perform(0.,Vector3.ZERO)

func plant():
	var marks=Ground.new()
	marks.footprint(Vector3.ZERO,Vector3(.56,.074,.43),Ground.Moving.BODY)
	for side in ["left_","right_"]:
		var at=joint(side+"foot").origin
		at.y=0.
		marks.footprint(at+Vector3.BACK*.068,Vector3(.193,.067,.34),Ground.Moving.SOLE)
		marks.footprint(at,Vector3(.149,.06,.144),Ground.Moving.BODY)
		marks.footprint(at+Vector3.BACK*.153,Vector3(.18,.06,.158),Ground.Moving.BODY)
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=BoxMesh.new()
	batch.instance_count=marks.poses.size()
	for i in batch.instance_count:
		batch.set_instance_transform(i,marks.poses[i])
		batch.set_instance_custom_data(i,Color(float(marks.shapes[i])/3.,0.,0.))
	var shadow=ShaderMaterial.new()
	shadow.shader=Ground.Moving.CONTACT
	shadow.render_priority=preload("res://scripts/render_quality.gd").STREET_AIR_PRIORITY-2
	var contact=MultiMeshInstance3D.new()
	contact.name="ShoeContact"
	contact.multimesh=batch
	contact.transform=actor.transform.affine_inverse()
	contact.visibility_range_end=12.
	contact.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	Ground.fit(actor,contact,shadow,1)

func eye_frame() -> Transform3D:
	var mouth: Transform3D=actor.detailed_face.mesh.get_meta(&"lip_socket")
	return (joint("head")*mouth).translated_local(EYE_OFFSET)

func read_leaf(notice: float,side: float):
	var face: MeshInstance3D=actor.detailed_face
	var frame=eye_frame()
	# The paper turns with the elbows. Resolve the printed row and the
	# passer in head space, only rotating the eyes by the residual angle.
	var column=.044*sin(elapsed*2.37+.33)+.009*sin(elapsed*4.72)
	var row=-.016+.008*sin(elapsed*1.36)
	var line=slip.transform*Vector3(column,row,0.)
	var local=frame.affine_inverse()
	var mark=local*line
	var aim=mark.normalized().lerp(Vector3(-.13,-.08,1.).normalized(),side)
	var depth=lerpf(mark.length(),1.1,side)
	if notice>0.:
		var visitor=local*passer
		aim=aim.lerp(visitor.normalized(),notice)
		depth=lerpf(depth,visitor.length(),notice)
	aim=aim.lerp(Vector3(.12,-.08,1.),leaving).normalized()
	depth=lerpf(depth,1.2,leaving)
	var down=clampf(12.1*aim.y,-3.35,1.5)
	var lid=.028+.12*(1.-side)*(1.-notice)*(1.-leaving)+.039*maxf(0.,-down)
	# Vertex displacements run AFTER skinning. Carry the lash and lid
	# axes with the tilted skull rather than closing along the rig's Y.
	var axes=face.global_basis.inverse()*global_basis*frame.basis
	face.set_instance_shader_parameter(&"stare_right",axes.x.normalized())
	face.set_instance_shader_parameter(&"stare_up",axes.y.normalized())
	face.set_instance_shader_parameter(&"reader",Vector4(clampf(12.1*aim.x,-3.1,3.1),down,lid,.398/maxf(.29,depth)))

func perform(dt: float,eye: Vector3):
	elapsed+=dt
	var distance=Vector2(eye.x,eye.z).length()
	var passing=eye.z>.76 and distance<2.95 and absf(eye.x)<eye.z*1.06
	if distance>3.62 or eye.z<0.: ready_to_look=true
	if passing and ready_to_look:
		ready_to_look=false
		greeting=1.85
	greeting=maxf(0.,greeting-dt)
	if not passing: greeting=0.
	if greeting>0.:
		passer=eye
		turn=clampf(atan2(eye.x,eye.z),-.64,.64)
		pitch=clampf(atan2(1.61-eye.y,distance),-.17,.42)
	following=move_toward(following,1. if greeting>0. else 0.,dt*2.23)
	leaving=move_toward(leaving,0. if scheduled else 1.,dt*.96)
	var notice=smoothstep(0.,1.,following)
	var t=fposmod(elapsed,9.61)
	var side=smoothstep(5.12,5.94,t)*(1.-smoothstep(7.02,7.75,t))
	var dip=maxf(maxf(.72*side,notice),leaving)
	# Straighten slightly with the glance. Carry both elbows and the
	# leaf about the same spine pivot; the heels never leave the floor.
	var pivot: Vector3=rest.spine.origin
	var rise=Basis(Vector3.RIGHT,.005*sin(elapsed*1.41)-.036*dip)
	bend("spine",rise*Basis(Vector3.RIGHT,.149))
	var swing=Basis(Vector3.RIGHT,.214*dip+.015*sin(elapsed*1.81))
	for key in ["left_forearm","right_forearm"]: bend(key,rise*swing)
	var center=hinge+swing*(page.origin-hinge)
	slip.transform=Transform3D(rise*swing*page.basis,pivot+rise*(center-pivot))
	# Scan columns, compare with the chart rack, briefly acknowledge a
	# passer-by, then resume. At close turn back towards the terminal.
	var yaw=lerpf(.114*sin(elapsed*2.37),-.57,side)
	var tilt=lerpf(.712+.036*sin(elapsed*2.05),.318,side)
	yaw=lerpf(lerpf(yaw,turn,notice),.51,leaving)
	tilt=lerpf(lerpf(tilt,pitch,notice),.41,leaving)
	var gaze=Basis.from_euler(Vector3(tilt,yaw,.026*sin(elapsed*1.63)))
	bend("neck",Basis.IDENTITY.slerp(gaze,.43))
	bend("head",gaze)
	if actor.detailed_face:
		actor.clock+=dt
		actor.animate_eyes()
		if distance<4.:
			read_leaf(notice,side)
			reading_close=true
		elif reading_close:
			actor.detailed_face.set_instance_shader_parameter(&"reader",Vector4.ZERO)
			reading_close=false

func _process(delta: float):
	if not on_deck():
		set_process(false)
		return
	tick+=delta
	if tick<1./24.: return
	perform(minf(tick,.094),to_local(get_viewport().get_camera_3d().global_position))
	tick=0.

# The family's checked wrap follows the *actual* knitted edge of 13. Match
# the 20 x 20 seam grid and triangle diagonals from ward.py, not the steel
# frame's bounds. Keep the shared coverlets (including 18 / 06) immutable.
func lay_throw():
	var linen: MeshInstance3D=station.get_node("inpatient_Art_coverlet")
	var arrays=linen.mesh.surface_get_arrays(0)
	var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var seam={}
	for i in points.size():
		if absf(points[i].x-BED.x)>.66 or absf(points[i].z-BED.z)>1.1: continue
		var knot=Vector2i((uv[i]*20.).round())-Vector2i(12,3)
		if Rect2i(0,0,9,8).has_point(knot): seam[knot]=points[i]
	if seam.size()!=72:
		push_error("B01: coverlet 13 seam changed")
		return
	var tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top=PackedVector3Array()
	var print_uv=PackedVector2Array()
	for y in 8:
		for x in 9:
			var edge=x==0 or x==8 or y==0 or y==7
			# The last two spans roll over the edge and hang vertically.
			var width: float=[.0,.081,.163,.244,.325,.406,.487,.64,1.][x]
			var height=.007 if edge else .017+.009*sin(x*1.76+y*.85)
			var at: Vector3=seam[Vector2i(x,y)]
			at.y+=height
			at.x+=smoothstep(5.,8.,x)*(.018+.006*cos(y*2.1))
			var tile=Vector2(.342,.342)+.316*Vector2(width,y/7.)
			top.append(at-BED)
			print_uv.append(tile)
			tool.set_uv(tile)
			tool.set_color(Color(.52,.443,.407) if edge else Color.WHITE)
			tool.add_vertex(at-BED)
	# Turn the bound edge down onto the bed, including the hanging side.
	var hem=range(9)+range(17,72,9)+range(70,62,-1)+range(54,0,-9)
	for k in hem:
		var base: Vector3=seam[Vector2i(k%9,int(k/9))]-BED
		for depth in [0.,.93]:
			tool.set_uv(print_uv[k])
			tool.set_color(Color(.36,.282,.241) if depth==0. else Color(.126,.109,.094))
			tool.add_vertex(top[k].lerp(base,depth))
	for y in 7:
		for x in 8:
			var k=y*9+x
			for corner in [0,1,9,1,10,9]: tool.add_index(k+corner)
	for i in hem.size():
		var a=72+2*i
		var b=72+2*((i+1)%hem.size())
		for index in [a,a+1,b,b,a+1,b+1]: tool.add_index(index)
	tool.generate_normals()
	cloth=MeshInstance3D.new()
	cloth.name="FamilyWrap13"
	cloth.mesh=tool.commit()
	cloth.transform=transform.affine_inverse()*Transform3D(Basis.IDENTITY,BED)
	cloth.material_override=linen.material_override.duplicate()
	cloth.material_override.set_shader_parameter("plate",PRINTS)
	cloth.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloth.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	cloth.visibility_range_end=19.
	add_child(cloth)
