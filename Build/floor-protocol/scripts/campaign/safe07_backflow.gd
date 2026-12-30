extends RefCounted
## One gravity reference in each stairwell. The empty grate, not the valve
## itself, is the source of the moving water. Nothing here drives the lock.
const PERIOD=1.673
const JOURNEY=2.51
const COUNT=32
const DRAIN=Vector3(-.115,.026,.353)
const LIP=Vector3(-.115,1.257,.353)
var pipe: Node3D
var pan: MeshInstance3D
var bead: MeshInstance3D
var thread: MultiMeshInstance3D
var last_drip=-INF
var route=PackedVector3Array()
var branch=-1

func fit(riser: Node3D):
	pipe=riser
	var film=StandardMaterial3D.new()
	film.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	film.roughness=.056
	film.metallic_specular=.95
	film.albedo_color=Color(.41,.49,.62,.63)
	film.emission_enabled=true
	film.emission=Color("7083a9")
	film.emission_energy_multiplier=.23
	var disc=CylinderMesh.new()
	disc.height=.001; disc.top_radius=.1; disc.bottom_radius=.1; disc.radial_segments=22
	pan=MeshInstance3D.new()
	pan.mesh=disc; pan.material_override=film
	pan.position=DRAIN
	pan.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	riser.add_child(pan)
	bead=MeshInstance3D.new()
	var drop=SphereMesh.new()
	drop.height=.061; drop.radius=.013
	drop.radial_segments=10; drop.rings=5
	bead.mesh=drop; bead.material_override=film
	bead.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	riser.add_child(bead)
	# The second trickle crosses the air at head height. One small batch
	# with an intermittent meniscus rather than a continuous glowing line.
	var water=film.duplicate()
	water.albedo_color=Color(.56,.77,.97,.84)
	water.emission=Color("b8d8ff")
	water.emission_energy_multiplier=.61
	var ball=SphereMesh.new()
	ball.radial_segments=8; ball.rings=4
	var beads=MultiMesh.new()
	beads.transform_format=MultiMesh.TRANSFORM_3D
	beads.mesh=ball
	beads.instance_count=COUNT
	beads.visible_instance_count=0
	thread=MultiMeshInstance3D.new()
	thread.name="Backwater"
	thread.multimesh=beads
	thread.material_override=water
	thread.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	thread.visibility_range_end=13.
	thread.hide()
	riser.get_parent().add_child(thread)

func display(game,bank: Dictionary,w: Dictionary):
	var now=float(game.state.elapsed)
	var running=not w.is_empty()
	var stop=w.get("stilled",w.get("touch",INF) if w.get("stage",0)==1 else INF)
	var age=now-w.get("restored",INF)
	var back=running and age<.0
	var phase=fposmod(now,PERIOD)
	var progress=clampf(phase/.501,.0,1.)
	if back: progress=1.-progress
	bead.position=LIP.lerp(DRAIN,progress*progress)
	bead.visible=phase<.501 and (not back or now<stop)
	var ring=smoothstep(.46,1.31,phase)
	if back: ring=1.-ring
	pan.scale=Vector3(.55+ring*.93,1.,.51+ring*.61)
	var sound=now-phase+(.091 if back else .51)
	if sound>last_drip and now>=sound:
		last_drip=sound
		if (not back or now<stop) and game.local_player and game.local_player.position.distance_squared_to(bead.global_position)<96.:
			game.world.imprint.play(game,sound,"bed_drip",bead.global_position,-14.)
	elif last_drip>now+PERIOD: last_drip=-INF
	var start=w.get("crossed_first",w.get("crossed",INF))
	var visible=running and start<=now and age<1.29 and game.local_player and game.local_player.position.distance_squared_to(pipe.global_position)<169.
	if not visible:
		if thread.visible: thread.hide()
		return
	if branch!=w.high: trace(bank,w.high)
	# The tap cuts time for the entire arc. After the empty tube is fed,
	# all those suspended beads fall together, in their original places.
	var seconds=(minf(now,stop)-start)/JOURNEY
	drops(seconds,maxf(age,.0))
	if age>=.0:
		for i in 3:
			game.world.imprint.play(game,w.restored+.463+.124*i,"bed_drip",route[1+i],-8.+i)

func trace(bank: Dictionary,index: int):
	branch=index
	var sheet=bank.sheet
	var valve=bank.valves[index]
	var face=sheet.basis.z
	var drain=pipe.transform*DRAIN
	var mid=pipe.transform*Vector3(-.115,2.114,.546)
	var inlet=sheet.transform*Vector3(valve.gauge.position.x,1.607,.277)
	# Both rooms use landing-local geometry. On A the gauges and drain
	# share a wall. On W the jet crosses the walking aisle.
	route=PackedVector3Array([drain,mid,inlet+face*.294+Vector3.UP*.63,inlet])

func drops(seconds: float,fall: float):
	var count=0
	var along=route[2]-route[1]
	var drain=route[0]
	var forward=route[3]-route[2]
	for i in COUNT:
		var distance=seconds-(i+.282*sin(7.58*i))/COUNT
		if distance<.0: continue
		var u=fposmod(distance,1.)
		var at: Vector3
		if u<.42:
			var a=u/.42
			at=drain.bezier_interpolate(drain+Vector3.UP*1.04,route[1]-Vector3.UP*.38,route[1],a)
		elif u<.82:
			var a=(u-.42)/.4
			at=route[1].lerp(route[2],a)+Vector3.UP*(.125*sin(PI*a))
		else:
			var a=(u-.82)/.18
			at=route[2].bezier_interpolate(route[2]+Vector3.DOWN*.31,route[3]-forward.normalized()*.19,route[3],a)
		var size=.012+.017*pow(sin(i*32.64),2.)
		var stretch=Vector3(1.,1.41,1.)
		if u>=.42 and u<.82: stretch=Vector3.ONE+along.normalized().abs()*.69
		var scatter=Vector3(sin(18.76*i),.0,cos(37.41*i))
		at+=scatter*(.026*sin(PI*u))
		if fall>.0:
			var descent=4.905*fall*fall
			var splash=descent-at.y+drain.y
			if splash>.41: continue
			at.y=maxf(drain.y,at.y-descent)
			if splash>=.0:
				at+=scatter*splash*.28
				stretch=Vector3(2.35,.081,2.35)*(1.-splash/.42)
			else: stretch=Vector3(.93,1.42+fall*2.,.93)
		thread.multimesh.set_instance_transform(count,Transform3D(Basis.from_scale(stretch*size),at))
		count+=1
	thread.multimesh.visible_instance_count=count
	thread.visible=count>0
