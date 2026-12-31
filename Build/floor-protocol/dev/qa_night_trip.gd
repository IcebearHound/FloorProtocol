extends RefCounted
## Real keys for the station regression runners. Let every train finish
## moving before touching the switch, and advance only from a stable sign.
const Line=preload("res://scripts/campaign/night_junction.gd")
const Walk=preload("res://dev/qa_night_walk.gd")
const Trial=preload("res://scripts/campaign/night_trial.gd")
var issued=-1
var station=-1
var walker
var turned=false
var next_valve=0.
var unlatched=false
var facing=false
var walking=false
var stops=[]

static func key(c,code: int):
	for held in [true,false]:
		var press=preload("res://dev/pointer_phone_input.gd").field_event(code,held)
		c.game._input(press)

static func pass_impostors(c,save_picture: Callable=Callable(),direct: bool=false,step: Callable=Callable(),saved: Dictionary={}) -> bool:
	var e=c.five_day.evacuation
	var j=e.journey.junction(c.public)
	if j.is_empty(): return false
	var seed_value=int(j.seed)
	var first=int(saved.get("wave",0))
	if j.wave!=first or seed_value!=saved.get("seed",seed_value): return false
	# A missed safe car starts another circuit. A checkpoint gives us a
	# position in that circuit, never a list of cars we actually inspected.
	var count=2 if seed_value%4==0 else 3
	var offset=first%(count+1)
	var seen=[]
	for wave in range(first,first+count-offset+1):
		# A pause save may have been made while the previous car was leaving.
		for tick in 680:
			j=e.journey.junction(c.public)
			if j.is_empty(): return false
			if j.wave==wave and j.delay<=0.: break
			if step.is_valid(): await step.call()
			else: await c.get_tree().physics_frame
		if j.wave!=wave or j.delay>0.: return false
		if wave!=first or saved.get("delay",0.)>0.:
			if step.is_valid(): await step.call(4)
			else:
				for n in 4: await c.get_tree().physics_frame
			j=e.journey.junction(c.public)
		if j.is_empty() or j.wave!=wave or j.delay>0. or j.seed!=seed_value or c.panel.visible or e.bar.collision_layer!=1: return false
		var kind=Line.train(j)
		if not save_picture.is_null(): await save_picture.call("vehicle-"+kind)
		if kind==Line.SAFE:
			print("NIGHT_PLATFORM saved_wave=",first," circuit_offset=",offset," passed_now=",seen," safe_wave=",wave)
			return offset+seen.size()==count
		if kind not in Line.CARS or kind in seen or offset+seen.size()>=count or c.aim()!="five_evac_train": return false
		seen.append(kind)
		if direct: e.transfer.input(MOUSE_BUTTON_LEFT)
		else: key(c,MOUSE_BUTTON_LEFT)
	return false

func completed_ride(s: Dictionary,token: String,saved: Dictionary) -> bool:
	var j=s.get("junction",{})
	if j.is_empty() or not s.arrived or not Line.projected(j,s.manifest) or not Line.cleared(j,token): return false
	if j.seed!=saved.get("seed",j.seed) or Line.train(j)!=Line.SAFE: return false
	var prior=saved.get("people",{}).get(token,{})
	var phase=prior.get("phase","")
	var turn=j.get("turnback",{})
	var previous=saved.get("turnback",{})
	# A stop still needs its key; leaving, escape and gate already committed
	# theirs. The forced siding replaces a sign, not a choice made by us.
	var first=int(prior.get("cursor",0))
	if phase not in ["","stop"]: first+=1
	var last=int(j.people[token].cursor)
	print("NIGHT_RIDE saved_phase=",phase," saved_cursor=",prior.get("cursor",-1)," choices_now=",stops," siding_now=",turned," lift_now=",unlatched," final_cursor=",last)
	if not prior.is_empty() and j.wave!=saved.wave: return false
	if Line.stop(j,last)!=Line.SAFE: return false
	if phase in ["gate",Line.SAFE]:
		if last!=first-1: return false
	elif last<first or last-first>=6: return false
	var expected=[]
	for cursor in range(first,last+1):
		if cursor==turn.get("cue",-1): continue
		if (Line.stop(j,cursor)==Line.SAFE)!=(cursor==last): return false
		expected.append(cursor)
	if stops!=expected: return false
	# Only an already occupied legacy four-stop ticket has no rescue.
	if turn.is_empty(): return not prior.is_empty() and not saved.has("turnback")
	if prior.is_empty(): return stops.size()>=2 and turned and unlatched
	if previous.get("cue")!=turn.cue or previous.get("victim")!=turn.victim: return false
	if not turned and not previous.passed.has(token): return false
	return unlatched or (phase!="lock" and previous.lift>=Line.LIFT)

func release():
	if walking: Walk.keys(Vector2.ZERO)
	walking=false

func steer(stick: Vector2):
	Walk.keys(stick)
	walking=true

func enter_branch(c,journey,row: Dictionary,r: Dictionary):
	if station!=row.serial:
		station=row.serial
		walker=Walk.new()
		facing=false
		next_valve=0.
	if r.kind=="ward" and not facing:
		c.game.local_player.screen_look(Vector2(wrapf(journey.gaze.x-PI,-PI,PI)/c.game.sensitivity,0.))
		facing=true
		return
	if Trial.valve(row,r) and row.age>=next_valve:
		key(c,KEY_E)
		next_valve=row.age+.28
	steer(walker.axis(row,r))

func unlock(c,j: Dictionary,token: String,row: Dictionary):
	if j.turnback.lift>=Line.LIFT:
		unlatched=true
		steer(Walk.towards(row,Vector2(row.x if row.d<4.87 else 0.,Line.PASSAGE+.21)))
	elif not Line.lever_near(row):
		steer(Walk.towards(row,Vector2(signf(row.x)*Line.LEVER.x,2.961)))
	else:
		release()
		if Line.can_lift(j,token) and issued!=row.serial:
			issued=row.serial
			key(c,KEY_E)

func advance(c):
	if c.public.stage!="home":
		release()
		return
	var journey=c.five_day.evacuation.journey
	var j=journey.current()
	var p=c.game.local_player
	var token=journey.identity(p.peer_id)
	var row=j.get("people",{}).get(token,{})
	if row.is_empty() or p.downed:
		release()
		return
	if Line.needs_ride(j,token):
		release()
		if issued!=row.serial:
			issued=row.serial
			key(c,KEY_R)
		return
	if row.phase in ["escape","lock","gate"] and journey.serial==row.serial:
		var at=row if c.game.authority else journey.projection
		if row.phase=="escape":
			if row.get("duty",false): turned=true
			enter_branch(c,journey,at,j.rooms[row.room])
		elif row.phase=="lock": unlock(c,j,token,at)
		else: steer(Vector2.UP)
		return
	release()
	if row.phase!="stop" or row.age<1.06 or issued==row.serial: return
	issued=row.serial; stops.append(int(row.cursor))
	var display=Line.sign_at(j,Line.stop(j,row.cursor))
	key(c,KEY_E if display==Line.sign_at(j) else MOUSE_BUTTON_LEFT)
