extends RefCounted
## Real keys for the station regression runners. Let every train finish
## moving before touching the switch, and advance only from a stable sign.
const Line=preload("res://scripts/campaign/night_junction.gd")
var issued=-1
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
	if walking: Input.action_release("forward")
	walking=false

func advance(c):
	var j=c.five_day.evacuation.journey.junction(c.public)
	if j.is_empty():
		release()
		return
	var p=c.game.local_player
	var row=j.people.get(c.five_day.evacuation.identity(c.public,p.peer_id),{})
	if row.get("phase","")=="gate":
		Input.action_press("forward")
		walking=true
		return
	release()
	if row.get("phase","")!="stop" or row.age<1.06 or issued==row.serial: return
	issued=row.serial; boarded+=1
	var display=Line.sign_at(j,Line.stop(j,row.cursor))
	key(c,KEY_E if display==Line.sign_at(j) else KEY_Q)
