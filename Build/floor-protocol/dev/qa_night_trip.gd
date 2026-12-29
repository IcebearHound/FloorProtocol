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
var boarded=0

static func key(c,code: int):
	var press=InputEventKey.new()
	press.physical_keycode=code; press.keycode=code
	for held in [true,false]:
		press.pressed=held
		c.game._input(press)

static func pass_impostors(c,save_picture: Callable=Callable(),direct: bool=false,step: Callable=Callable()) -> bool:
	var e=c.five_day.evacuation
	var seen=[]
	for i in 4:
		var j=e.journey.junction(c.public)
		if j.is_empty(): return false
		var kind=Line.train(j)
		if not save_picture.is_null(): await save_picture.call("vehicle-"+kind)
		if kind==Line.SAFE: return seen.size() in [2,3]
		if kind in seen or c.aim()!="five_evac_train": return false
		seen.append(kind)
		var wave=j.wave
		if direct: e.transfer.input(KEY_Q)
		else: key(c,KEY_Q)
		for tick in 680:
			j=e.journey.junction(c.public)
			if j.wave!=wave and j.delay<=0.: break
			if step.is_valid(): await step.call()
			else: await c.get_tree().physics_frame
		if j.wave!=wave+1 or j.delay>0. or c.panel.visible or e.bar.collision_layer!=1: return false
		if step.is_valid(): await step.call(4)
		else:
			for n in 4: await c.get_tree().physics_frame
	return false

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
	issued=row.serial; boarded+=1
	var display=Line.sign_at(j,Line.stop(j,row.cursor))
	key(c,KEY_E if display==Line.sign_at(j) else KEY_Q)
