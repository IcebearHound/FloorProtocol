extends RefCounted
## The lamp, gate sounds and feet only read visible, replicated movement.
## No timer here can move a player, seal the gate or deal damage.
const Space=preload("res://scripts/campaign/campaign_space.gd")
const CHAIN=preload("res://assets/five-day/authored/alley-chain.wav")
const DROP=preload("res://assets/turnback/platform-drop.wav")
var rig: Node3D
var tiles: MeshInstance3D
var lamp: SpotLight3D
var glass: StandardMaterial3D
var chain: AudioStreamPlayer3D
var impact: AudioStreamPlayer3D
var footsteps=[]
var previous=[]
var strikes=[]
var near=false
var shut=false
var turned=false
var next_step=0

func voice(clip: AudioStream,db: float) -> AudioStreamPlayer3D:
	var speaker=AudioStreamPlayer3D.new()
	speaker.bus="SFX"; speaker.stream=clip; speaker.volume_db=db
	speaker.unit_size=3.; speaker.max_distance=19.
	rig.add_child(speaker)
	return speaker

func mount(a):
	rig=Node3D.new(); rig.name="Turnback"
	a.w.root.add_child(rig)
	# A shrouded inspection lamp is clamped to the track-side grille,
	# aimed at one fixed tile. It does not track the first person away.
	rig.position=Space.point(a.c,"B10",Vector3(30.8,a.FLOOR+2.84,a.Containment.RAIL+.055))
	# The mirrored station cap has no upward receiver behind its opening.
	# Reface just the standing slab, clear of the original yellow nosing,
	# white stops and physical floor. The real boarding route dresses itself.
	if not Space.active(a.c):
		tiles=MeshInstance3D.new(); tiles.name="CheckingBay"
		var plane=PlaneMesh.new(); plane.size=Vector2(41.6,7.3)
		tiles.mesh=plane
		var stone=ShaderMaterial.new()
		stone.shader=preload("res://shaders/turnback_tiles.gdshader")
		tiles.material_override=stone
		tiles.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rig.add_child(tiles); tiles.position=Vector3(49.75,a.FLOOR+.004,-73.90)-rig.position
	var steel=StandardMaterial3D.new()
	steel.albedo_color=Color("565952"); steel.roughness=.68; steel.metallic=.44
	a.batch_piece(rig,"Mount",Vector3.ZERO,Vector3(.27,.32,.04),steel)
	a.batch_piece(rig,"Arm",Vector3(0,0,.1),Vector3(.055,.055,.18),steel)
	var casing=Node3D.new()
	rig.add_child(casing); casing.position.z=.21
	casing.look_at(a.w.root.to_global(Space.point(a.c,"B10",Vector3(33.2,a.FLOOR+1.12,-73.7))))
	a.batch_piece(casing,"Hood",Vector3.ZERO,Vector3(.54,.15,.145),steel)
	glass=StandardMaterial3D.new(); glass.albedo_color=Color("dfe3d6")
	glass.emission_enabled=true; glass.emission=Color("caf4ed")
	a.batch_piece(casing,"Lens",Vector3(0,0,-.076),Vector3(.49,.103,.022),glass)
	for slot in 5:
		a.batch_piece(casing,"Guard",Vector3((slot-2)*.105,0,-.09),Vector3(.009,.125,.012),steel)
	lamp=SpotLight3D.new(); lamp.name="InspectionBeam"
	lamp.light_color=Color("cae4df"); lamp.spot_range=9.; lamp.spot_angle=28.
	lamp.spot_angle_attenuation=1.6; lamp.spot_attenuation=1.12
	casing.add_child(lamp); lamp.position.z=-.14
	chain=voice(CHAIN,-18.)
	chain.pitch_scale=.73
	chain.global_position=a.gate.global_position+Vector3(0,.38,-.34)
	impact=voice(DROP,-9.)
	for actor in a.crowd:
		footsteps.append(0.)
		previous.append(actor.global_position)
		strikes.append(0)

func reset():
	if is_instance_valid(rig):
		rig.hide()
		chain.stop(); impact.stop()
		rig.queue_free()
	rig=null; lamp=null; tiles=null; glass=null; chain=null; impact=null
	footsteps.clear(); previous.clear(); strikes.clear()
	near=false; shut=false; turned=false; next_step=0

func present(a,s: Dictionary):
	var game=a.c.game
	var p=game.local_player
	if not s.get("opened",false) or not is_instance_valid(p) or s.get("crowd",[]).size()!=a.CROWD:
		if is_instance_valid(rig) or not previous.is_empty(): reset()
		return
	var first=not is_instance_valid(rig)
	if first:
		if not previous.is_empty(): reset()
		mount(a)
	var lane=Space.legacy(a.c,"B10",p.global_position-a.c.ORIGIN)
	var at_line=lane.x>a.LINE-3.6 and lane.x<a.LINE and absf(lane.y-a.FLOOR)<1.8 and lane.z> -80 and lane.z< -70
	var sealed=s.get("group",false) and a.gate.position.y<=a.FLOOR+.025 and a.gate.collision_layer!=0
	if (sealed or not at_line) and a.c.notice_kind==a.LINE_NOTICE:
		a.c.notice_kind=""; a.c.notice.text=""; a.c.notice_time=0.
	var angle=absf(angle_difference(a.crowd[0].rotation.y,PI*.5))
	var light=smoothstep(.95,2.64,angle)
	var shadows=game.graphics_quality>0 and p.global_position.distance_squared_to(rig.global_position)<22.*22.
	if lamp.shadow_enabled!=shadows: lamp.shadow_enabled=shadows
	lamp.light_energy=lerpf(1.25,6.8,light)
	glass.emission_energy_multiplier=lerpf(.4,2.2,light)
	# Resolve the first snapshot silently, including mid-chase reconnects.
	if not first:
		if not near and at_line and not sealed: chain.play()
		if not turned and angle>1.25 and s.danger.is_empty():
			game.sound.spatial("step_scrape",a.crowd[0].global_position,-12)
		if not shut and sealed:
			chain.stop()
			impact.global_position=a.gate.global_position+Vector3.UP*.24
			if p.global_position.distance_to(impact.global_position)<impact.max_distance: impact.play()
	if at_line: near=true
	elif lane.x<a.LINE-5.: near=false
	shut=sealed
	turned=turned or angle>1.25
	pursuit(a,s,game)

func pursuit(a,s: Dictionary,game):
	var runners=[]
	for row in s.danger.values():
		var player=game.players.get(int(row.get("peer",0)))
		if row.phase=="chase" and is_instance_valid(player) and not player.downed:
			runners.append([player,float(row.elapsed)])
	if runners.is_empty() and not s.crowd.any(func(row): return row.moving):
		strikes.fill(0); footsteps.fill(0.)
		return
	var nearest=-1
	var distance=22.*22.
	for i in a.crowd.size():
		var actor=a.crowd[i]
		var at=actor.global_position
		var travel=at.distance_to(previous[i])
		previous[i]=at
		# Mark the approach and impact on the same real bodies. Repeated
		# snapshots do not restart a gesture or relight the same footfall.
		var reach=0
		var hold=0.
		for row in runners:
			if row[1]<.62+.13*(i%3) or at.distance_squared_to(row[0].global_position)>1.63*1.63: continue
			if not game.clear_line(at+Vector3.UP,row[0].global_position+Vector3.UP): continue
			var swing=2.16+.06*(i%3)
			reach=2 if row[1]>=swing else 1
			hold=.45 if reach==2 else swing-row[1]+.08
			break
		if reach>strikes[i]: actor.play_action("attack" if reach==2 else "windup",hold)
		strikes[i]=reach
		if not actor.moving or travel>3.5: footsteps[i]=0.; continue
		if travel<.001: continue
		footsteps[i]+=travel
		if footsteps[i]<1.86: continue
		footsteps[i]=fmod(footsteps[i],1.86)
		var d=at.distance_squared_to(game.local_player.global_position)
		if d<distance: distance=d; nearest=i
	if nearest<0 or Time.get_ticks_msec()<next_step: return
	next_step=Time.get_ticks_msec()+88
	game.sound.spatial("step_heavy" if nearest%2==0 else "step",a.crowd[nearest].global_position,-14)
