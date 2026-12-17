extends RefCounted
## The character settles into a sustainable run only on long open-street
## errands. Do not raise top speed or turn a chase into free sprinting.
const ERRANDS=["D1-02","D1-05","D2-02","D2-03","D3-02","D3-03","D3-05","D4-02"]
const BASE=16.
const STEADY=4.5
var latched=false
var armed=0.
var last_tick=-2
var seconds=0.
var settled=0.
var locked=false

func reset():
	latched=false; armed=0.
	release()

func release():
	seconds=0.; settled=0.; locked=false

# Only this player's movement uses the preference. Shift by a peephole,
# in hiding or at a phone remains a momentary physical action.
func wants(toggle: bool,allowed: bool,input: Vector2,dt: float) -> bool:
	var frame=Engine.get_physics_frames()
	if frame>last_tick+1: reset()
	last_tick=frame
	if not allowed or input.y>=.5:
		reset()
		return false
	if not toggle:
		latched=false; armed=0.
		return Input.is_action_pressed("sprint") and input.length_squared()>.01
	var moving=input.length_squared()>.01
	if Input.is_action_just_pressed("sprint"):
		latched=not latched
		armed=.22 if latched and not moving else 0.
	if not moving:
		armed=maxf(0.,armed-dt)
		if armed<=0.: reset()
		return false
	armed=0.
	return latched

static func errand(view: Dictionary) -> bool:
	var f=view.get("five_day",{})
	var event=f.get("event","")
	if event not in ERRANDS or f.get("failed",false): return false
	if event=="D1-02" and not f.done.has("escape"):
		for cue in ["accuse","speaker","enter"]:
			if f.done.has(cue): return false
	return true

static func street(p) -> bool:
	var c=p.game.campaign
	if not is_instance_valid(c) or not c.active or c.map_kind!="home" or not errand(c.public): return false
	if p.soles.recent not in ["tarmac","water"] or not is_instance_valid(c.map): return false
	# Rain rendering and graphics quality never decide how far we can run.
	return absf(p.global_position.y-c.map.global_position.y)<.42

func advance(p,dt: float,run: bool,distance: float,forward: bool):
	if not run or not p.grounded or not forward or distance<3.3*dt or distance>1.1 or p.sidestep.active(p) or not street(p):
		release()
		return
	seconds=minf(3.2,seconds+dt)
	settled=smoothstep(1.4,3.2,seconds)
	locked=seconds>=3.2

func cost() -> float:
	return lerpf(BASE,STEADY,settled)
