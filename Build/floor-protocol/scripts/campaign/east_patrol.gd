extends Node3D
## Presentation follows the same persisted clock as the meal and the gate.
## Never spawn a replacement at the kerb, or advance a car on a private tween.
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Edit=preload("res://scripts/campaign/east_signal.gd")
const Cars=preload("res://scripts/campaign/road_models.gd")
const Unit=preload("res://scripts/campaign/patrol_unit.gd")
const Speech=preload("res://scripts/dialogue/qwen_voice.gd")
const STREET=Vector3(60.,0.,-51.4)
const STREET_BEND=.46
const AID=Vector3(39.1,0.,-27.5)
const WATCH=Vector3(39.1,0.,8.3)
const STREET_STOP=7.85
const AID_STOP=17.95
const WATCH_STOP=19.4
# Last chassis is > 140 m past the end of the playable street by then.
const CLEAR=32.
enum Shift { NONE, RETREAT, DAYLIGHT }
var shift=Shift.NONE
var street: Unit
var aid: Unit
var watch: Unit
var clock=0.
var hold=0.
var duck=0.

func dispatch(key: String,code: String,bay: Vector3,forward: Vector3,lane: float) -> Unit:
	var car=Unit.new()
	car.bay=bay
	car.forward=forward
	car.lane=lane
	car.fit(key,code)
	add_child(car)
	car.seat_driver(code)
	return car

func change(c,next: int):
	for car in get_children():
		remove_child(car)
		car.queue_free()
	street=null; aid=null; watch=null
	shift=next
	clock=0.; hold=0.; duck=0.
	if shift==Shift.NONE: return
	if shift==Shift.RETREAT:
		street=dispatch("street",Cars.DUTY[0],Space.point(c,"B06",STREET),Vector3.LEFT,STREET_BEND)
		aid=dispatch("aid",Cars.DUTY[1],Space.point(c,"east_gate",AID),Vector3.BACK,-.41)
	else:
		watch=dispatch("watch",Cars.DUTY[2],Space.point(c,"east_gate",WATCH),Vector3.FORWARD,1.98)

func silence():
	for car in get_children(): car.silence()

static func speaking(c) -> bool:
	if Speech.active_players>0: return true
	if c is Node and (not c.actions.talking.is_empty() or not c.dialogue_audio.current.is_empty() or c.five_day.media.voice_active()): return true
	# Also catch one-shot Voice clips outside the dialogue and broadcast decks.
	var bus=AudioServer.get_bus_index(&"Voice")
	return bus>=0 and maxf(AudioServer.get_bus_peak_volume_left_db(bus,0),AudioServer.get_bus_peak_volume_right_db(bus,0))> -53.

func priority(occupied: bool,delta: float):
	# Fast attack, hold across consonants, then ease back over a second.
	hold=.32 if occupied else maxf(0.,hold-delta)
	if hold>0.: duck=move_toward(duck,1.,delta*32.) if delta>0. else 1.
	else: duck=move_toward(duck,0.,delta*1.15)

# Signed seconds either side of a stop. Integrate smoothstep speed so the
# tyre, bumper and sound all reach rest together, including after a seek.
func roll(car: Unit,t: float,cruise: float,ramp: float,wail: float,front: float,rear: float,sweep: float,searching:=false):
	var u=minf(absf(t)/ramp,1.)
	var speed=cruise*smoothstep(0.,1.,u)
	var run=absf(t)-.5*ramp if u>=1. else ramp*u*u*u*(1.-.5*u)
	car.drive(signf(t)*cruise*run,speed)
	var motor=smoothstep(.0,.9,absf(t))
	var brake=smoothstep(-ramp,-ramp+.5,t)*(1.-smoothstep(-.4,0.,t))
	car.light(sweep,maxf(front,.68*motor),maxf(rear,maxf(.57*motor,3.8*brake)),searching)
	car.engine.pitch_scale=.78+speed*.045
	car.mix(car.engine,motor,-22.-duck*9.,clock)
	if car.siren: car.mix(car.siren,wail,-15.-duck*15.,clock)

func sync(c,delta:=0.):
	var f=c.public.five_day
	var camp=f.get("world",{}).get("camp",{})
	var film=Edit.running(f)
	var next=Shift.NONE
	var leaving=f.event in ["D3-05","D3-06","D4-03","D4-04"]
	var stamp=float(f.get("event_seconds",0.))
	if film:
		stamp=Edit.elapsed(f)
		next=Shift.RETREAT
	elif f.event=="D3-04":
		stamp+=Edit.LENGTH
		next=Shift.RETREAT
	elif leaving or f.event in ["D4-01","D4-02"]:
		# The optional host stamp carries a rolling car across fast chapter
		# transitions. Old saves in the following event are already settled.
		if f.event in ["D3-06","D4-02","D4-04"]:
			stamp=maxf(stamp,float(f.elapsed)-float(camp.patrol_at)) if camp.has("patrol_at") else stamp+CLEAR
		if not leaving or stamp<CLEAR:
			next=Shift.RETREAT if f.event.begins_with("D3-") else Shift.DAYLIGHT
	if next!=shift: change(c,next)
	if shift==Shift.NONE: return
	clock=clampf(clock+delta,stamp,stamp+.115) if c is Node and not c.game.authority else stamp
	if leaving or film or (watch and clock<WATCH_STOP):
		# Pre-duck from the first line through the tail of the urgent order,
		# even on a seek before the first audio buffer has reached the bus.
		priority((film and clock<Edit.SKY+.7) or speaking(c),delta)
	if shift==Shift.DAYLIGHT:
		var open=f.event=="D4-02" and camp.get("daylight_route",false)
		var run=maxf(0.,clock-2.) if leaving else minf(0.,clock-WATCH_STOP)
		roll(watch,run,13.4,4.8,0.,.48 if open else 0.,.6 if open else 0.,0.)
	elif leaving:
		# The street unit clears first. One short departing call from the
		# rescue car as it accelerates, not two overlapping loops.
		var call=smoothstep(5.8,6.4,clock)*(1.-smoothstep(8.8,10.1,clock))
		roll(street,maxf(0.,clock-1.6),14.2,5.1,0.,0.,0.,0.)
		roll(aid,maxf(0.,clock-4.6),12.8,4.8,call,0.,0.,Edit.sweep(clock)*call)
	else:
		var lit=not camp.get("locked",false) and not f.get("failed",false)
		var guide=lit and not camp.get("started",false)
		var search=lit and not camp.get("rescued",false)
		var approach=smoothstep(.6,1.4,clock)*(1.-smoothstep(STREET_STOP-1.7,STREET_STOP-.45,clock))
		var response=smoothstep(9.2,10.4,clock)*(1.-smoothstep(AID_STOP-2.2,AID_STOP-.65,clock))
		roll(street,minf(0.,clock-STREET_STOP),16.5,4.5,approach,.72 if guide else 0.,.8 if guide else 0.,Edit.sweep(clock) if guide else 0.)
		roll(aid,minf(0.,clock-AID_STOP),12.3,4.8,response,1. if search else 0.,.8 if lit else 0.,Edit.sweep(clock+.36) if lit else 0.,search and clock>AID_STOP-.7)
