extends RefCounted
## A stable green sign, interrupted by bounded, session-random faults.
const BLOCK=24.0
const GREEN_POWER=.94
const RED_DURATION=3.4
const TRANSITION=.30
const OUTAGE_DURATION=3.25
const DoorPulse=preload("res://scripts/menu_door_pulse.gd")
const RECOVERY_DURATION=DoorPulse.DURATION
var session_seed=0
var cached_block=-1
var cached_schedule={}

func configure(value: int=-1):
	session_seed=randi() if value<0 else value
	cached_block=-1
	cached_schedule.clear()

func schedule(block: int) -> Dictionary:
	if block==cached_block: return cached_schedule
	var rng=RandomNumberGenerator.new()
	rng.seed=session_seed+block*7919
	# Red starts are 19.5–28.5 seconds apart, including block boundaries.
	cached_schedule={"red_start":block*BLOCK+rng.randf_range(4.0,8.5),
		"outage_start":block*BLOCK+rng.randf_range(15.4,19.0),
		"blink_period":rng.randf_range(.57,.73),"blink_dark":rng.randf_range(.10,.13)}
	cached_block=block
	return cached_schedule

func sample(at: float) -> Dictionary:
	var block=maxi(0,floori(at/BLOCK))
	var events=schedule(block)
	var red=float(events.red_start)
	var outage=float(events.outage_start)
	var state={"power":GREEN_POWER,"alarm":0.0,"foot_age":-1.0,
		"anomaly_id":-1,"red_id":-1,"glimpse":0.0,"glimpse_id":-1}
	if at>=red-TRANSITION and at<red+RED_DURATION+TRANSITION:
		state.anomaly_id=block*2
		state.foot_age=at-(red-TRANSITION)
		state.power=0.0
		if at>=red and at<red+RED_DURATION:
			state.alarm=1.0; state.red_id=block
			var blink=fposmod(at-red,float(events.blink_period))
			state.power=.98 if blink<float(events.blink_period)-float(events.blink_dark) else 0.0
	elif at>=outage and at<outage+OUTAGE_DURATION:
		state.anomaly_id=block*2+1; state.foot_age=at-outage; state.power=0.0
	else:
		var recovery_start=outage+OUTAGE_DURATION
		var recovery_block=block
		# Let a recovery finish even if it runs into the next block.
		if at<recovery_start and block>0:
			recovery_start=float(schedule(block-1).outage_start)+OUTAGE_DURATION
			recovery_block=block-1
		var recovery=at-recovery_start
		if recovery>=0 and recovery<RECOVERY_DURATION:
			state.glimpse=DoorPulse.sample(recovery,session_seed+recovery_block*3571)
			# The sign catches twice, then holds. Only the door continues
			# to move during the last pause; keep the exit legible.
			if recovery<.92 and state.glimpse==0.: state.power=0.
			state.glimpse_id=recovery_block
	return state
