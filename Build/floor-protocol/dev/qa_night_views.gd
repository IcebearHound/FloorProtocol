extends SceneTree
## Isolated lighting/pose rehearsal. The real platform and network cases
## also exercise this lens while the campaign and its HUD are active.
const Line=preload("res://scripts/campaign/night_junction.gd")
const Trial=preload("res://scripts/campaign/night_trial.gd")
const Capsize=Line.Capsize
const Signals=Line.Signals
const Lens=preload("res://scripts/campaign/night_lens.gd")
const Echo=preload("res://scripts/seventh_echo.gd")
var frame=0.
var authority=true
var walking_fov=76.
var head_bob=false
var health=83.
var downed=false
var revive_target=0
var c
var game
var sound
var samples={}
var vitals
var view
var players={}
var folder=""
var lens
var j=Line.make(1337)
var shots=0
var shared_sky: Sky
var model
var data={}
var member_tokens={1:"A"}
var local=true
var hits=0
var e

# Assemble B10 with the production boarding cut, doors and upholstery.
# Only the off-camera desk, inventory and interaction targets are fixtures.
class Depot extends RefCounted:
	const Assets=preload("res://scripts/campaign/five_day_assets.gd")
	const ORIGIN=Vector3.ZERO
	var preparation={"reserve":{"documents":{}}}
	var clinic={"medical_card":{"record_label":null}}
	var false_platform={"train":[]}
	var targets={}
	var map=Node3D.new()

	func anchor(key: String,_label: String,at: Vector3,_approach: Vector3):
		var target=Area3D.new()
		var collision=CollisionShape3D.new()
		collision.shape=BoxShape3D.new()
		target.add_child(collision)
		map.add_child(target)
		target.position=at
		targets[key]=target

	func fit_doors(_axis: float): pass

	func prepare(parent: Node):
		parent.add_child(map)
		map.hide()
		var below=Node3D.new()
		below.name="Underground"
		map.add_child(below)
		var station=load("res://huaiyin_v6/map/prefabs/metro_connected.tscn").instantiate()
		station.name="B10"
		station.transform=Transform3D(Basis(Vector3.UP,PI*.5),Vector3(17.873428,-11.47328,79.89))
		below.add_child(station)
		false_platform.architecture=self
		var shell=station.get_node("subway_car")
		var box=(shell.global_transform*shell.get_aabb()).grow(.08)
		for part in station.get_children():
			if not part is MeshInstance3D or str(part.name).begins_with("St"): continue
			if box.has_point((part.global_transform*part.get_aabb()).get_center()):
				false_platform.train.append({"node":part,"visible":true,"layers":{}})
		var car=preload("res://scripts/campaign/five_day_evacuation.gd").new()
		car.c=self
		car._world=weakref(self)
		car.props=map
		car.build_train()
		false_platform.erase("architecture")
		var fixtures=preload("res://scripts/campaign/line_fittings.gd").pendants(car.train_frame,car.windows.loops.position,car.pa_speaker)
		var lights=preload("res://scripts/campaign/field_hardware.gd").new()
		for pair in fixtures: lights.light(pair,Vector3(0,-.198,0),Color("c4e3d7"),.78,3.92)
		lights.free()
		car.train_frame.position.x=car.Departure.DISTANCE
		car.windows.glass.set_shader_parameter("metres",car.Departure.DISTANCE)
		return car

func _initialize():
	c=self; game=self; sound=self; vitals=self; view=self
	folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	call_deferred("run")

func effect(_key:String,_volume:float,_pitch:float=1.): pass

func check_centre(clip: String):
	if samples.is_empty(): return
	var player: AudioStreamPlayer=lens.stage.warning
	assert(is_instance_valid(player) and player.get_parent()==lens.stage)
	assert(player.bus==&"SFX" and player.stream==samples[clip] and player.volume_db<=-8.)

func check_score(row: Dictionary):
	if samples.is_empty(): return
	# An observer's own damage must not steal the pictured passenger's
	# track. The fixture intentionally has no timetable or next station.
	var campaign={"public":{"five_day":{"event":"E-02"}},"five_day":{"evacuation":{"journey":{"lens":lens}}}}
	var cue=Echo.witnessed(campaign,{"impact":{"left":.6}})
	if not j.film.is_empty():
		assert(cue=="film" and lens.score.level==0.)
	elif row.phase=="escape":
		assert(cue==j.rooms[row.room].kind and Echo.CUES[cue][0]=="rail_"+cue)
		assert(lens.score.level>=-9. and lens.score.level<=2.)
		if downed or Trial.caught(row): assert(lens.score.level<=-8.)
	elif row.phase in ["stop","leaving"]:
		assert(cue=="stop" and Echo.CUES[cue][0]=="rail" and lens.score.level==0.)
	else: assert(cue not in Line.SIDINGS)

func check_emitter(source: Node3D,clip: String):
	if samples.is_empty(): return
	assert(lens.stage.emitters.has(source))
	var player: AudioStreamPlayer3D=lens.stage.emitters[source]
	assert(player.get_parent()==source and player.stream==samples[clip])
	assert(player.get_world_3d()==lens.eye.get_world_3d() and player.get_world_3d()!=root.world_3d)
	assert(player.bus==&"SFX" and player.max_db==player.volume_db and player.volume_db<=-8.)

func max_health() -> float: return 100.
func busy() -> bool: return false
func rescue_hint(_j,_p) -> String: return ""
func passenger_name(_token: String) -> String: return "林宁"
func identity(id: int) -> String: return member_tokens[id]

# Only the health ledger is local. The actual host simulation must detect
# contact, repel the patient, lock controls and expire the bruise on its own.
func damage(_patient,amount: float) -> bool:
	hits+=1; health-=amount
	return true

func remote_clocks():
	var room={"kind":"ward","t":3.,"round_time":.15,"marks":0}
	var image=Lens.visual_room(room,4.)
	assert(is_equal_approx(image.t,3.+Lens.FRAME_LEAD) and image.round_time==.15)
	room.round_time=Signals.LOOK+.1
	image=Lens.visual_room(room,3.04)
	assert(is_equal_approx(image.round_time,Signals.LOOK+.14) and room.round_time==Signals.LOOK+.1)
	assert(room.t==3. and image.marks==0)
	room={"kind":"claim","t":1.,"drop_time":Signals.WEIGH-.02,"marks":1}
	assert(Lens.visual_room(room,1.11).drop_time==room.drop_time)
	room={"kind":"flood","t":3.,"act":"ram","beat":Capsize.WIND-.011,"marks":0}
	image=Lens.visual_room(room,3.09)
	assert(Capsize.rush(image)>0. and Capsize.rush(room)==0. and image.act=="ram")

func run():
	remote_clocks()
	if "--audio-qa" in OS.get_cmdline_user_args():
		var palette=preload("res://scripts/sound.gd")
		palette.ensure_buses()
		var clips=palette.effects([])
		for cue in Echo.RAIL_TEXTURES+["case_clasp","step_scrape","spindle_stop"]:
			samples[cue]=load(clips[cue])
			assert(samples[cue] is AudioStream)
	lens=Lens.new()
	root.add_child(lens)
	lens.install()
	if "--ward-motion" in OS.get_cmdline_user_args():
		var failure=await ward_motion()
		if not failure.is_empty(): push_error(failure)
		else: print("PASS WARD_MOTION shots=",shots)
		lens.queue_free()
		await process_frame
		quit(0 if failure.is_empty() else 1)
		return
	Line.register(j,["A","B"])
	for code in Line.CARS+Line.STATIONS:
		Line.open_room(j,"A",code,-1 if code in Line.CARS else 0)
		var a=j.people.A
		var r=j.rooms[a.room]
		if code=="ward": a.yaw=PI
		if code=="flood": a.pitch=-.197
		a.d=.377
		r.t=1.171
		await shot(code)
		if code=="switch": check_emitter(lens.stage.runner,"rail_horn")
		if code=="claim": check_emitter(lens.stage.creature,"rail_luggage")
		assert(lens.stage.gallery.kind==code and not lens.stage.gallery.preview)
		assert(lens.stage.gallery.vault.find_children("*","MultiMeshInstance3D",true,false).size()>=2)
		match code:
			"ward": r.d=-1.524
			"switch": r.t=3.; a.x=-.956*Trial.rail_side(r); a.d=4.16; a.yaw=-.221*Trial.rail_side(r)
			"print": r.t=3.422; a.d=3.06; a.x=.613
			"claim": a.x=2.43; a.d=2.66; a.yaw=.14; r.d=6.968; r.x=1.03
			"veil": r.t=4.112
			"hooks":
				a.d=1.48; a.x=Trial.gap(r,0); r.beat=Capsize.SNAP
			"flood":
				r.t=5.1; a.d=2.24; a.yaw=-.33
				Capsize.change(r,"ram")
				r.x=1.21; r.d=4.; r.beat=Capsize.WIND-.07
			"kiln": r.t=3.91; a.d=10.142
		await shot(code+"-near")
		if code=="hooks": check_emitter(lens.stage.arms[lens.stage.striker],"rail_chain")
		if code=="veil":
			check_centre("rail_chime")
			for i in [0,3]: check_emitter(lens.stage.gallery.rotors[i],"rail_bow")
		if code=="kiln":
			for i in [0,1]: check_emitter(lens.stage.gallery.rotors[i],"rail_furnace")
		if code=="flood": check_emitter(lens.stage.creature,"rail_suck")
		await shot(code+"-contact",false,true)
		assert(lens.clinch.visible and lens.clinch.skin.is_visible_in_tree())
		if code=="ward": assert(not lens.stage.creature.is_visible_in_tree())
		a.hurt=Trial.BRUISE-Trial.HOLD
		lens.present(self,j,"A",self,a,false,.016)
		assert(not lens.clinch.visible)
		if code=="ward": assert(lens.stage.creature.is_visible_in_tree())
		a.hurt=Trial.BRUISE
		lens.present(self,j,"A",self,a,true,.016)
		assert(not lens.clinch.visible)
		if code=="ward": assert(lens.stage.creature.is_visible_in_tree())
		a.hurt=0.
		if code in ["hooks","flood"]: await capsize_views(a,r)
		else: await machinery_views(a,r)
		if code=="ward":
			# The same floor and exit are seen from a fallen teammate’s
			# half-metre spectator camera, with the local HUD suppressed.
			a.yaw=0.; r.d=-4.4; downed=true
			await shot("ward-floor",true)
			downed=false
		Line.leave(j,"A")
	e=Depot.new().prepare(root)
	boarding_gap(e.ride.aisle)
	var actual=0
	var cabin
	for i in 6:
		var place=Line.stop(j,i)
		if place==Line.SAFE: actual=i
		Line.start(j,"A",i,"stop")
		await shot("stop-"+place)
		var stage=lens.stage
		assert(stage.reveal_at<0.)
		j.people.A.yaw=PI*.5
		await shot("side-"+place,false,false,2.17)
		if place!=Line.SAFE:
			assert(stage.concealed.visible==(stage.incident.look==Line.Tells.SIDE))
		j.people.A.yaw=PI
		await shot("rear-pane-"+place,false,false,2.78)
		var pane=lens.cabin.glass.get_shader_parameter("false_pane")
		assert(pane.x==stage.incident.get("pane",0))
		assert(e.windows.glass.get_shader_parameter("false_pane")!=pane or pane.x==0.)
		j.people.A.yaw=0.
		await shot("rechecked-"+place,false,false,3.42)
		if place==Line.SAFE:
			assert(stage.reveal_at<0. and stage.first_bank.visible)
		else:
			assert(stage.concealed.visible and stage.reveal_at>=0.)
			if stage.changed_bank: assert(stage.changed_bank.visible and not stage.first_bank.visible)
		assert(not lens.stage.gallery) # No silhouette gives away a wrong ticket.
		if i==0:
			cabin=lens.cabin
			assert(cabin.leaves.size()==2 and cabin.lamp.emission_enabled)
			assert(cabin.lamp!=e.keepsake.lamp and not e.keepsake.lamp.emission_enabled)
			assert(cabin.find_children("*","CollisionObject3D",true,false).is_empty())
			assert(cabin.find_children("*","AudioStreamPlayer3D",true,false).is_empty())
			assert(cabin.glass!=e.windows.glass and cabin.glass.get_shader_parameter("island"))
			assert(e.windows.glass.get_shader_parameter("metres")==e.Departure.DISTANCE)
			for key in ["subway_car","seats","Railing_V_004","Glass_002","RedUmbrella","StrapsAndRails","FourCrossings","TubeLight2"]:
				var source=e.train_frame.get_node(key)
				var skin=cabin.get_node(key)
				assert(source.mesh==skin.mesh and source.transform==skin.transform)
			assert(cabin.get_node("GrabLoops").multimesh==e.windows.loops.multimesh)
			assert(cabin.get_node("BoardingDoorLens").get_active_material(0)==cabin.lamp)
			var centre=cabin.get_node("GrabLoops").global_position
			assert(cabin.glass.get_shader_parameter("origin").is_equal_approx(centre))
			assert(absf(centre.x)<.01 and absf(centre.z-.236)<.01)
			var wall=lens.stage.root.find_child("LS_Plaster",true,false)
			var shell=cabin.get_node("subway_car")
			assert(wall and (wall.global_transform*wall.mesh.get_aabb()).end.z<(shell.global_transform*shell.mesh.get_aabb()).position.z-.1)
			for side in [-1,1]:
				j.people.A.yaw=side*PI*.5
				await shot("stop-aisle-"+str(side))
				j.people.A.x=-side*6.42
				await shot("stop-end-bench-"+str(side))
				assert(is_equal_approx(lens.eye.position.x,j.people.A.x))
				j.people.A.x=0.
			j.people.A.yaw=0.
			j.people.A.phase="leaving"
			await shot("stop-closing",false,false,.64)
			assert(not cabin.lamp.emission_enabled)
			for leaf in cabin.leaves: assert(leaf.node.position.is_equal_approx(leaf.closed))
		assert(lens.cabin==cabin and cabin.is_visible_in_tree())
		for leaf in e.train_doors:
			if not leaf.boarding: continue
			var skin=cabin.get_node(str(leaf.node.name))
			assert(leaf.node.position==leaf.closed)
			assert(skin.position.is_equal_approx(e.leaf_position(leaf,0. if i==0 else 1.)))
	# Cover both angles and both positions on the shutter. Use a fresh
	# serial for every set, and the same serial while a motor is running.
	Line.leave(j,"A")
	Line.first_stops(j,{"A":true,"B":true})
	var turn=j.turnback
	Line.start(j,"A",turn.cue,"snatch")
	await shot("seized",false,false,1.693)
	Line.start(j,"A",turn.cue,"witness")
	await shot("pulled-away",false,false,2.31)
	Line.start(j,"A",turn.cue,"call")
	await shot("return-car")
	Line.start(j,"A",turn.cue,"reverse")
	await shot("moving-back",false,false,2.2)
	await shot("siding",false,false,4.861)
	assert(lens.cabin==cabin and cabin.lamp.emission_enabled)
	var original=turn.spurs.A
	for code in Line.SIDINGS:
		turn.spurs.A=code
		Line.start(j,"A",turn.cue,"reverse")
		await shot("return-"+code,false,false,4.92)
		assert(lens.cabin==cabin and lens.stage.gallery.kind==code and lens.stage.gallery.preview)
	turn.spurs.A=original
	turn.state="locked"
	Line.at_lock(j,"A")
	await shot("latch")
	assert(not cabin.is_visible_in_tree())
	turn.opened_by="A"
	turn.state="released"; turn.lift=.682
	await shot("latch-lifting")
	turn.lift=Line.LIFT
	Line.start(j,"A",actual,"gate")
	await shot("gate")
	Line.start(j,"A",actual,"safe")
	Line.start(j,"B",actual,"safe")
	j.film={"serial":Line.next(j),"t":0.,"seen":{}}
	for t in [1.12,3.15,4.51,6.39,8.26,10.47]:
		frame=t
		j.film.t=t
		await shot("film-%04d"%roundi(t*100))
	print("PASS NIGHT_VIEWS shots=",shots)
	e.props.queue_free()
	lens.queue_free()
	await process_frame
	quit()

func machinery_views(a: Dictionary,r: Dictionary):
	var deck=lens.stage.machinery
	match r.kind:
		"ward":
			for i in 2:
				r.marks=i
				a.d=Signals.ROUNDS[i]+1.67; a.x=-Signals.round_side(r)
				a.yaw=PI; a.pitch=-.147
				r.round_time=Signals.LOOK+.92
				await shot("ward-siren-"+str(i))
				check_centre("rail_nurse")
				check_emitter(lens.stage.gallery.subject,"rail_ironlung")
				assert(lens.score.level< -4.)
				assert(deck.ready.visible and deck.moving.position.x*a.x>0.)
				assert(deck.moving.position.z>-a.d+4.)
				r.round_time=Signals.LOOK+Signals.SIREN+.503
				await shot("ward-trolleys-"+str(i))
				check_emitter(deck.carts[0],"rail_castor")
				for n in deck.carts.size():
					assert(absf(deck.carts[n].position.z+Signals.bed_depth(r,n))<.01)
			r.marks=2; r.round_time=0.
			a.d=17.64; a.pitch=-.265
			await shot("ward-retreat")
			assert(deck.moving.visible and deck.moving.position.x==0. and not deck.danger.visible)
		"kiln":
			r.variant=2; r.chimes=1
			a.x=Trial.shade(r,1); a.d=9.78; a.pitch=.251
			r.t=Signals.POUR+(.32 if a.x>0. else .37)
			await shot("kiln-ring")
			assert(deck.waves[0].visible and not deck.waves[1].visible)
			assert(deck.seals[1].visible and not deck.seals[0].visible)
			r.t=Signals.POUR+Signals.ECHO+.312
			await shot("kiln-echo")
			check_emitter(deck.waves[1],"rail_foundry")
			check_centre("rail_heat")
			assert(deck.waves[0].visible and deck.waves[1].visible)
		"claim":
			a.x=2.12; a.d=10.27; a.yaw=0.; a.pitch=.212; r.marks=1
			await shot("claim-bait")
			assert(deck.ready.visible and not deck.danger.visible)
			r.drop_time=Signals.WEIGH*.69
			await shot("claim-weigh")
			assert(not deck.danger.visible and deck.ready.visible)
			r.drop_time=Signals.DROP-.23
			Trial.place(r,Signals.PRESS)
			await shot("claim-descent")
			check_centre("rail_pawl")
			r.drop_time=Signals.DROP+.081
			a.pitch=-.16
			await shot("claim-stamp")
			check_emitter(deck.moving,"rail_press")
			assert(deck.danger.visible and deck.moving.position.y<.09)
			assert(lens.stage.creature.scale.y<.05)
		"switch":
			r.t=Signals.CROSSING+2.46
			a.x=-Signals.rail_side(r); a.d=15.83; a.yaw=PI
			await shot("switch-behind")
			assert(lens.stage.runner.basis.z.z<-.99)
			r.t=2.*Signals.CROSSING+2.067
			a.x=0.; a.d=14.43; a.yaw=0.
			await shot("switch-twins")
			check_emitter(lens.stage.runner,"rail_train")
			check_emitter(lens.stage.counter,"rail_train")
			assert(lens.stage.runner.visible and lens.stage.counter.visible)
			assert(lens.stage.mandibles.size()==2 and lens.stage.mandibles[0].scale.y>1.)
			assert(absf(lens.stage.runner.position.x-Signals.SPLIT)<.01 and absf(lens.stage.counter.position.x+Signals.SPLIT)<.01)
			r.t=2.*Signals.CROSSING+2.85
			lens.present(self,j,"A",self,a,false,.016)
			check_emitter(lens.stage.portal,"rail_points")
			lens.suspend()
			assert(not lens.room.audio_listener_enable_3d)
			for speaker in lens.stage.emitters.values(): assert(not speaker.playing)
			r.t=3.*Signals.CROSSING
			await shot("switch-land")
			assert(not lens.stage.runner.visible and not lens.stage.counter.visible and lens.stage.portal.position.y==0.)
		"print":
			r.t=Signals.EXPOSURES[0]+.89
			a.d=Trial.pool(r).y-1.76; a.x=0.; a.pitch=-.42
			await shot("print-transfer")
			check_emitter(lens.stage.trespasser,"rail_reel")
			assert(lens.stage.trespasser.visible and lens.stage.spare.visible and lens.stage.change_arrow.visible)
			assert(absf(lens.stage.spare.position.x-Signals.second_pool(r).x)<.01)
			assert(lens.stage.spare.position.z<lens.stage.enlarger.position.z-2.)
			r.t=Signals.EXPOSURES[0]+Signals.SHUTTER+.005
			a.pitch=.28
			await shot("print-blink")
			check_centre("rail_shutter")
			check_emitter(lens.stage.gallery.subject,"rail_flash")
			assert(lens.score.level<=-7.9)
			if not samples.is_empty():
				lens.suspend()
				assert(not lens.stage.warning.playing)
				lens.present(self,j,"A",self,a,false,.016)
				assert(not lens.stage.warning.playing)
			assert(not lens.stage.pool_mark.visible and lens.lens.get_shader_parameter("negative")>.99)
		"veil":
			r.t=3.997; r.d=19.; a.pitch=.0; a.d=Signals.procession(r)-4.17
			await shot("veil-procession")
			assert(lens.stage.gallery.subject.visible and absf(lens.stage.gallery.subject.position.z+Signals.procession(r))<.01)
			a.d=Signals.procession(r); a.pitch=-.75
			await shot("veil-bow")
			check_emitter(lens.stage.gallery.subject,"rail_silk")
			assert(lens.eye.position.y<1.14 and Signals.under_poles(a,r))

func capsize_views(a: Dictionary,r: Dictionary):
	if r.kind=="hooks":
		a.d=5.93; a.x=0.; a.yaw=PI
		Capsize.change(r,"behind")
		r.x=0.; r.d=4.54; r.beat=2.7
		await shot("hooks-over-shoulder")
		check_emitter(lens.stage.creature,"rail_drag")
		Capsize.change(r,"roll")
		head_bob=true
		r.beat=Capsize.TURN*.37
		await shot("hooks-rolling")
		check_emitter(lens.stage.gallery.rotors[1 if r.side>0. else 3],"rail_inversion")
		head_bob=false
		r.beat=Capsize.TURN
		a.yaw=0.; a.pitch=.44
		await shot("hooks-inverted")
		var arrow=lens.stage.arrows[1].global_position
		assert(arrow.y>3. and absf(arrow.x-Trial.gap(r,1))<.01)
		Capsize.change(r,"perch")
		a.x=Trial.gap(r,2); a.d=9.81; a.pitch=.51
		await shot("hooks-above")
		check_emitter(lens.stage.creature,"rail_chain")
		Capsize.change(r,"shriek")
		r.beat=Capsize.DUCK*.69
		await shot("hooks-swoop")
		Capsize.change(r,"flight")
		a.d=12.31; a.pitch=-.27; r.d=9.7
		await shot("hooks-last-gap")
		assert(is_equal_approx(lens.stage.machinery.moving.position.x,Capsize.escape_lane(r,Trial.gap(r,2))))
		assert(lens.stage.gallery.vault.global_basis.is_equal_approx(Basis.IDENTITY))
	else:
		Capsize.change(r,"reverse")
		r.marks=1; r.beat=Capsize.TURN*.5
		a.d=5.03; a.pitch=.09; a.yaw=0.
		await shot("flood-rising")
		check_emitter(lens.stage.tide,"rail_reflux")
		Capsize.change(r,"ram")
		a.x=-1.04; a.d=10.72; a.pitch=.32; a.yaw=PI
		r.t=10.; r.x=-1.21; r.d=11.; r.beat=Capsize.WIND-.1
		await shot("flood-ceiling")
		assert(lens.stage.tide.position.y>2.5 and lens.stage.creature.position.z>-a.d)
		a.x=.13; a.pitch=.05; r.beat=Capsize.WIND+.27
		await shot("flood-dodge")
		assert(absf(lens.stage.creature.position.x-Capsize.mouth(r).x)<.01)
		a.d=12.17; a.x=.014; a.yaw=0.; a.pitch=.012
		r.marks=2; r.x=.83; r.d=15.22
		Capsize.change(r,"last")
		await shot("flood-adult")
		assert(lens.stage.portal.position.y<-4. and not Trial.open(r))
		a.d=13.58; a.x=-1.22; a.pitch=.079
		Capsize.change(r,"bite")
		r.beat=Capsize.wind(r)+.231
		await shot("flood-breaker")
		check_emitter(lens.stage.creature,"rail_jaw")
		assert(lens.stage.machinery.ready.visible and lens.stage.machinery.ready.position.x<0.)
		r.beat=Capsize.wind(r)+Capsize.DASH+Capsize.RESURFACE+.02
		await shot("flood-gate")
		assert(is_zero_approx(lens.stage.portal.position.y) and not lens.stage.locked.visible)

# Exercise the same measured B10 floor as the host and the prediction path.
func boarding_gap(aisle):
	var a=Line.start(Line.make(0),"A",0,"stop")
	Trial.move(a,{},Vector2.UP,true,.6,0.,aisle)
	assert(a.d>1.1 and a.d<1.35) # walk up to the door but not through it
	a.age=Line.OPEN
	for side in [-1,1]:
		for hz in [15,60]:
			Trial.place(a,Vector2.ZERO)
			for i in 3*hz: Trial.move(a,{},Vector2(side,0),true,1./hz,0.,aisle)
			assert(a.x*side>11. and a.x*side<11.3)
		for x in [2.,8.85]:
			for direction in [Vector2.UP,Vector2.DOWN]:
				Trial.place(a,Vector2(side*x,0.))
				Trial.move(a,{},direction,true,.6,0.,aisle)
				var reach=(a.d-aisle.stop_origin.y)*-direction.y
				assert(reach>.68 and reach<.89)
		Trial.place(a,Vector2(6.5*side,0.))
		Trial.move(a,{},Vector2.UP,true,.6,0.,aisle)
		assert(a.d>1.1 and a.d<1.35) # space between benches, closed outer door
		Trial.place(a,Vector2(.43*side,1.43))
		Trial.move(a,{},Vector2(side,-1.),true,.4,0.,aisle)
		assert(absf(a.x)<=aisle.EXIT_HALF+.001 and a.d>2.)
	assert(aisle.poles.size()==4)
	for post in aisle.poles:
		var pole=aisle.stop_origin+Vector2(-post.x,post.y)
		var blocked=aisle.at_stop(pole+Vector2.LEFT*.55,true,Vector2.RIGHT)
		assert(blocked.x<pole.x-.29)
	assert(aisle.at_stop(Vector2(2.,1.1),true).y<.6) # old save in a seat
	Trial.place(a,Vector2(0.,1.95))
	Trial.close_doors(a,aisle)
	assert(a.phase=="leaving" and a.d<1.35)

func shot(label:String,observing:=false,contact:=false,age:=1.68):
	var row=j.people.A
	row.age=age
	for i in 5:
		if contact: row.hurt=Trial.BRUISE-(.028+.058*i)
		lens.present(self,j,"A",self,row,observing,.058 if contact else .1)
		await process_frame
	var env=lens.eye.environment
	check_score(row)
	assert(lens.room.audio_listener_enable_3d==(row.phase=="escape" and j.film.is_empty()))
	if not shared_sky: shared_sky=env.sky
	assert(shared_sky and env.sky==shared_sky and shared_sky.radiance_size==Sky.RADIANCE_SIZE_64)
	assert(env.tonemap_mode==Environment.TONE_MAPPER_AGX and not env.ssil_enabled)
	assert(lens.room.anisotropic_filtering_level==root.anisotropic_filtering_level)
	if root.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2:
		assert(lens.room.screen_space_aa==Viewport.SCREEN_SPACE_AA_FXAA)
	if not folder.is_empty() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var error=root.get_texture().get_image().save_webp(folder.path_join(label+".webp"),true,.91)
		if error!=OK: push_error("Cannot capture "+label)
	shots+=1

func ward_motion() -> String:
	if DisplayServer.get_name()=="headless" or folder.is_empty() or not DirAccess.dir_exists_absolute(folder):
		return "Ward motion needs a rendered viewport and a test output directory"
	model=self; players[1]=self
	data={"stage":"home","five_day":{"event":"E-02","world":{"evacuation":{"junction":j}}}}
	Line.register(j,["A"])
	for angle in ["forward","face","tilt","low"]:
		Line.open_room(j,"A","ward",0)
		var problem=await ward_chase(angle)
		if not problem.is_empty(): return angle+": "+problem
		Line.leave(j,"A")
	return ""

func ward_chase(angle: String) -> String:
	var trip=preload("res://scripts/campaign/night_transfer.gd").new()
	trip.setup(self)
	var dt=1./60.
	var row=j.people.A
	var room=j.rooms[row.room]
	var impact=-1; var release=-1
	var at_hit=Vector2.ZERO
	var trace=[]
	var turned=false
	var pitch={"forward":-.055,"face":-.055,"tilt":-.37,"low":-.94}[angle]
	health=83.; hits=0
	for tick in 300:
		await process_frame
		var gap=Trial.point(row).distance_to(Trial.point(room))
		# Leave the spawn grace behind. Looking level freezes the pursuer,
		# so in that view the passenger must walk into contact instead.
		if angle!="forward" and gap<2. and row.guard<=0.: turned=true
		var look=Vector2(PI if turned else 0.,pitch if turned else -.055)
		var axis=Vector2.UP if row.age<1.8 or (turned and angle in ["face","tilt"]) else Vector2.ZERO
		if impact>=0: axis=Vector2.DOWN if turned else Vector2.UP
		trip.accept(1,int(row.serial),axis,look,false)
		trip.simulate(j,dt)
		lens.present(self,j,"A",self,row,false,dt)
		var distance=Trial.point(row).distance_to(Trial.point(room))
		if impact<0 and hits>0:
			impact=tick; at_hit=Trial.point(row)
			if gap>1.01 or not is_equal_approx(distance,4.6) or not Trial.caught(row): return "hit without approach and full knockback"
			if (angle!="forward")!=turned: return "missed the turn before impact"
		if Trial.caught(row)!=lens.clinch.visible: return "portrait does not match the control lock at tick "+str(tick)
		if lens.stage.creature.is_visible_in_tree()==lens.clinch.visible: return "expected one patient at tick "+str(tick)
		if lens.clinch.visible and (not lens.clinch.skin.is_visible_in_tree() or lens.guide.visible): return "missing face or overlapping guide"
		if not is_equal_approx(lens.lens.get_shader_parameter("bruise"),row.hurt): return "lens tint differs from the hit countdown"
		if Trial.caught(row) and not Trial.point(row).is_equal_approx(at_hit): return "movement during the hold"
		if impact>=0 and release<0 and not Trial.caught(row): release=tick
		if gap>1.25 and impact<0: continue
		await RenderingServer.frame_post_draw
		var name="ward-"+angle+"-%03d.webp"%tick
		if root.get_texture().get_image().save_webp(folder.path_join(name),true,.91)!=OK: return "cannot capture "+name
		shots+=1
		var actor=lens.stage.creature.position
		var shown=Trial.point(row).distance_to(Vector2(actor.x,-actor.z))
		trace.append({"image":name,"tick":tick,"gap_m":distance,"drawn_gap_m":shown,"hurt":row.hurt,"clinch":lens.clinch.visible,"in_aisle":lens.stage.creature.is_visible_in_tree(),"pitch":row.pitch,"yaw":row.yaw})
		if impact>=0 and tick-impact>=54: break
	if impact<0 or hits!=1 or not is_equal_approx(health,83.-Trial.HIT.ward): return "expected exactly one ordinary ward hit"
	if release!=impact+ceili(Trial.HOLD/dt) or row.hurt>0. or row.d<=at_hit.y: return "control or red fade did not recover"
	var file=FileAccess.open(folder.path_join("ward-"+angle+".json"),FileAccess.WRITE)
	if not file: return "cannot write the frame index"
	file.store_string(JSON.stringify({"hz":60,"impact_tick":impact,"release_tick":release,"frames":trace},"\t"))
	file.close()
	print("WARD_MOTION ",angle," impact=",impact," release=",release," frames=",trace.size())
	return ""
