extends RefCounted
## The west pane belongs to A02, not the breakable patio doors. All motion
## is evaluated from the host's four-second clock, including after a load.
const Breath=preload("res://shaders/window_breath.gdshader")
# Posed Character_07 coordinates, not the sideways imported bind box.
const NOSE=Vector3(0,1.655613,.090831)
const EYE=Vector3(.033393,1.689388,.052803)
const SIZE=Vector3(7.,5.5,6.)
const FILM=Vector2(.998,.768)
var face
var rest: Transform3D
var mist: MeshInstance3D
var trace: MeshInstance3D
var street: SpotLight3D
var pane: Vector3
var showing=false
var portrait=-1
var original: Material
var wet: ShaderMaterial

func attach(body,bounds: AABB):
	face=body
	rest=face.transform
	face.hide()
	var root=face.get_parent()
	pane=bounds.get_center()
	pane.x=bounds.position.x
	pane.y-=.31
	var film=QuadMesh.new()
	film.size=FILM
	mist=sheet(root,film,"Condensation",0.)
	trace=sheet(root,film,"WipedGlass",4.)
	# The same street reflection grazes the wet lower lid, from outside.
	street=SpotLight3D.new()
	street.name="StreetReflection"; root.add_child(street)
	street.position=pane+Vector3(-.039,.673,-1.19)
	street.look_at(root.to_global(pane+Vector3(-.30,.24,0.)))
	street.light_color=Color("a5cffa"); street.spot_range=2.85
	street.spot_angle=24.; street.spot_angle_attenuation=1.7; street.hide()
	var skin=face.detailed_face
	if is_instance_valid(skin):
		portrait=skin.mesh.surface_find_by_name("portrait")
		if portrait>=0:
			original=skin.get_surface_override_material(portrait)
			wet=skin.get_active_material(portrait).duplicate()
			wet.set_shader_parameter(&"iris_tint",Color("755544"))

func sheet(root,film: QuadMesh,label: String,age: float) -> MeshInstance3D:
	var n=MeshInstance3D.new(); n.name=label; root.add_child(n)
	n.mesh=film
	n.position=pane+Vector3.LEFT*.0018
	n.rotation.y=PI/2
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material=ShaderMaterial.new()
	material.shader=Breath; material.render_priority=5
	material.set_shader_parameter(&"extent",FILM)
	material.set_shader_parameter(&"elapsed",age)
	n.material_override=material
	n.hide()
	return n

func clear():
	if is_instance_valid(trace): trace.hide()
	if not showing or not is_instance_valid(face): return
	showing=false
	face.hide(); face.transform=rest
	mist.hide(); street.hide()
	mist.material_override.set_shader_parameter(&"elapsed",0.)
	if not is_instance_valid(face.detailed_face): return
	var skin=face.detailed_face
	if portrait>=0: skin.set_surface_override_material(portrait,original)
	skin.set_instance_shader_parameter(&"offer",Vector4.ZERO)
	skin.set_instance_shader_parameter(&"blink",0.)
	skin.set_instance_shader_parameter(&"speech",Vector2.ZERO)

func present(s: Dictionary,players: Dictionary):
	var show_face=s.get("face_started",false) and not s.get("face_finished",false)
	if not show_face:
		if showing: clear()
		trace.visible=s.get("trace",false)
		return
	if not showing:
		showing=true
		trace.hide(); face.show(); mist.show(); street.show()
		if wet and is_instance_valid(face.detailed_face): face.detailed_face.set_surface_override_material(portrait,wet)
	var t=clampf(float(s.face_time),0.,4.)
	var eye=pane+Vector3(1.21,.25,.055)
	var observer=players.get(int(s.get("observer",0)))
	if is_instance_valid(observer) and observer.is_inside_tree():
		# Aim at the original witness, never at the rendering camera. A
		# second player sees the face looking past them at the first.
		var at=face.get_parent().to_local(observer.global_position)
		if at.x>pane.x and at.distance_squared_to(pane)<36.:
			eye=at+Vector3.UP*(1.04 if observer.crouching else 1.64)
	street.light_energy=.58*smoothstep(.74,1.39,t)*(1.-smoothstep(2.93,3.58,t))
	mist.material_override.set_shader_parameter(&"elapsed",t)
	pose(t,eye)

func pose(t: float,eye: Vector3):
	var rise=smoothstep(.23,1.18,t)*(1.-smoothstep(3.06,3.92,t))
	var lean=smoothstep(1.45,2.18,t)*(1.-smoothstep(2.98,3.54,t))
	var lower=smoothstep(2.64,3.13,t)
	var nose=pane+Vector3(-.31+.29*lean,.091-2.2*(1.-rise)-.039*lower,.045-.111*lean)
	var aim=eye-nose
	# The eyes find the witness first. The chin follows, while the upper
	# torso stays outside the wall even at the limit of the turn.
	var yaw=lerpf(.079,clampf(.48*atan2(-aim.z,aim.x),-.108,.108),smoothstep(1.41,2.06,t))
	var turn=Basis(Vector3.RIGHT,.036-.138*lean)*Basis(Vector3.UP,PI/2+yaw)
	var axes=turn*Basis(Vector3.RIGHT,.147)*Basis.from_scale(SIZE)
	face.transform=Transform3D(axes,nose-axes*NOSE)
	if not is_instance_valid(face.detailed_face): return
	var gaze=eyes(face.transform.affine_inverse()*eye,t)
	var close=smoothstep(1.24,1.316,t)*(1.-smoothstep(1.325,1.45,t))
	var narrow=.09*smoothstep(2.06,2.49,t)+.29*smoothstep(2.96,3.47,t)
	var air=smoothstep(.77,1.17,t)*(1.-smoothstep(1.33,1.71,t))
	air+=smoothstep(1.93,2.33,t)*(1.-smoothstep(2.51,3.,t))
	var skin=face.detailed_face
	skin.set_instance_shader_parameter(&"blink",maxf(close,narrow))
	skin.set_instance_shader_parameter(&"offer",gaze)
	skin.set_instance_shader_parameter(&"speech",Vector2(.31,.18)*air)

# Measured UV2 frame on 07: X increases towards map -Z, Y increases up.
# The globes have a 12.1 mm radius. The fitted centre is at UV2.y=1.1,
# and cast_skin already applies 0.39 mm. offer.w is binocular vergence.
static func eyes(target: Vector3,t: float) -> Vector4:
	var left=(target-Vector3(-EYE.x,EYE.y,EYE.z)).normalized()*12.1
	var right=(target-EYE).normalized()*12.1
	var mid=(left+right)*.5
	var focus=smoothstep(1.264,1.411,t)
	var seek=Vector2(-2.9,.45).lerp(Vector2(1.74,-1.02),smoothstep(.96,1.09,t))
	var look=seek.lerp(Vector2(clampf(mid.x/1.02,-4.9,4.9),clampf(mid.y/.995+.71,-3.6,2.95)),focus)
	var convergence=((left.x-right.x)*.5-.032*mid.y)/1.02
	return Vector4(look.x,look.y,0.,clampf(convergence,0.,2.24)*focus)
