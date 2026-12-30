extends RefCounted
## Cabinet shafts and sight glass. The indicators follow the existing
## electrical state; a local coast-down never grants a relay or changes AI.
const Extract=preload("res://assets/last_service/atrium_exhaust03.wav")
const Water=preload("res://assets/last_service/atrium_sight03.wav")
const Fault=preload("res://scripts/campaign/safe07_fault.gd")
const Passage=preload("res://scripts/campaign/safe07_walk.gd")
var rotors: Array[Node3D]=[]
var suction: Array[Node3D]=[]
var gauges: Array[Node3D]=[]
var impeller: Node3D
var voices: Array[AudioStreamPlayer3D]=[]
var base_speed=0.
var reserve_speed=0.
var bypass_speed=0.
var spin=0.
var emergency=0.
var pressure=0.
var acoustics=0.
var losses=[0.,0.,0.]

func source(part: Node3D,take: AudioStream,offset: Vector3):
	# Place the microphone on the service side of the equipment collider.
	var voice=AudioStreamPlayer3D.new()
	voice.name="Housing"
	voice.stream=take
	voice.bus=&"SFX"
	voice.unit_size=1.64
	voice.max_distance=14.5
	voice.max_db=-11.
	voice.panning_strength=.79
	voice.attenuation_filter_cutoff_hz=6600.
	part.get_parent().add_child(voice)
	voice.global_position=part.to_global(offset)
	voices.append(voice)

func install(world):
	var ward=world.layout.floors[1].get_node("Details")
	var hydraulic=world.layout.floors[2].get_node("Details")
	for i in 6: rotors.append(ward.get_node("extract_%d"%i))
	for i in 3: suction.append(ward.get_node("vacuum_%d"%i))
	for i in 8: gauges.append(hydraulic.get_node("riser_%d"%i))
	for i in 2: gauges.append(hydraulic.get_node("pilot_head_%d"%i))
	impeller=hydraulic.get_node("sight_wheel")
	indicate()
	if DisplayServer.get_name()=="headless": return
	source(rotors[2],Extract,Vector3(.18,0,.217))
	source(rotors[4],Extract,Vector3(.18,0,.217))
	source(impeller,Water,Vector3(0,0,.116))

func indicate():
	# Reverse-reading vacuum dials. Physical endpoints were measured
	# against the four printed arcs, rather than assuming a full circle.
	for i in rotors.size():
		rotors[i].rotation.z=(spin*(1.-.012*i) if i<4 else emergency)*(1. if i%2 else -1.)
	for i in suction.size():
		var weight=base_speed if i<2 else reserve_speed
		suction[i].rotation.z=-1.971+weight*(2.508-.213*i+.025*sin(spin*.33+i))
	impeller.rotation.z=pressure
	for i in gauges.size():
		var target=.614-.072*(i%4) if i<4 else .376-.036*(i%4)
		if i>=8: target=.344 if i==8 else .643
		var arc=2.04 if i<8 else 2.054 if i==8 else 1.977
		gauges[i].rotation.z=arc-2.*arc*bypass_speed*(target+.0097*sin(pressure*1.69+i))

func stop():
	for voice in voices:
		if voice.playing: voice.stop()

func mix(game,delta: float):
	if voices.is_empty(): return
	var p=game.local_player
	if game.phase!="playing" or not is_instance_valid(p) or p.monitor or Passage.lane(game.state,p)>=0:
		stop()
		return
	var ear=p.position+Vector3.UP*1.49
	acoustics-=delta
	for i in voices.size():
		var voice=voices[i]
		var speed=[base_speed,reserve_speed,bypass_speed][i]
		var at=voice.global_position
		if speed<.025 or absf(at.y-ear.y)>2.83 or at.distance_squared_to(ear)>191.:
			if voice.playing: voice.stop()
			continue
		if acoustics<=0. or not voice.playing:
			losses[i]=0. if game.clear_line(ear,at,9) else 13.
		var db=[-16.,-18.,-14.][i]-losses[i]-24.*(1.-speed)
		voice.pitch_scale=[.943,1.076,.833][i]*(.48+.52*speed)
		if not voice.playing:
			voice.volume_db=-48.
			voice.play(1.91 if i==1 else 0.)
		voice.volume_db=move_toward(voice.volume_db,db,delta*52.)
	if acoustics<=0.: acoustics=.192

func step(game,delta: float):
	var s=game.state
	var live=s.get("power_done",false) or Fault.on_grid(s)
	var relays=s.get("wing_relays",{})
	var reserve=live and relays.get("relay_ward",false)
	var bypass=live and relays.get("relay_pump",false)
	if not live and base_speed+reserve_speed+bypass_speed==0.: return
	var dt=minf(delta,.11)
	base_speed=move_toward(base_speed,1. if live else .0,dt*(.61 if live else .269))
	reserve_speed=move_toward(reserve_speed,1. if reserve else .0,dt*(.553 if reserve else .36))
	bypass_speed=move_toward(bypass_speed,1. if bypass else .0,dt*(.82 if bypass else .657))
	spin+=dt*base_speed*12.341
	emergency+=dt*reserve_speed*15.377
	pressure-=dt*bypass_speed*7.414
	indicate()
	mix(game,delta)
