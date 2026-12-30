extends "res://scripts/campaign/linen_grip.gd"
## The single receiver travels from the cradle to the shopkeeper's ear.
## Its cord and the original left wrist follow the same attachment frame.
const Objects=preload("res://scripts/campaign/route_objects.gd")
const CloseUp=preload("res://scripts/campaign/last_call_finish.gd")
const REST=Vector3(-.054,.088,0)
const LINKS=24
var handset: MeshInstance3D
var cord: MultiMeshInstance3D
var home: Vector3
var head=-1
var spine=-1
var upper: Array[int]=[]
var call_time=-1.
var face: MeshInstance3D
var finish: CloseUp
var clavicle=-1
var upper_hinge: Vector3
var lower_hinge: Vector3
var socket: Transform3D
var reach=0.
var lift=0.
var glance=0.
var ear_error=INF
var wrist_error=INF

func install(host,phone,counter: bool=false):
	bind(host)
	name="LastCall"
	if counter:
		var arm=chains.left
		clavicle=rig.get_bone_parent(arm.arm)
		var shoulder=rig.get_bone_global_rest(arm.arm)
		var elbow=rig.get_bone_global_rest(arm.forearm)
		var wrist=rig.get_bone_global_rest(arm.hand).origin
		var hinge=(elbow.origin-shoulder.origin).cross(wrist-elbow.origin).normalized()
		upper_hinge=shoulder.basis.orthonormalized().inverse()*hinge
		lower_hinge=elbow.basis.orthonormalized().inverse()*hinge
	if counter and is_instance_valid(host.detailed_face):
		finish=CloseUp.new()
		finish.fit(host.detailed_face)
	home=actor.position
	for i in rig.get_bone_count():
		var tag=actor.Motion.tag(rig.get_bone_name(i))
		if tag=="head": head=i
		if tag=="spine": spine=i
		if tag in ["spine","chest","neck","head"]: upper.append(i)
	var b=Objects.new()
	var shell=Color("74362b")
	b.soft(Vector3.ZERO,Vector3(.042,.031,.178),.012,shell)
	for side in [-1.,1.]:
		var at=Vector3(0,0,.086*side)
		b.turn(at,[Vector2(0,-.039),Vector2(.033,-.039),Vector2(.034,-.03),Vector2(.031,.006),Vector2(.025,.017),Vector2(0,.018)],shell)
		b.turn(at,[Vector2(.034,-.034),Vector2(.035,-.028),Vector2(.034,-.025)],b.IVORY)
		b.rod(at-Vector3.UP*.04,at-Vector3.UP*.039,.022,b.INK,b.PAINT,16)
	handset=b.mount(phone,"Handset")
	handset.position=REST
	cord=MultiMeshInstance3D.new(); phone.add_child(cord)
	var wire=CylinderMesh.new()
	wire.radial_segments=7; wire.rings=1; wire.height=1.
	wire.top_radius=.0045; wire.bottom_radius=.0045
	var rubber=StandardMaterial3D.new()
	rubber.albedo_color=b.INK; wire.material=rubber
	cord.multimesh=MultiMesh.new(); cord.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	cord.multimesh.mesh=wire; cord.multimesh.instance_count=LINKS
	cord.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	update_cord()
	active=false

func sync(t: float,elapsed: float=-1.):
	# Only the wrist runs backwards. The figure in the other window calls
	# sync(3.) with no dialogue clock and keeps its original, fixed pose.
	call_time=elapsed
	# Look first, take one step in and reach. On the way back the receiver
	# must touch the cradle before the hand drops out of sight.
	glance=smoothstep(.54,.87,t)
	reach=smoothstep(.68,1.28,t)
	lift=smoothstep(1.32,2.02,t)
	actor.position=home+Vector3(.085,0,.18)*glance*(1.-lift*.63)
	actor.rotation.y=glance*(.35-.23*lift)
	if glance>0.:
		if palms.is_empty(): cache_palms()
		active=true
	elif active:
		active=false
		handset.transform=Transform3D(Basis.IDENTITY,REST)
		update_cord()
		release_face()

func release_face():
	if finish: finish.reset()
	if is_instance_valid(face):
		face.set_instance_shader_parameter(&"offer",Vector4.ZERO)
		face.set_instance_shader_parameter(&"expression",0.)
		face.set_instance_shader_parameter(&"blink",actor.blink_amount)
		face.set_instance_shader_parameter(&"glance",actor.glance_goal)
	face=null

func _exit_tree():
	release_face()
	if finish: finish.detach()
	super._exit_tree()

func look_and_listen(head_pose: Transform3D,listen: float,brace: float,ask: float):
	if not is_instance_valid(face):
		var mesh=actor.detailed_face
		if not is_instance_valid(mesh) or not mesh.mesh.has_meta(&"lip_socket"): return
		face=mesh
		socket=face.mesh.get_meta(&"lip_socket")
	var t=call_time
	# Find the actual receiver ahead of the reaching hand. Break eye
	# contact under a blink as it passes the cheek, not at ear contact.
	var mouth=head_pose*socket
	var offset=handset.global_position-mouth*Vector3(0,.067,-.013)
	var ray=mouth.basis.orthonormalized().inverse()*offset.normalized()*12.1
	var track=Vector4(clampf(ray.x,-3.35,3.35),clampf(ray.y,-2.55,1.9),0.,.35/maxf(.45,offset.length()))
	var at_ear=smoothstep(1.53,1.71,t)*(1.-smoothstep(5.14,5.52,t))
	# Eyes return from the counter a beat before the shoulders recoil.
	var focus=Vector4(-2.52,-1.68,0.,.45).lerp(Vector4(1.32,.71,0.,.19),smoothstep(2.72,2.82,t))
	focus.x-=.92*ask
	focus.z=-.23-.24*listen-.06*brace-.15*ask
	var weight=smoothstep(.54,.65,t)*(1.-smoothstep(6.31,6.66,t))
	var blink=smoothstep(1.48,1.56,t)*(1.-smoothstep(1.59,1.73,t))
	blink+=smoothstep(4.52,4.60,t)*(1.-smoothstep(4.65,4.82,t))
	face.set_instance_shader_parameter(&"glance",actor.glance_goal*(1.-weight))
	face.set_instance_shader_parameter(&"offer",track.lerp(focus,at_ear)*weight)
	face.set_instance_shader_parameter(&"blink",lerpf(actor.blink_amount,blink+.14*listen,weight))
	# Part the lips to answer, then catch a breath after 喂. Let the recorded
	# vowels drive the tightened corners and the stress on 谁; never take
	# ownership of the speech channel or fill the gaps between syllables.
	var jaw=.16*at_ear*(1.-smoothstep(2.12,2.27,t))
	jaw+=.40*smoothstep(2.86,3.04,t)*(1.-smoothstep(3.15,3.31,t))
	if at_ear>0.:
		var voice=face.get_instance_shader_parameter(&"speech")
		if voice is Vector2: jaw=maxf(jaw,voice.x*at_ear*(.72+.32*ask))
	face.set_instance_shader_parameter(&"expression",-jaw)

# The two shortest swings in bend() place the joints, but leave different
# rolls on either side of the elbow. Align their rest hinge in the solved
# plane. Twist only about each link, so neither endpoint walks off its mark.
func align_elbow(arm: Dictionary,fold: float):
	var shoulder=world_pose(arm.arm)
	var elbow=world_pose(arm.forearm)
	var down=(elbow.origin-shoulder.origin).normalized()
	var up=(world_pose(arm.hand).origin-elbow.origin).normalized()
	var hinge=down.cross(up)
	if hinge.length_squared()<.001: return
	hinge=hinge.normalized()
	var a=shoulder.basis.orthonormalized()
	var b=elbow.basis.orthonormalized()
	var roll=(a*upper_hinge).signed_angle_to(hinge,down)
	var turn=(b*lower_hinge).signed_angle_to(hinge,up)
	orient(arm.arm,Basis(down,roll*fold)*a)
	orient(arm.forearm,Basis(up,turn*fold)*b)

func _process_modification_with_delta(_delta: float):
	if not active: return
	var body=actor.global_basis.orthonormalized()
	var t=call_time
	var listen=smoothstep(2.08,2.53,t)*(1.-smoothstep(2.78,3.01,t))
	var brace=smoothstep(2.78,3.01,t)*(1.-smoothstep(3.29,3.61,t))
	var ask=smoothstep(3.29,3.61,t)*(1.-smoothstep(4.28,4.99,t))
	# Arrest the idle sway for the intake of breath. Sample the same hold
	# on a seek; never stop the mixer or cache a previous playback frame.
	if brace>0.:
		for i in upper:
			var still=rig.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()
			rig.set_bone_pose_rotation(i,rig.get_bone_pose_rotation(i).slerp(still,brace))
	var facing=world_pose(head).basis.orthonormalized()
	var lean=.038*listen-.056*brace+.046*ask
	if spine>=0 and lean!=0.:
		orient(spine,Basis(body.x,lean)*world_pose(spine).basis.orthonormalized())
	var dip=.11*smoothstep(.67,.95,t)*(1.-smoothstep(1.04,1.26,t))
	var pitch=.42*glance-.32*lift+dip+.083*listen-.075*brace-.018*ask
	var tilt=Basis(body.z,-.115*lift-.052*listen+.053*brace+.047*ask)*Basis(body.x,pitch)
	orient(head,tilt*facing)
	var head_pose=world_pose(head)
	var ear=head_pose.origin+tilt*body*Vector3(.091,.104,.035)
	var direction=body*Vector3(-.18,-.55,.815).normalized()
	var out=body.x.slide(direction).normalized()
	var up=Transform3D(Basis(out.cross(direction),out,direction),ear+direction*.086+out*.04)
	var rest=handset.get_parent().global_transform*Transform3D(Basis.IDENTITY,REST)
	var pose=rest.interpolate_with(up,lift)
	pose.origin+=body*Vector3(.085,.04,.112)*sin(PI*lift)
	handset.global_transform=pose
	update_cord()
	if call_time>=0.: look_and_listen(head_pose,listen,brace,ask)
	var fingers=pose.basis.z.slerp(body*Vector3(-.20,.63,.76).normalized(),lift)
	var palm=-pose.basis.y.slide(fingers).normalized()
	var grip=pose.origin-palm*.042-fingers*(.074+.026*lift)
	var target=actor.to_global(Vector3(.236,.94,.023)).lerp(grip,reach)
	var arm=chains.left
	# Ease the shoulder back as the receiver clears the counter. Looking
	# straight down both links used to bury the sleeve behind the elbow.
	var fold=smoothstep(.42,.99,lift) if clavicle>=0 else 0.
	if fold>0.:
		orient(clavicle,Basis(body.y,.31*fold)*world_pose(clavicle).basis.orthonormalized())
	reach_with_clavicle(arm,target)
	var pole=Vector3(.65,-1.,-.18).lerp(Vector3(.19,-1.,.6),lift)
	pole=pole.lerp(Vector3(.46,-1.,.36),fold)
	bend(arm.arm,arm.forearm,arm.hand,target,body*pole)
	if fold>0.: align_elbow(arm,fold)
	if reach>.05: orient_grip("left",Basis(palm,fingers,palm.cross(fingers)))
	var wrist=world_pose(arm.hand).origin
	if finish:
		finish.hold(pose,world_pose(arm.arm).origin,world_pose(arm.forearm).origin,wrist,smoothstep(.84,1.,reach),fold,brace,ask)
	wrist_error=grip.distance_to(wrist)
	ear_error=ear.distance_to(handset.to_global(Vector3(0,-.04,-.086)))

func update_cord():
	var start=Vector3(-.087,.04,-.086)
	var end=handset.transform*Vector3(0,0,.118)
	var a=start
	for i in LINKS:
		var t=float(i+1)/LINKS
		var b=start.bezier_interpolate(Vector3(-.20,.024,-.13),end+Vector3(.14,-.34,.12),end,t)
		b.y=maxf(.006,b.y)
		var link=b-a
		var basis=Basis(Quaternion(Vector3.UP,link.normalized()))*Basis.from_scale(Vector3(1.,link.length()+.002,1.))
		cord.multimesh.set_instance_transform(i,Transform3D(basis,(a+b)*.5))
		a=b
