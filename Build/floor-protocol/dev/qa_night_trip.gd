extends RefCounted
## Wait outside the doors and use the actual passenger controls on board.
const Line=preload("res://scripts/campaign/night_junction.gd")
const Walk=preload("res://dev/qa_night_walk.gd")
const Movie=preload("res://scripts/campaign/safe07_film.gd")
const REEL_TIMEOUT=65.
var issued=-1
var station=-1
var walker
var turned=false
var unlatched=false
var facing=false
var walking=false
var stops=[]

static func key(c,code: int):
	for held in [true,false]:
		var press=preload("res://dev/pointer_phone_input.gd").field_event(code,held)
		c.game._input(press)

# Both multiplayer routes cross the same boundary. The first snapshot is
# authoritative even while the local shutters are still closed.
static func reception(relay) -> bool:
	var c=relay.c
	var game=relay.game
	var p=relay.p
	var loader=game.campaign_loading
	var ride=c.public.five_day.world.evacuation
	if not relay.check(ride.arrived and ride.manifest.size()==2 and Line.projected(ride.junction,ride.manifest),"all original tickets and both film receipts"): return false
	var rows=c.public.get("safe07",{}).get("live",{})
	var assigned=game.players.size()==2 and game.players.keys().all(func(id):return rows.has(str(id)))
	if not relay.check(assigned and rows.size()==2 and rows.has(str(p.peer_id)) and rows.values()[0].bed!=rows.values()[1].bed,"first reception packet includes both bed assignments"): return false
	var started=Time.get_ticks_msec()
	var reel={"phase":-1,"last":0.,"skipped":false}
	var released=func():
		var film=loader.arrival_film
		if is_instance_valid(film):
			reel.phase=film.phase
			reel.skipped=film.skipped
			if film.has_picture(): reel.last=maxf(reel.last,film.position_s)
		return not loader.busy and game.phase=="playing" and c.active and c.public.stage=="intake" and game.players.size()==2
	var ready=await relay.wait_for(released,"controls back after the local intake film",REEL_TIMEOUT)
	var lens=relay.e.journey.lens
	print("INTAKE_RELAY ",relay.side," wall_ms=",Time.get_ticks_msec()-started," scale=",Engine.time_scale," reel=",reel,
		" phase=",game.phase," roster=",game.players.keys()," busy=",loader.busy," lens=",is_instance_valid(lens),
		" street=",is_instance_valid(loader.departing_street)," heat=",is_instance_valid(loader.departing_heat),
		" rail/traversing/mask/camera=",[p.rail_phase,p.traversing,p.collision_mask,p.camera.current] if is_instance_valid(p) else [],
		" spectator=",game.spectator.active," pointer=",game.pointer.gameplay()," blocked=",game.ui_block)
	if not ready: return false
	if DisplayServer.get_name()!="headless":
		if not relay.check(not reel.skipped and reel.last>Movie.LENGTH-.8,"intake print reaches its final shot before release"): return false
	if not relay.check(is_instance_valid(p) and p==game.local_player and p.rail_phase=="" and not p.traversing and not is_instance_valid(lens) and p.collision_mask==9 and p.camera.current,"free walking camera, no film over reception"): return false
	if not relay.check(not is_instance_valid(loader.arrival_film) and not is_instance_valid(loader.departing_street) and not is_instance_valid(loader.departing_heat) and game.pointer.gameplay() and not game.ui_block,"old street and projector retired, input unlocked"): return false
	if not relay.check(c.public.safe07.live.size()==2 and game.players.has(1) and game.players.values().all(func(person):return person.health>0 and not person.downed) and not game.spectator.active,"two living residents, both beds present"): return false
	# Prove ordinary movement before either route can reset a pose or leave.
	var spawn=p.global_position
	Input.action_press("forward")
	var walked=await relay.wait_for(func():return is_instance_valid(p) and spawn.z-p.global_position.z>.18,"walk out of reception spawn using local input",4.)
	Input.action_release("forward")
	if not walked: return false
	# A headless host has no local reel. Its usual 30 s exit rendezvous
	# must not start while a rendered peer is still watching the 48.75 s print.
	relay.write(relay.side+"-intake-walk")
	var other=("guest-" if relay.host else "host-")+"intake-walk"
	return await relay.wait_for(func():return relay.marked(other),"both residents walking after their own screening",REEL_TIMEOUT+5.)

static func visit_doctor(c,step: Callable,photo: Callable=Callable()) -> bool:
	var e=c.five_day.evacuation
	var ride=e.ride
	var p=c.game.local_player
	var token=e.identity(c.public,p.peer_id)
	var seen=false
	var asked=c.public.five_day.world.evacuation.card_return.visit.time>=ride.Visit.ASK
	var pressed=false
	var crossed=false
	for tick in 1800:
		var s=c.public.five_day.world.evacuation
		var ret=s.card_return
		if not ret.has("visit"):
			Walk.keys(Vector2.ZERO)
			return ret.token!=token or (ride.slot(c.public,p.peer_id)==ret.place and not s.walkers.has(token))
		if ret.token!=token:
			await step.call()
			continue
		if s.ride_seconds>e.Departure.CLOSE_SECONDS or ride.card.visible: break
		var doctor=e.staff[1]
		var target=ride.point(ret.place,s.ride_seconds)
		var hint=ride.prompt(p,s)
		var row=s.walkers.get(token,{})
		if ret.visit.time<ride.Visit.FACE:
			var delta=doctor.global_position-p.position
			p.yaw=atan2(-delta.x,-delta.z)
			if "林医生" in hint and "手指还能动吗" in hint: asked=true
		elif not seen:
			if not asked: break
			var forward=target-doctor.global_position
			forward.y=0.
			if doctor.global_basis.z.normalized().dot(forward.normalized())<.98:
				await step.call()
				continue
			seen=true
			if photo.is_valid(): await photo.call("train-doctor")
		elif row.is_empty():
			if s.seats[token]!=ret.place: key(c,KEY_E)
		elif row.rise>=1. and not row.down and not pressed:
			# Come through the gap between the two centre posts, then
			# follow the open lane. Use normal stride and the actual E key.
			var at=Vector2(row.x,row.z)
			var lip=ride.aisle.start(ride.seats[ret.place].point)
			var goal=lip
			if not crossed:
				if at.y<-.39: crossed=true
				elif absf(at.x)>.18: goal=Vector2(0.,.56)
				else: goal=Vector2(0.,-.55)
			var distance=at.distance_to(goal)
			if crossed and distance<.24 and ride.action(p,s)==ret.place:
				Walk.keys(Vector2.ZERO)
				if "林医生" not in hint: break
				key(c,KEY_E)
				pressed=true
			else:
				var toward=at.direction_to(goal)
				p.yaw=atan2(-toward.x,-toward.y)
				Walk.keys(Vector2.UP*(.68 if distance<.6 else 1.))
		await step.call()
	Walk.keys(Vector2.ZERO)
	return false

# Arrival-only fixtures start past the consultation. Live boarding tests
# above walk to the indicated place; these fixtures do not run its clock.
static func after_consultation(s: Dictionary):
	var ret=s.card_return
	var prior=s.seats.find_key(ret.place)
	if prior!=null: s.seats[prior]=s.seats[ret.token]
	s.seats[ret.token]=ret.place
	ret.erase("visit")
	ret.returned=true
	s.walkers.clear()

static func pass_impostors(c,save_picture: Callable=Callable(),step: Callable=Callable(),saved: Dictionary={}) -> bool:
	var e=c.five_day.evacuation
	var seen=-1
	# A save or a walk to the door can land anywhere in the timetable.
	# Never chase closing leaves. Allow a second circuit if we missed one.
	for tick in 7800:
		var j=e.journey.junction(c.public)
		if j.is_empty() or j.seed!=saved.get("seed",j.seed) or c.panel.visible: return false
		if c.public.five_day.done.has("train") or not j.people.is_empty(): return false
		if j.delay<=0. and j.dwell>Line.OPEN+.12 and j.dwell<Line.DWELL-1.:
			if e.bar.collision_layer!=0 or e.door_open<.99: return false
			if j.wave!=seen:
				seen=int(j.wave)
				if save_picture.is_valid(): await save_picture.call("vehicle-"+Line.train(j))
			if Line.train(j)==Line.SAFE and j.dwell<6.5: return true
		if step.is_valid(): await step.call()
		else: await c.get_tree().physics_frame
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

# Sample the stick at the same fixed step as the passenger. At 5x one
# rendered frame spans several steps and can cross a whole kiln waypoint.
# The relay still owns the real-time deadline and the peer abort signal.
func follow(relay,goal: Callable,label: String,seconds: float) -> bool:
	var drive=func():
		if goal.call(): release()
		else: advance(relay.c)
	relay.physics_frame.connect(drive)
	var reached=await relay.wait_for(goal,label,seconds)
	relay.physics_frame.disconnect(drive)
	release()
	if not reached and is_instance_valid(relay.p): relay.report(label)
	return reached

func enter_branch(c,journey,row: Dictionary,r: Dictionary):
	if station!=row.serial:
		station=row.serial
		walker=Walk.new()
		facing=false
	if r.kind=="ward" and not facing:
		c.game.local_player.screen_look(Vector2(wrapf(journey.gaze.x-PI,-PI,PI)/c.game.sensitivity,0.))
		facing=true
		return
	steer(walker.drive(c,journey,row,r))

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
	var display=Line.sign_at(j,Line.stop(j,row.cursor),int(row.cursor))
	key(c,KEY_E if display==Line.sign_at(j) else MOUSE_BUTTON_LEFT)
