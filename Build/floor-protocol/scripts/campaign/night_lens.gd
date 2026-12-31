extends "res://scripts/campaign/breath_lens.gd"
## This optical stage also renders a live teammate's journey. Select a
## passenger before choosing their room; never show a spectator's own seat.
const Stage=preload("res://scripts/campaign/night_stage.gd")
const Carriage=preload("res://scripts/campaign/night_carriage.gd")
const Cue=preload("res://scripts/campaign/night_guide.gd")
const Cut=preload("res://scripts/campaign/night_cut.gd")
const Line=preload("res://scripts/campaign/night_junction.gd")
const Trial=preload("res://scripts/campaign/night_trial.gd")
const Capsize=Line.Capsize
const Signals=Line.Signals
const FRAME_LEAD=.132
const Clinch=preload("res://scripts/campaign/night_clinch.gd")
var clinch: Clinch
var store=preload("res://scripts/campaign/night_forge.gd").new()
var stage
var cabin: Carriage
var film
var guide
var key=""
var local_age=0.
var elapsed=0.
var previous={}
var last_step=0.
var fallen_time=0.
var foot=0
var witness=Vector3.ZERO

func install():
	open("LastService",8)
	lens.shader=preload("res://shaders/last_service.gdshader")
	eye.near=.034
	room.positional_shadow_atlas_16_bits=false
	sync_optics()
	guide=Cue.new()
	add_child(guide)
	guide.open()

func sync_optics():
	var main=get_tree().root
	room.positional_shadow_atlas_size=mini(2048,main.positional_shadow_atlas_size)
	room.anisotropic_filtering_level=main.anisotropic_filtering_level
	# The full-screen carriage is composited *after* the player's FSR2.
	# It has no temporal history of its own. Smooth its rails and wires
	# without another temporal upscaler or a multisampled shadow scene.
	room.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA if main.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2 else main.screen_space_aa

func suspend():
	if room.audio_listener_enable_3d:
		stage.hush()
		room.audio_listener_enable_3d=false
	hide()
	room.render_target_update_mode=SubViewport.UPDATE_DISABLED

func change(route,token: String,j: Dictionary,row: Dictionary,r: Dictionary,id: String,code: String,sound):
	if stage:
		set_root.remove_child(stage)
		stage.queue_free()
	key=id
	stage=Stage.new()
	stage.store=store
	set_root.add_child(stage)
	var aboard=code in ["stop","snatch","witness","call","reverse"]
	if aboard and not cabin:
		cabin=Carriage.new()
		set_root.add_child(cabin)
		cabin.install(route.e)
	if cabin: cabin.visible=aboard
	stage.cabin=cabin
	stage.build(eye,"gate" if code=="film" else code,r,j,row,token,route)
	clinch=null
	if code in Trial.HIT:
		clinch=Clinch.new()
		stage.add_child(clinch)
		clinch.install(stage,code)
	film=null
	local_age=0.; previous={}
	last_step=row.step; foot=0; elapsed=0.; fallen_time=0.
	witness=Vector3(row.x,1.579,-row.d)
	if code=="film":
		film=Cut.new()
		film.store=store
		stage.add_child(film)
		film.setup(stage,j)
		return
	var cue={"stop":"metro_chime","gate":"lift_chime","safe":"case_clasp","hooks":"lung_tangle","flood":"lung_wash","ward":"lung_draw","kiln":"lung_joists","claim":"lung_parcel","veil":"bell",
		"snatch":"metro_chime","witness":"metro_chime","call":"lift_seal","reverse":"metro_depart",
		"lock":"locker_rattle","switch":"metro_arrival","print":"lung_shutter"}
	sound.effect(cue[code],-11.,.866 if code=="veil" else 1.)

func passage_audio(sound,j: Dictionary,t: float):
	var last=previous.get("age",0.)
	previous.age=t
	match stage.kind:
		"stop":
			if last<Line.STOP_TIME-Line.WARNING and t>=Line.STOP_TIME-Line.WARNING:
				sound.effect("metro_chime",-14.)
		"snatch","witness":
			if last<.684 and t>=.684: sound.effect("step_scrape",-8.,.731)
			if last<1.472 and t>=1.472: sound.effect("attack_hit",-10.,.84)
			if last<1.777 and t>=1.777: sound.effect("lung_filament",-11.,.71)
			if last<3.119 and t>=3.119: sound.effect("lift_seal",-10.)
		"reverse":
			if last<2.941 and t>=2.941: sound.effect("metro_arrival",-17.,1.072)
			if last<4.096 and t>=4.096: sound.effect("metro_chime",-12.)
		"lock":
			if last>0. and j.turnback.lift>0. and previous.get("lift",0.)==0.:
				sound.effect("spindle_return",-7.,.835)
			if previous.get("lift",0.)<Line.LIFT and j.turnback.lift>=Line.LIFT:
				sound.effect("lift_chime",-13.)
			previous.lift=j.turnback.lift

func passage_camera(bob: bool,t: float) -> float:
	match stage.kind:
		"snatch","witness":
			var reach=smoothstep(.68,1.587,t)
			var grip=smoothstep(1.426,1.68,t)
			var drag=smoothstep(1.736,3.153,t)
			var impact=(grip-drag) if bob else 0.
			if stage.kind=="snatch":
				eye.position=Vector3(.042*impact,1.579-.169*drag,.071-3.371*drag)
				eye.rotation=Vector3(-.057+.116*reach+.212*drag,.03*impact,-.143*impact)
				eye.fov=lerpf(eye.fov,67.,reach)
			else:
				# Look between the two B10 stanchions, not through the right one.
				eye.position=Vector3(.36,1.601,.52+.09*impact)
				eye.rotation=Vector3(-.127+.072*drag,.413-.262*drag,.057*impact)
			return smoothstep(3.179,Line.GRAB,t)
		"call","reverse":
			var go=stage.kind=="reverse"
			var step=smoothstep(4.887,Line.REVERSE,t) if go else 0.
			var rumble=sin(t*12.83)*.017*smoothstep(0.,.85,t)*(1.-smoothstep(3.42,4.57,t)) if bob and go else 0.
			eye.position=Vector3(.012+rumble,1.579+rumble,.414-2.248*step)
			eye.rotation=Vector3(-.021-.069*step,rumble,.51*rumble)
			eye.fov=76.
			if go: return smoothstep(5.244,Line.REVERSE,t)
	return 0.

func space_audio(sound,row,r,who):
	if not who.downed and row.step-last_step>.905:
		last_step=row.step
		foot+=1
		var shoe="step_metal" if stage.kind in ["kiln","hooks","switch","lock"] else "lung_drip" if stage.kind=="flood" else "step"
		sound.effect(shoe,-20.,.949 if foot%2 else 1.06)
	if r.is_empty(): return
	var clock=previous.get("t",0.)
	var marks=previous.get("marks",0)
	var act=r.get("act","")
	var changed=previous.get("act","")!=act
	var beat=r.get("beat",0.)
	var last=0. if changed else previous.get("beat",0.)
	match r.kind:
		"switch":
			var leg=Signals.run(r)
			var prior_leg=previous.get("leg",leg)
			if leg!=prior_leg:
				# The rails reuse one car. Don't carry the previous axle
				# across the listener when the return trip is positioned.
				stage.hush()
				if leg<3: sound.effect("spindle_return",-11.,1.17 if leg==1 else .71)
			var distance=Signals.car_offset(r,row.d)
			var old=previous.get("head",distance) if prior_leg==leg else -50.
			if leg<3 and distance>=-7.46 and old< -7.46:
				if leg==2:
					stage.foley(sound,stage.runner,"other_axle",-13.,.91,.66,5.1)
					stage.foley(sound,stage.counter,"other_axle",-13.,1.19,.66,5.1)
				else: stage.foley(sound,stage.runner,"other_axle",-10.,.79 if leg==1 else 1.07,.66,5.1)
			if leg<3 and distance>=-.11 and old<-.11:
				sound.effect("lung_joists",-12.,.81 if leg==2 else 1.1)
			if Trial.board_clear(r) and not previous.get("clear",true):
				sound.effect("lift_seal",-10.)
				sound.effect("metro_depart",-17.,1.13)
			previous.head=distance; previous.leg=leg; previous.clear=Trial.board_clear(r)
		"print":
			var age=Signals.exposure(r)
			var before=previous.get("exposure",-1.)
			if age<0. and before>=0.: stage.hush()
			if age>=0. and before<0.: stage.foley(sound,stage.trespasser,"other_sheet",-9.,.692,1.32)
			elif age>=Signals.SHUTTER and before<Signals.SHUTTER: sound.effect("lung_shutter",-8.,1.13)
			elif not Trial.inside_light(row,r) and previous.get("lit",true): sound.effect("lung_filament",-13.,.869)
			elif floori(clock*1.8)!=floori(r.t*1.8):
				stage.foley(sound,stage.spare if age>=0. else stage.enlarger,"case_clasp",-18.,.925,2.71)
			previous.exposure=age
		"veil":
			if Trial.lantern(r)<fmod(clock,Signals.SEDAN): stage.hush()
			if Trial.lantern(r)>=Signals.BELL and fmod(clock,Signals.SEDAN)<Signals.BELL: sound.effect("bell",-9.,.71)
			if Trial.lantern(r)>=Signals.STILL and fmod(clock,Signals.SEDAN)<Signals.STILL: sound.effect("sleeve_swish",-13.,.628)
			var passing=Signals.procession(r)-row.d
			if passing<2.71 and previous.get("poles",passing)>=2.71:
				sound.effect("strike_silk",-9.,.818)
				stage.foley(sound,stage.gallery.subject,"other_thread",-12.,1.176)
			previous.poles=passing
		"kiln":
			var cycle=Trial.furnace(r)
			var then=fmod(clock,Signals.BELL_PERIOD)
			if cycle>=Signals.POUR-.807 and then<Signals.POUR-.807: sound.effect("lung_filament",-12.,.8)
			if cycle>=Signals.POUR and then<Signals.POUR:
				stage.foley(sound,stage.machinery.waves[0],"other_bellows",-10.,.679,0.,8.6)
			if Signals.double_bell(r) and cycle>=Signals.POUR+Signals.ECHO and then<Signals.POUR+Signals.ECHO:
				stage.foley(sound,stage.machinery.waves[1],"other_bellows",-11.,.97,0.,8.6)
			var age=Signals.wave(r,row.d)
			var prior=previous.get("wave",age)
			if (age>=0. and prior<0.) or (Signals.double_bell(r) and age>=Signals.ECHO and prior<Signals.ECHO):
				sound.effect("lung_squall",-17. if Trial.shelter(row,r) else -9.,.834)
			if r.chimes>previous.get("chimes",r.chimes): sound.effect("bell",-9.,.706+r.chimes*.149)
			previous.wave=age; previous.chimes=r.chimes
		"ward":
			var time=r.round_time
			if time>=Signals.LOOK and previous.get("round",0.)<Signals.LOOK: sound.effect("lift_chime",-9.,1.33)
			if time>=Signals.LOOK+Signals.SIREN and r.marks<2:
				var passed=0
				for i in Signals.BEDS:
					if Signals.bed_depth(r,i)>row.d-1.697: passed+=1
				if passed>previous.get("passed",0):
					stage.foley(sound,stage.machinery.carts[passed-1],"other_bed",-11.,.773+.156*passed,.81)
				previous.passed=passed
			else: previous.passed=0
			if marks<r.marks: sound.effect("spindle_stop",-10.,1.12)
			if time<Signals.LOOK and not Trial.watched([row],r) and floori(clock*3.8)!=floori(r.t*3.8):
				stage.foley(sound,stage.creature,"step_scrape",-8.,.73,.24)
			previous.round=time
		"flood":
			if marks!=r.marks:
				sound.effect("spindle_return",-10.)
				sound.effect("lung_wash",-13.)
			if Capsize.charging(r):
				if changed: sound.effect("lung_draw",-8.,.71 if r.marks else 1.09)
				if Capsize.breaking(r) and changed: sound.effect("strike_gulp",-9.,.597)
				if last<Capsize.wind(r) and beat>=Capsize.wind(r): stage.foley(sound,stage.creature,"lung_spit",-8.,1.21)
				if act=="ram" and last<Capsize.WIND+.35 and beat>=Capsize.WIND+.35:
					stage.foley(sound,stage.drains[int(r.marks)],"spindle_stop",-8.,.75)
			elif act=="lure" and r.marks and changed: sound.effect("lung_drip",-7.,.66)
		"hooks":
			if act=="swing":
				if beat>0. and (last==0. or last>beat): stage.foley(sound,stage.arms[stage.striker],"other_ratchet",-10.,.86,-.52)
				if last<Capsize.SNAP-.16 and beat>=Capsize.SNAP-.16: sound.effect("sleeve_swish",-7.,.71)
			elif changed:
				match act:
					"behind": sound.effect("lung_tangle",-7.,.68)
					"roll","fall": sound.effect("metro_depart",-9.,.54 if act=="roll" else 1.17)
					"perch": stage.foley(sound,stage.creature,"lung_filament",-10.,.69,-.68)
					"shriek": sound.effect("lung_squall",-9.,.82)
					"flight": sound.effect("locker_rattle",-8.,.81)
			elif act in ["behind","flight"] and floori(beat*3.7)!=floori(last*3.7):
				stage.foley(sound,stage.creature,"step_scrape",-8.,.73,-1.14,1.7)
		"claim":
			var prior=previous.get("drop",0.)
			if r.drop_time>0. and prior<=0.: sound.effect("case_clasp",-11.,1.192)
			if r.drop_time>=Signals.WEIGH and prior<Signals.WEIGH: sound.effect("other_ratchet",-8.,.81)
			if r.drop_time>=Signals.DROP and prior<Signals.DROP:
				stage.foley(sound,stage.machinery.moving,"other_stamp",-8.,.66,.233)
				sound.effect("spindle_stop",-11.,.937)
			elif marks!=r.marks: sound.effect("case_clasp",-9.)
			elif floori(clock*1.7)!=floori(r.t*1.7) and not Signals.pressing(r):
				stage.foley(sound,stage.creature,"locker_rattle",-10.,.819,1.02)
			previous.drop=r.drop_time
	previous.t=r.t; previous.marks=r.marks
	previous.act=act; previous.beat=beat
	if r.kind=="print": previous.lit=Trial.inside_light(row,r)

# A 22 m/s shock front would jump two metres between network packets.
# Extrapolate only the clocks of actions the host has already started.
# Neither collision, focus/marks nor the shared room dictionary advances.
static func visual_room(r: Dictionary,at: float) -> Dictionary:
	var ahead=clampf(at-r.t,0.,FRAME_LEAD)
	if ahead<=0.: return r
	var picture=r.duplicate()
	picture.t+=ahead
	match r.kind:
		"ward":
			if r.round_time>=Signals.LOOK:
				picture.round_time=minf(r.round_time+ahead,Signals.LOOK+Signals.SIREN+Signals.RUSH)
		"claim":
			if Signals.pressing(r):
				picture.drop_time=minf(r.drop_time+ahead,Signals.DROP+Signals.CRUSH+Signals.LIFT)
		"flood","hooks":
			if r.get("beat",0.)>0.: picture.beat+=ahead
	return picture

func present(route,j: Dictionary,token: String,person,row: Dictionary,observing: bool,dt: float):
	var g=route.c.game
	var r=j.rooms.get(row.room,{})
	var id=token+"-"+str(int(row.serial))
	var code=row.phase if r.is_empty() else r.kind
	if code=="leaving": code="stop"
	if not j.film.is_empty():
		id="film-"+str(int(j.film.serial))
		code="film"
	if id!=key: change(route,token,j,row,r,id,code,g.sound)
	# Only this isolated SubViewport hears the moving props. Ticket stops
	# and the receipt sequence keep their original non-spatial mix.
	room.audio_listener_enable_3d=code in Trial.HIT
	if not visible or room.render_target_update_mode!=SubViewport.UPDATE_ALWAYS:
		sync_optics()
		show()
		room.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	elapsed+=dt
	# The host intentionally freezes the branch when the whole party falls.
	# Let the last strike withdraw from the patient's camera anyway: otherwise
	# the bride stays inside the near plane for the entire rescue window.
	if person.downed and row.hurt>0.:
		row=row.duplicate()
		fallen_time+=dt
		row.hurt=minf(row.hurt,maxf(0.,Trial.BRUISE-fallen_time))
	else: fallen_time=0.
	if code!="film":
		var t=float(r.get("t",row.age))
		if row.phase=="leaving" and not previous.has("leaving"):
			previous.leaving=true
			local_age=0.
			g.sound.effect("metro_depart",-16.)
		var reset=g.authority or person.downed or t<previous.get("snapshot",0.)
		local_age=t if reset else clampf(local_age+dt,t,t+FRAME_LEAD)
		previous.snapshot=t
		if not reset and not r.is_empty(): r=visual_room(r,local_age)
	guide.sync(route,j,token,row,r,person,observing,route.frame)
	var black=0.
	var bruise=0.
	var heat=0.
	var water=0.
	var negative=0.
	if code=="film":
		black=film.run(eye,route.frame,g.sound)
	else:
		stage.swivel=g.head_bob
		stage.tick(j,row,r,local_age,dt)
		stage.companions(route,j,token,row,dt)
		space_audio(g.sound,row,r,person)
		passage_audio(g.sound,j,local_age)
		var protect=Line.shielded(j)
		if protect and not previous.get("shield",false): g.sound.effect("bell",-13.,1.113)
		previous.shield=protect
		var h=.493 if person.downed else 1.579
		if code=="veil" and not person.downed:
			h-=.683*smoothstep(.146,-Signals.BOW,-row.pitch)
		if g.head_bob and not person.downed: h+=sin(row.step*4.41)*.019
		var at=Vector3(row.x,h,-row.d)
		witness=witness.lerp(at,minf(1.,dt*13.)) if observing or person.downed else at
		# Clamp after spectator smoothing too: two valid endpoints can
		# interpolate through a stanchion or across a bench corner.
		if code=="stop":
			var feet=route.e.ride.aisle.at_stop(Vector2(witness.x,-witness.z),Trial.doors_open(row))
			witness=Vector3(feet.x,h,-feet.y)
		eye.position=witness
		eye.rotation=Vector3(row.pitch,row.yaw,-.172 if person.downed else 0.)
		if code==Line.SAFE: eye.position=Vector3(0,1.59,-4.37)
		eye.fov=clampf(g.walking_fov,63.,94.)
		bruise=clampf(row.hurt,0.,1.) if not person.downed else .42
		if code=="flood":
			var reverse=Capsize.from_roof(r)
			var level=stage.tide.position.y
			water=lerpf(smoothstep(h-.19,h+.03,level),1.-smoothstep(h-.03,h+.19,level),reverse)
		var impact=0.
		if code=="kiln":
			var age=Signals.wave(r,row.d)
			var closest=absf(age-.11)
			if Signals.double_bell(r): closest=minf(closest,absf(age-Signals.ECHO-.11))
			impact=1.-smoothstep(.04,.37,closest)
			heat=impact*(.18 if Trial.shelter(row,r) else .81)
		elif code=="switch" and Signals.run(r)<3:
			impact=1.-smoothstep(1.85,5.94,absf(Signals.car_offset(r,row.d)-2.931))
		elif code=="claim" and Signals.pressing(r):
			impact=1.-smoothstep(.0,.322,absf(r.drop_time-Signals.DROP))
		elif code=="veil":
			impact=1.-smoothstep(.12,2.643,absf(Signals.procession(r)-row.d))
		elif code=="print":
			negative=1.-smoothstep(.034,.327,absf(Signals.exposure(r)-Signals.SHUTTER))
		if g.head_bob and not person.downed:
			eye.rotation.z+=.014*impact*sin(local_age*37.)
			eye.position.y+=.017*impact*cos(local_age*43.6)
		if row.hurt>0. and g.head_bob: eye.rotation.z+=.052*row.hurt*sin(local_age*31.)
		if clinch:
			clinch.advance(eye,row.hurt,observing,dt,g.sound)
			# The close-up is the same patient. Keep tracking the knocked-back
			# chair offscreen so it reappears in place when the grip releases.
			if code=="ward": stage.creature.visible=not clinch.visible
			if code in ["hooks","flood"] and clinch.visible: stage.creature.hide()
			if clinch.visible: guide.hide()
		black=maxf(1.-smoothstep(.0,.283,elapsed),passage_camera(g.head_bob,local_age))
		if code=="hooks":
			var mid=1.-smoothstep(.0,.39,absf(Capsize.inversion(r)-.5))
			black=maxf(black,mid*(.19 if g.head_bob else 1.))
		if code=="print": black=maxf(black,.354*smoothstep(.11,1.16,row.noise))
		if row.phase=="leaving":
			black=maxf(black,smoothstep(.648,Line.LEAVE,local_age))
			if g.head_bob: eye.rotation.z+=.024*smoothstep(.41,Line.LEAVE,local_age)
	lens.set_shader_parameter("clock_sec",elapsed)
	lens.set_shader_parameter("edge",.23 if code=="film" else .47)
	lens.set_shader_parameter("bruise",bruise)
	lens.set_shader_parameter("flare",heat)
	lens.set_shader_parameter("blackout",black)
	lens.set_shader_parameter("submerged",water)
	lens.set_shader_parameter("negative",negative)
