extends RefCounted
## One shared displacement keeps the measured seats, carriage, card and
## interaction targets together. Doors finish closing before the train moves.
const DURATION=35.0
const CLOSE_SECONDS=1.0
const ACCEL_SECONDS=3.0
const BRAKE_SECONDS=4.0
const DISTANCE=42.0
const SPEED=DISTANCE/(DURATION-CLOSE_SECONDS-(ACCEL_SECONDS+BRAKE_SECONDS)*.5)
const PA_AT=1.25

static func displacement(seconds: float) -> float:
	var t=clampf(seconds,0,DURATION)
	if t<=CLOSE_SECONDS: return 0.0
	if t<CLOSE_SECONDS+ACCEL_SECONDS:
		var u=(t-CLOSE_SECONDS)/ACCEL_SECONDS
		return SPEED*ACCEL_SECONDS*(u*u*u-.5*u*u*u*u)
	var cruise_end=DURATION-BRAKE_SECONDS
	var ramp_area=ACCEL_SECONDS*.5
	if t<cruise_end: return SPEED*(ramp_area+t-CLOSE_SECONDS-ACCEL_SECONDS)
	var u=(t-cruise_end)/BRAKE_SECONDS
	return SPEED*(ramp_area+cruise_end-CLOSE_SECONDS-ACCEL_SECONDS+BRAKE_SECONDS*(u-u*u*u+.5*u*u*u*u))

static func speed(seconds: float) -> float:
	if seconds<=CLOSE_SECONDS or seconds>=DURATION: return 0.0
	if seconds<CLOSE_SECONDS+ACCEL_SECONDS: return SPEED*smoothstep(0,1,(seconds-CLOSE_SECONDS)/ACCEL_SECONDS)
	if seconds>DURATION-BRAKE_SECONDS: return SPEED*(1-smoothstep(0,1,(seconds-(DURATION-BRAKE_SECONDS))/BRAKE_SECONDS))
	return SPEED

static func announce(model,s: Dictionary) -> bool:
	if not s.get("boarded",false) or s.get("arrived",false) or s.get("pa_announced",false) or float(s.get("ride_seconds",0))<PA_AT: return false
	s["pa_announced"]=true
	preload("res://scripts/campaign/five_day_story_feedback.gd").record(model,"E-02","train_pa","",{"id":0},"train_interior")
	return true
