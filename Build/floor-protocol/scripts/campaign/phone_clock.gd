extends RefCounted
## Chapter clocks are seconds, and reset at scene/story transitions.
const ANCHORS={"intake":1230,"safe_night":1320,"morning":500,"facility":510,"complete":540}
const Rules=preload("res://scripts/campaign/five_day_rules.gd")

# Static queries always read the committed timestamp (evidence, messages,
# saves). A single instance on the live house drives the visible clocks.
static func text(view: Dictionary,facility: bool=false,elapsed: float=0.0) -> String:
	return format_time(minutes(view,facility,elapsed))

static func format_time(at: int) -> String:
	return "%02d:%02d"%[at/60,at%60]

static func minutes(view: Dictionary,facility: bool=false,elapsed: float=0.0) -> int:
	if not facility and Rules.active(view): return Rules.minute(view)
	var stage=str(view.get("stage","home"))
	var seconds=maxf(0,float(view.get("clock",0)))
	var base=int(ANCHORS.get(stage,480)); var limit=1439
	if facility:
		# Standalone shifts retain their original 07:30 start. The campaign follows
		# the recorded 08:20 visit to the bedroom and the witness report.
		base=ANCHORS.facility if stage=="facility" else 450
		seconds=maxf(0,elapsed)
	elif stage=="intake": limit=ANCHORS.safe_night-1
	elif stage=="morning":
		# Reaching the counter is the 08:22 cut, even if the player walks
		# straight there or spends ten minutes listening through the door.
		var list=view.get("evidence",{}).get("morning_list",{})
		if not list is Dictionary or list.is_empty(): limit=ANCHORS.morning+1
		elif view.has("safe07_dispatch"):
			# The counter has a separate time stamp from the call. Reopening
			# the same recording must not advance the wall clock again.
			base=ANCHORS.morning+4
			seconds=maxf(0.,float(view.get("total_time",0.))-float(view.safe07_dispatch.get("called_at",0.)))
			limit=ANCHORS.facility-1
		else:
			base=ANCHORS.morning+2
			seconds=maxf(0.,seconds-float(list.get("time",seconds)))
			limit=ANCHORS.morning+3
	elif stage=="home":
		base=480; limit=1079
		if preload("res://scripts/campaign/household_tasks.gd").evening(view):
			base=1080; limit=1319
			seconds=maxf(0,float(view.get("total_time",0))-float(view.get("home_tasks",{}).get("blackout_at",view.get("total_time",0))))
	return mini(limit,base+int(seconds/60.0))

var event=""
var previous_event=""
var shown=-1
var start=-1
var target=-1
var elapsed_seconds=0.
var duration=0.
var moving: bool:
	get: return shown!=target

func observe(view: Dictionary):
	var next=str(view.five_day.event) if Rules.active(view) else ""
	var stamp=int(view.get("day",1))*1440+minutes(view)
	if stamp==target and event==next: return
	# Only a witnessed completion winds the dial. Boot, rewind, debug jumps,
	# the bed sequences and the watch's own 01:00–06:00 dial cut directly.
	var history=view.get("five_day",{}).get("history",[])
	var completed=next!=event and not next.is_empty() and not history.is_empty() and history.back()==event
	var stood_up=event=="D3-03" and next==event and view.five_day.done.has("share")
	var gap=stamp-target
	if moving and gap in [1,2,3] and (next==event or completed):
		# Packing up after the meal can add another minute mid-sweep.
		target=stamp
	elif gap>=10 and (stood_up or (completed and event not in ["D1-05","D2-04","D3-05","D4-02","D4-04","D5-07"])):
		start=shown
		target=stamp
		previous_event=event
		elapsed_seconds=0.
		# A short nudge for minutes, a longer sweep for several hours.
		# The next objective is already playable throughout.
		duration=clampf(.52+sqrt(float(target-start))*.075,.8,2.25)
	else:
		shown=stamp
		target=stamp
	event=next

func advance(delta: float):
	if not moving: return
	elapsed_seconds+=delta
	shown=roundi(lerpf(start,target,smoothstep(0.,duration,elapsed_seconds)))

func minute_now() -> int:
	return shown%1440

func night_now(view: Dictionary) -> bool:
	if not moving: return preload("res://scripts/campaign/household_tasks.gd").evening(view)
	return minute_now()>=1080 or minute_now()<300

func darkness(night: bool) -> float:
	if not moving: return 1. if night else 0.
	var at=minute_now()
	return 1.-smoothstep(240.,360.,at) if at<720 else smoothstep(1020.,1140.,at)

func weather(fronts: Dictionary) -> Vector2:
	var front=fronts.get(event,Vector2.ZERO)
	if not moving: return front
	var old: Vector2=fronts.get(previous_event,Vector2.ZERO)
	return old.lerp(front,float(shown-start)/(target-start))
