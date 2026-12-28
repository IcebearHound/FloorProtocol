extends MultiMeshInstance3D
## Ring 04 keeps both its working hinges. Every other black window turns
## independently, then snaps back to its own surveyed frame.
var mounts=[]
var coat: ShaderMaterial
var last_click=-1
var still=0.
var last_eye=Vector3.INF
var shut_until=-1.
var outage: OmniLight3D
var first_step=false

func install(count: int):
	coat=ShaderMaterial.new()
	coat.shader=preload("res://shaders/drum_eye.gdshader")
	var pane=QuadMesh.new()
	pane.size=Vector2(2,2)
	pane.subdivide_width=15
	pane.subdivide_depth=15
	pane.material=coat
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data=true
	multimesh.mesh=pane
	multimesh.instance_count=count
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	set_meta("optical_only",true)
	for i in count: multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*.0001),Vector3.ZERO))

func glass(index: int,pose: Transform3D,size: float,look: Vector2,blink: float,pressure: float):
	multimesh.set_instance_transform(index,pose.scaled_local(Vector3.ONE*size))
	multimesh.set_instance_custom_data(index,Color(.5+.48*look.x,.5+.48*look.y,clampf(blink,0.,1.),clampf(pressure,0.,1.)))

func attach(machines: Node3D):
	name="NightShift"
	machines.add_child(self)
	for key in ["washer","dryer"]:
		var bank=machines.get_node_or_null("Bank_"+key)
		if bank==null: continue
		var batch=bank.multimesh
		for i in batch.instance_count:
			var base=batch.get_instance_transform(i)
			var normal=base.basis.z.normalized()
			var right=Vector3.UP.cross(normal).normalized()
			var level=Basis(right,normal.cross(right),normal)
			var radius=.331 if key=="dryer" else .234
			mounts.append({"bank":batch,"index":i,"base":base,"at":base.origin,"level":level,"radius":radius})
	install(mounts.size())
	outage=OmniLight3D.new()
	outage.name="Brownout"
	outage.light_negative=true
	outage.light_color=Color("ffddbf")
	outage.omni_range=8.4
	outage.omni_attenuation=.42
	outage.position=machines.stations.dryer.origin+Vector3(1.21,2.21,.88)
	add_child(outage)

func retire():
	for row in mounts: row.bank.set_instance_transform(row.index,row.base)
	mounts.clear()
	hide()
	queue_free()

func watch(sound,viewer: Vector3,now: float,elapsed: float,collected: bool,delta: float):
	var target=to_local(viewer)
	coat.set_shader_parameter("clock",now)
	# If the guest stops walking, the bank waits as well. The first step
	# after a pause brings every lid down at once.
	if target.distance_squared_to(last_eye)<.0009:
		still+=delta
	else:
		if still>1.2:
			shut_until=now+.23
			if not first_step:
				sound.spatial("lung_shutter",outage.global_position,-16.)
				first_step=true
		last_eye=target
		still=0.
	var blackout=1.-smoothstep(.0,.38,absf(now-shut_until+.18))
	outage.light_energy=smoothstep(.67,2.41,elapsed)*(.32+.074*sin(elapsed*1.7)+blackout*.55)
	var nearest=INF
	var source=Vector3.ZERO
	var cycle=floori(elapsed/3.73)
	for i in mounts.size():
		var row=mounts[i]
		var local=row.level.transposed()*(target-row.at)
		var delay=fposmod(row.at.z*.73+row.at.x*.49+row.at.y*.13,2.45)
		var age=elapsed-.54-delay
		var active=smoothstep(.0,.43,age)
		var r=local.length()
		var look=Vector2(local.x,local.y)/maxf(1.,r)
		var surge=sin(1.69*elapsed-delay*1.2)
		var pressure=(.35+.34*surge+(.25 if collected else 0.))*active
		var tilt=Basis(Vector3.UP,.245*look.x*active)*Basis(Vector3.RIGHT,-.13*look.y*active)
		var turn=row.level*tilt*row.level.transposed()
		var frame=Transform3D(turn*row.base.basis,row.at+row.level.z*(.052*active+.034*pressure))
		row.bank.set_instance_transform(row.index,frame)
		var lid=.84+.11*surge
		lid*=1.-smoothstep(.925,.995,sin(age*2.3+delay*8.))
		lid*=smoothstep(-.19,.07,now-shut_until)
		if active<.01 or local.z<-.14:
			glass(i,frame,.0001,look,0.,0.)
			continue
		var pose=Transform3D(turn*row.level,frame.origin+frame.basis.z.normalized()*.066)
		glass(i,pose,row.radius,look,lid*active,pressure)
		if absf(age-1.35)<.18 or cycle>0 and r<nearest:
			nearest=r
			source=to_global(row.at)
	if cycle!=last_click and nearest<8.:
		last_click=cycle
		sound.spatial("lung_shutter" if cycle%2==0 else "lung_draw",source,-18. if cycle==0 else -23.)
