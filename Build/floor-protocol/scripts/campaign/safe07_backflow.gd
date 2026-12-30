extends RefCounted
## One gravity reference in each stairwell. The empty grate, not the valve
## itself, is the source of the moving water. Nothing here drives the lock.
const Water=preload("res://scripts/campaign/safe07_water.gd")
const PERIOD=1.673
const JOURNEY=1.24
const PACKETS=32
const SPRAY=3
const COUNT=PACKETS*SPRAY
const SPLINTERS=3
const GRAVITY=9.81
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
	var sheet=PlaneMesh.new()
	sheet.size=Vector2(.494,.243)
	pan=MeshInstance3D.new()
	pan.mesh=sheet
	pan.material_override=Water.film(false,true)
	pan.position=DRAIN-Vector3.UP*.008
	pan.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pan.visibility_range_end=10.
	riser.add_child(pan)
	var water=Water.lens()
	var ball=Water.drop()
	bead=MeshInstance3D.new()
	bead.mesh=ball; bead.material_override=water
	bead.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bead.visibility_range_end=12.
	riser.add_child(bead)
	var beads=MultiMesh.new()
	beads.transform_format=MultiMesh.TRANSFORM_3D
	beads.mesh=ball
	beads.instance_count=COUNT*SPLINTERS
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
	var settling=age>=.0 and age<.84 and is_finite(stop)
	var sample=minf(now,stop) if back or settling else now
	var phase=fposmod(sample,PERIOD)
	var travel=sqrt(2.*(LIP.y-DRAIN.y)/GRAVITY)
	var elapsed=clampf(travel-phase if back or settling else phase,.0,travel)
	var motion=Vector3.DOWN*elapsed*GRAVITY
	var point=LIP+motion*elapsed*.5
	var ring=phase if back else fposmod(phase-travel,PERIOD)
	var sound=sample-phase+(.015 if back else travel)
	bead.visible=phase<travel
	if settling:
		var contact=sqrt(2.*maxf(.0,point.y-DRAIN.y)/GRAVITY)
		bead.visible=bead.visible and age<contact
		motion=Vector3.DOWN*GRAVITY*age
		point+=motion*age*.5
		ring=age-contact if phase<travel else PERIOD
		sound=w.restored+contact if phase<travel else INF
	elif back and now>=stop:
		motion=Vector3.ZERO
	bead.transform=Water.streak(point,motion,.010)
	# Surface tension pins the footprint to the metal. Only normals move.
	pan.material_override.set_shader_parameter("clock",ring)
	if sound>last_drip and now>=sound:
		last_drip=sound
		if (not back or now<stop) and game.local_player and game.local_player.position.distance_squared_to(pan.global_position)<96.:
			game.world.imprint.play(game,sound,"bed_drip",pan.global_position,-14.)
	elif last_drip>now+PERIOD: last_drip=-INF
	var start=w.get("crossed_first",w.get("crossed",INF))
	var visible=running and start<=now and age<1.29 and game.local_player and game.local_player.position.distance_squared_to(pipe.global_position)<169.
	if not visible:
		if thread.visible: thread.hide()
		return
	if branch!=w.high: trace(bank,w.high)
	# The tap cuts time for the entire arc. After the empty tube is fed,
	# all those suspended beads fall together, in their original places.
	var seconds=minf(now,stop)-start
	drops(game,seconds,now>=stop,w.get("restored",INF))

func trace(bank: Dictionary,index: int):
	branch=index
	var sheet=bank.sheet
	var valve=bank.valves[index]
	var face=sheet.basis.z
	var drain=pipe.transform*DRAIN
	var mid=pipe.transform*Vector3(-.115,2.798,.398)
	var inlet=sheet.transform*Vector3(valve.gauge.position.x,1.607,.277)
	# Both rooms use landing-local geometry. On A the gauges and drain
	# share a wall. On W the jet crosses the walking aisle.
	route=PackedVector3Array([drain,mid,inlet+face*.384+Vector3.UP*.97,inlet])

# A single cubic passes smoothly over the walking aisle. A packet sheds
# two finer drops. The clock is the same on both peers, including the
# instant the handwheel arrests the water in mid-air.
func drops(game,seconds: float,held: bool,restored: float):
	var fall=maxf(.0,game.state.elapsed-restored)
	var count=0
	var drain=route[0]
	var stream=thread.multimesh
	for packet in PACKETS:
		var phase=(packet+.28*sin(packet*7.58))/PACKETS
		var speed=(1.+.066*sin(packet*8.13))/JOURNEY
		for j in SPRAY:
			var i=packet*SPRAY+j
			var distance=seconds*speed-phase-j*(.006+.002*cos(i*17.41))
			if distance<.0: continue
			var u=fposmod(distance,1.)
			var r=1.-u
			var at=drain.bezier_interpolate(route[1],route[2],route[3],u)
			var tangent=(route[1]-drain)*r*r+(route[2]-route[1])*2.*u*r+(route[3]-route[2])*u*u
			var scatter=Vector3(sin(18.76*i),sin(4.6*i),cos(37.41*i))
			at+=scatter*((.009+.022*j)*sin(PI*u))
			var velocity=Vector3.ZERO if held else tangent*3.*speed
			var width=(.014-.0046*j)*(.84+.23*absf(sin(i*2.388)))
			if fall>.0:
				var relative=pipe.basis.transposed()*(at-drain)
				var tray=absf(relative.x)<.25 and absf(relative.z)<.125
				var floor_y=drain.y-DRAIN.y+(.021 if tray else .002)
				var impact=sqrt(2.*maxf(.0,at.y-floor_y)/GRAVITY)
				if fall>=impact:
					if j==0:
						var hit=Vector3(at.x,floor_y,at.z)
						count=splash(stream,count,hit,fall-impact,packet)
						if packet in [0,11,23]:
							game.world.imprint.play(game,restored+impact,"bed_drip",hit,-8.)
					continue
				at.y-=.5*GRAVITY*fall*fall
				velocity=Vector3.DOWN*GRAVITY*fall
			stream.set_instance_transform(count,Water.streak(at,velocity,width,.003+.002*absf(scatter.y)))
			count+=1
	stream.visible_instance_count=count
	thread.visible=count>0

static func splash(stream: MultiMesh,count: int,at: Vector3,age: float,packet: int) -> int:
	# Small ballistic fragments detach; never squash a whole bead into
	# a flat puddle. Retire each fragment at its own second contact.
	for j in SPLINTERS:
		var a=packet*2.39996+j*TAU/SPLINTERS
		var kick=Vector3(cos(a),0,sin(a))*(.38+.45*absf(sin(a*6.82)))
		kick.y=.41+.67*absf(cos(a*1.71))
		var delta=kick*age+Vector3.DOWN*(.5*GRAVITY*age*age)
		if delta.y<.0: continue
		var velocity=kick+Vector3.DOWN*GRAVITY*age
		stream.set_instance_transform(count,Water.streak(at+delta,velocity,.0048-.0009*j))
		count+=1
	return count
