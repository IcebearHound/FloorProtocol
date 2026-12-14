extends "res://scripts/campaign/linen_grip.gd"
## The single receiver travels from the cradle to the shopkeeper's ear.
## Its cord and the original left wrist follow the same attachment frame.
const Objects=preload("res://scripts/campaign/route_objects.gd")
const REST=Vector3(-.054,.088,0)
const LINKS=24
var handset: MeshInstance3D
var cord: MultiMeshInstance3D
var home: Vector3
var head=-1
var reach=0.
var lift=0.
var glance=0.
var ear_error=INF
var wrist_error=INF

func install(host,phone):
	bind(host)
	name="LastCall"
	home=actor.position
	for i in rig.get_bone_count():
		if actor.Motion.tag(rig.get_bone_name(i))=="head": head=i; break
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

func sync(t: float):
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

func _process_modification_with_delta(_delta: float):
	if not active: return
	var body=actor.global_basis.orthonormalized()
	var head_pose=world_pose(head)
	var tilt=Basis(body.z,-.115*lift)*Basis(body.x,.42*glance-.32*lift)
	orient(head,tilt*head_pose.basis.orthonormalized())
	var ear=head_pose.origin+tilt*body*Vector3(.091,.104,.035)
	var direction=body*Vector3(-.18,-.55,.815).normalized()
	var out=body.x.slide(direction).normalized()
	var up=Transform3D(Basis(out.cross(direction),out,direction),ear+direction*.086+out*.04)
	var rest=handset.get_parent().global_transform*Transform3D(Basis.IDENTITY,REST)
	var pose=rest.interpolate_with(up,lift)
	pose.origin+=body*Vector3(.085,.04,.112)*sin(PI*lift)
	handset.global_transform=pose
	update_cord()
	var fingers=pose.basis.z.slerp(body*Vector3(-.20,.63,.76).normalized(),lift)
	var palm=-pose.basis.y.slide(fingers).normalized()
	var grip=pose.origin-palm*.042-fingers*(.074+.026*lift)
	var target=actor.to_global(Vector3(.236,.94,.023)).lerp(grip,reach)
	reach_with_clavicle(chains.left,target)
	var arm=chains.left
	var pole=Vector3(.65,-1.,-.18).lerp(Vector3(.19,-1.,.6),lift)
	bend(arm.arm,arm.forearm,arm.hand,target,body*pole)
	if reach>.05: orient_grip("left",Basis(palm,fingers,palm.cross(fingers)))
	wrist_error=grip.distance_to(world_pose(chains.left.hand).origin)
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
