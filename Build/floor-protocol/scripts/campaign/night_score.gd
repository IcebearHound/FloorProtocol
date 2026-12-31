extends RefCounted
## Music and props share the photographed branch, including when watching
## another passenger. No next stop, ticket answer or offscreen room here.
const Trial=preload("res://scripts/campaign/night_trial.gd")
const Signals=Trial.Signals
const Capsize=Trial.Capsize
const HORN=.48
const RECOVERY=.24
# Edge memory belongs to this lens. Keep only scalars, never a reference
# to a host room that could change before the next presentation tick.
var level=.0
var previous={}

# Ease down under the warning, hold through the response, then recover.
# Unlike the shared dialogue duck this cannot follow someone to a new room.
static func dip(age: float,hold: float) -> float:
	return smoothstep(-.13,.0,age)*(1.-smoothstep(hold,hold+.34,age))

static func adjustment(row: Dictionary,r: Dictionary,downed: bool) -> float:
	if downed: return -9.
	# Only blend while the bruise fades. During the hold keep the exact
	# ceiling, without interpolating from a changing room pressure.
	if row.hurt>=RECOVERY: return -8.
	return lerpf(pressure(row,r),-8.,smoothstep(.0,RECOVERY,row.hurt))

static func pressure(row: Dictionary,r: Dictionary) -> float:
	# The gate can be open while the porter, orderly or last rack still
	# gives chase. Only ease off once the particular hazard has gone.
	if r.kind in ["print","switch","flood"] and Trial.open(r): return -4.5
	match r.kind:
		"ward":
			if r.marks==2: return .0 if Trial.watched([row],r) else 1.8
			return r.marks*1.3-5.5*dip(r.round_time-Signals.LOOK,Signals.SIREN+.82)
		"kiln":
			var first=Signals.furnace(r)-Signals.POUR
			var second=Signals.double_bell(r) and first>=Signals.ECHO
			return r.chimes*.47-5.*dip(first-(Signals.ECHO if second else .0),1.16)
		"claim":
			if Signals.weighing(r): return -6.*dip(r.drop_time-Signals.WEIGH,Signals.DROP-Signals.WEIGH+.25)
			if r.marks==2: return lerpf(-4.,2.,smoothstep(.54,1.24,r.t))
			return 1.6 if r.marks else .0
		"switch":
			var horn=dip(Signals.run_time(r)-HORN,.49)
			var passing=1.-smoothstep(3.,10.,absf(Signals.car_offset(r,row.d)-2.))
			return Signals.run(r)*.93-4.6*maxf(horn,passing)
		"print":
			var age=Signals.exposure(r)
			if age<.0: return .0 if Trial.inside_light(row,r) else 1.7
			return -2.-6.*dip(age-Signals.SHUTTER,.12)
		"hooks":
			match r.get("act",""):
				"swing": return -4.*dip(r.beat-.15,Capsize.SNAP) if r.beat>.0 else .0
				"behind": return lerpf(-6.,1.,smoothstep(.42,Capsize.HEAR,r.beat))
				"shriek": return -6.
				"roll","fall","flight": return 2.
		"veil":
			return -7.*dip(Signals.lantern(r)-Signals.BELL,Signals.LAUNCH-Signals.BELL)
		"flood":
			if Capsize.charging(r): return -5.*dip(r.beat,Capsize.wind(r)+.3)
			return 1.9 if r.marks or Capsize.water(r)>1.02 else .0
	return .0

func reset():
	level=.0
	previous.clear()

func train_audio(stage,sound,row,r,fresh: bool):
	var leg=Signals.run(r)
	var changed=not fresh and previous.leg!=leg
	if changed:
		# The same cars reappear at the opposite end of the track. Stop
		# their wheels without clipping the echo of the landing gate.
		stage.stop_prop(stage.runner)
		stage.stop_prop(stage.counter)
	var age=Signals.run_time(r)
	var last=age if fresh else -.01 if changed else previous.run_time
	if leg<3 and (fresh or last<HORN) and age>=HORN and age<Signals.TRAIN_START:
		# A low call from behind, then two different calls on the split.
		var seek=age-HORN if fresh else 0.
		if leg==2:
			stage.foley(sound,stage.runner,"rail_horn",-14.,.875,2.1,17.,seek)
			stage.foley(sound,stage.counter,"rail_horn",-14.,1.12,2.1,17.,seek)
		else: stage.foley(sound,stage.runner,"rail_horn",-10.,.73 if leg==1 else 1.,2.1,17.,seek)
	var distance=Signals.car_offset(r,row.d)
	var close=age>=Signals.TRAIN_START and distance>=-7.46
	if leg<3 and close and distance<Signals.TRAIN and (fresh or changed or not previous.close):
		var seek=(distance+7.46)*.048 if fresh else 0.
		if leg==2:
			stage.foley(sound,stage.runner,"rail_train",-12.,.91,.66,5.1,seek)
			stage.foley(sound,stage.counter,"rail_train",-12.,1.19,.66,5.1,seek)
		else: stage.foley(sound,stage.runner,"rail_train",-8.,.875 if leg==1 else 1.07,.66,5.1,seek)
	if Trial.board_clear(r) and not fresh and not previous.unlocked:
		stage.foley(sound,stage.portal,"rail_points",-10.,1.,2.06,14.)
	previous.run_time=age; previous.leg=leg; previous.close=close; previous.unlocked=Trial.board_clear(r)

func advance(stage,sound,row: Dictionary,r: Dictionary,downed: bool):
	level=adjustment(row,r,downed)
	# Sample a baseline on a rescue, a spectator cut or a resume. A
	# danger already over must not replay just because this lens is new.
	var fresh=not previous.has("t")
	var clock=previous.get("t",r.t)
	var marks=r.marks if fresh else previous.marks
	var act=r.get("act","")
	var changed=not fresh and previous.act!=act
	var beat=r.get("beat",0.)
	var last=beat if fresh else 0. if changed else previous.beat
	match r.kind:
		"switch":
			train_audio(stage,sound,row,r,fresh)
		"print":
			var age=Signals.exposure(r)
			var before=age if fresh else previous.exposure
			if age>=Signals.SHUTTER and before<Signals.SHUTTER:
				stage.centre(sound,"rail_shutter",-8.)
				stage.foley(sound,stage.gallery.subject,"rail_flash",-13.,1.,0.,16.)
			elif age>=0. and age<Signals.SHUTTER and (fresh or before<0.):
				stage.foley(sound,stage.trespasser,"rail_reel",-10.,1.,1.32,4.3,age if fresh else 0.)
			elif not fresh and not Trial.inside_light(row,r) and previous.lit: sound.effect("lung_filament",-13.,.869)
			elif age<0. and floori(clock*1.8)!=floori(r.t*1.8):
				stage.foley(sound,stage.enlarger,"case_clasp",-20.,.925,2.71)
			previous.exposure=age
		"veil":
			var age=Trial.lantern(r)
			var before=fmod(clock,Signals.SEDAN)
			if age<before: stage.hush()
			if age>=Signals.BELL and (fresh or before<Signals.BELL):
				stage.centre(sound,"rail_chime",-12.,age-Signals.BELL if fresh else 0.)
			# The front left and upper right galleries answer out of phase.
			if age>=Signals.GUEST_BOW and before<Signals.GUEST_BOW:
				stage.foley(sound,stage.gallery.rotors[0],"rail_bow",-18.,.88,0.,12.)
			var tier=Signals.GUEST_BOW+Signals.UPPER_TIER
			if age>=tier and before<tier:
				stage.foley(sound,stage.gallery.rotors[3],"rail_bow",-18.,1.16,0.,12.)
			var passing=Signals.procession(r)-row.d
			if not fresh and passing<2.71 and previous.poles>=2.71:
				stage.foley(sound,stage.gallery.subject,"rail_silk",-9.,1.,1.49)
			previous.poles=passing
		"kiln":
			var cycle=Trial.furnace(r)
			var then=fmod(clock,Signals.BELL_PERIOD)
			if cycle>=Signals.IGNITION and then<Signals.IGNITION:
				# Ignite a pair, never just the side of the next shelter.
				var pair=0 if row.d<11. else 2
				stage.foley(sound,stage.gallery.rotors[pair],"rail_furnace",-18.,1.09,0.,11.)
				stage.foley(sound,stage.gallery.rotors[pair+1],"rail_furnace",-18.,.946,0.,11.)
			if cycle>=Signals.POUR and then<Signals.POUR:
				stage.foley(sound,stage.machinery.waves[0],"rail_foundry",-8.,.946,0.,13.)
			if Signals.double_bell(r) and cycle>=Signals.POUR+Signals.ECHO and then<Signals.POUR+Signals.ECHO:
				stage.foley(sound,stage.machinery.waves[1],"rail_foundry",-9.,1.18,0.,13.)
			var age=Signals.wave(r,row.d)
			var prior=age if fresh else previous.wave
			if (age>=0. and prior<0.) or (Signals.double_bell(r) and age>=Signals.ECHO and prior<Signals.ECHO):
				stage.centre(sound,"rail_heat",-18. if Trial.shelter(row,r) else -10.)
			if not fresh and r.chimes>previous.chimes: sound.effect("bell",-11.,.706+r.chimes*.149)
			previous.wave=age; previous.chimes=r.chimes
		"ward":
			var time=r.round_time
			if time>=Signals.LOOK and (fresh or marks!=r.marks or previous.round<Signals.LOOK):
				var seek=time-Signals.LOOK if fresh else 0.
				stage.centre(sound,"rail_nurse",-13.,seek)
				stage.foley(sound,stage.gallery.subject,"rail_ironlung",-14.,1.05,0.,18.,seek)
			if time>=Signals.LOOK+Signals.SIREN and r.marks<2:
				var passed=0
				for i in Signals.BEDS:
					if Signals.bed_depth(r,i)>row.d-3.12: passed+=1
				if not fresh and passed>previous.passed:
					stage.foley(sound,stage.machinery.carts[passed-1],"rail_castor",-14.,.813+.097*passed,.81)
				previous.passed=passed
			else: previous.passed=0
			if marks<r.marks: sound.effect("spindle_stop",-10.,1.12)
			if time<Signals.LOOK and not Trial.watched([row],r) and floori(clock*3.8)!=floori(r.t*3.8):
				stage.foley(sound,stage.creature,"step_scrape",-8.,.73,.24)
			previous.round=time
		"flood":
			if marks!=r.marks:
				sound.effect("spindle_return",-13.)
				stage.foley(sound,stage.tide,"rail_reflux",-11.,1. if r.marks==1 else 1.19,0.,9.)
			if Capsize.charging(r):
				if (changed or fresh) and beat<Capsize.wind(r):
					stage.foley(sound,stage.creature,"rail_suck",-9.,1.34 if Capsize.breaking(r) else .94,0.,5.,beat if fresh else 0.)
				if last<Capsize.wind(r) and beat>=Capsize.wind(r):
					stage.foley(sound,stage.creature,"rail_jaw",-8.,.81 if Capsize.breaking(r) else 1.04,0.,5.)
				if act=="ram" and last<Capsize.WIND+.35 and beat>=Capsize.WIND+.35:
					stage.foley(sound,stage.drains[int(r.marks)],"spindle_stop",-8.,.75)
			elif act=="lure" and r.marks and changed: sound.effect("lung_drip",-7.,.66)
		"hooks":
			if act=="swing":
				if beat>0. and (fresh or last==0. or last>beat):
					stage.foley(sound,stage.arms[stage.striker],"rail_chain",-9.,1.09,-.52,4.3,beat if fresh else 0.)
				if last<Capsize.SNAP-.16 and beat>=Capsize.SNAP-.16: sound.effect("sleeve_swish",-7.,.71)
			elif act in ["behind","flight"]:
				# Do not let a repeated foot scrape steal this voice. Its
				# changing distance is the player's cue to turn around.
				var pull=3. if act=="flight" else 4.
				if changed or fresh or beat<last or floori(beat/pull)!=floori(last/pull):
					stage.foley(sound,stage.creature,"rail_drag",-10.,1.29 if act=="flight" else 1.,-1.14,2.31,fmod(beat,pull) if fresh else 0.)
			elif act in ["roll","fall"] and (changed or fresh):
				stage.hush()
				var hand=1 if (act=="roll")==(r.side>0.) else 3
				stage.foley(sound,stage.gallery.rotors[hand],"rail_inversion",-10.,1.,0.,7.,beat if fresh else .0)
			elif changed and act=="perch":
				stage.foley(sound,stage.creature,"rail_chain",-10.,.74,-.68)
			elif changed and act=="shriek": sound.effect("lung_squall",-9.,.82)
		"claim":
			var prior=r.drop_time if fresh else previous.drop
			if r.drop_time>0. and prior<=0.: sound.effect("case_clasp",-11.,1.192)
			if r.drop_time>=Signals.WEIGH and r.drop_time<Signals.DROP and (fresh or prior<Signals.WEIGH):
				stage.stop_prop(stage.creature)
				stage.centre(sound,"rail_pawl",-12.,r.drop_time-Signals.WEIGH if fresh else 0.)
			if r.drop_time>=Signals.DROP and prior<Signals.DROP:
				stage.foley(sound,stage.machinery.moving,"rail_press",-8.,1.,.233,6.)
			elif marks!=r.marks: sound.effect("case_clasp",-9.)
			elif r.t>.95 and not Trial.pinned(r) and (fresh or floori(clock*1.7)!=floori(r.t*1.7)):
				stage.foley(sound,stage.creature,"rail_luggage",-11.,.83+.207*r.marks,.314)
			previous.drop=r.drop_time
	previous.t=r.t; previous.marks=r.marks
	previous.act=act; previous.beat=beat
	if r.kind=="print": previous.lit=Trial.inside_light(row,r)
