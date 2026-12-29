extends RefCounted
## Read-only pacing and milestone projection. Only authored actions already
## completed by the team affect danger; actor identity/position is never read.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const PACING={
	"D1-01":[.08,"shadows",-36.0], "D1-02":[.22,"shadows",-35.0],
	"D1-03":[.48,"dark",-32.0], "D1-04":[.12,"exploration",-36.0],
	"D1-05":[.30,"dead_circuit",-31.0], "D2-01":[.32,"shadows",-34.0],
	"D2-02":[.38,"dark",-33.0], "D2-03":[.32,"dark",-34.0],
	"D2-04":[.40,"dead_circuit",-30.0], "D3-01":[.24,"shadows",-35.0],
	"D3-02":[.28,"shadows",-35.0], "D3-03":[.10,"exploration",-37.0],
	"D3-04":[.78,"tense",-28.0], "D3-05":[.24,"shadows",-35.0],
	"D3-06":[.56,"dark",-32.0], "D4-01":[.44,"dark",-33.0],
	"D4-02":[.26,"shadows",-35.0], "D4-03":[.64,"dark",-30.0],
	"D4-04":[.56,"dark",-31.0], "D5-01":[.64,"dark",-31.0],
	"D5-02":[.38,"shadows",-34.0], "D5-03":[.56,"dead_circuit",-29.0],
	"D5-04":[.80,"tense",-29.0], "D5-05":[.44,"dark",-33.0],
	"D5-06":[.92,"tense",-27.0], "D5-07":[.16,"exploration",-37.0],
	"E-01":[.42,"shadows",-34.0], "E-02":[.32,"shadows",-35.0]
}

static func pacing(view: Dictionary) -> Dictionary:
	if not Rules.active(view): return {}
	var f=view.five_day; var event=str(f.event); var done=f.get("done",{})
	var spec=PACING.get(event,[.2,"shadows",-35.0])
	# The same motif accompanies both genuine and false callers. End it at
	# the player's decision, never on a private identity or distance check.
	var listening=false
	var danger=false
	match event:
		"D1-01": listening=done.has("repair_sms") and not done.has("admit")
		"D1-02": danger=(done.has("accuse") or done.has("speaker") or done.has("enter")) and not done.has("escape")
		"D1-03":
			listening=not done.has("refuse")
			danger=done.has("open") and not done.has("isolate")
		"D2-01","D4-01":
			listening=not done.has("reject")
			danger=done.has("open") and not done.has("escape")
		"D3-01": listening=not done.has("donate") and not done.has("decline")
		"D2-04": danger=done.has("light") and not done.has("escape")
		"D4-03","D4-04": danger=bool(f.get("world",{}).get("intrusion",{}).get("tense",false))
		"D5-05": danger=done.has("descend") and not done.has("back")
	if listening: spec=[spec[0],"at_the_door",-29.0 if spec[0]>=.4 else -31.0]
	# Completed escapes create a quiet valley while the player regroups.
	if done.has("escape") or (done.has("isolate") and event=="D1-03") or (done.has("back") and event=="D5-05"):
		spec=[.14,"exploration",-37.0]
	if event=="D4-04" and done.has("repair"):
		danger=false; spec=[.14,"exploration",-37.0]
	if event=="E-02" and done.has("board"): spec=[.12,"exploration",-37.0]
	if f.get("failed",false): spec=[.2,"dark",-36.0]; danger=false
	return {"tension":.86 if danger else float(spec[0]),"track":"tense" if danger else str(spec[1]),"db":-28.0 if danger else float(spec[2]),"cue":"story_danger" if danger else "story_"+event}

# Optional distractions share a veto. A windup or a contested invitation
# already needs the player's attention, even before a chase begins.
static func undisturbed(view: Dictionary) -> bool:
	if pacing(view).get("cue")=="story_danger": return false
	var world=view.five_day.get("world",{})
	var invite=world.get("invitation",{})
	if int(invite.get("pending",0))>0 or int(invite.get("grabbed",0))>0: return false
	if world.get("rain",{}).get("mode","gone")!="gone": return false
	for actor in world.get("actors",{}).values():
		if actor.get("chasing",false) or actor.has("tell") or actor.get("phase")=="pursuit": return false
	return true

# The sound of a door, a meal shared in silence and the hand on the hatch
# each need the same space. Keep directions, input cues and danger visible.
# This is presentation only: do not change availability, timing or saves.
static func foreground_scene(view: Dictionary) -> bool:
	if not Rules.active(view): return false
	var f=view.five_day
	var world=f.get("world",{})
	match f.event:
		"D3-04","D4-03","D5-06": return true
		"D4-04":
			if not f.done.has("close"): return true
		"D3-03":
			if world.get("pizza",{}).get("active",false) or f.done.has("pack"): return true
		"D2-02":
			if not view.get("inbreath",{}).get("dip",{}).is_empty(): return true
	if not world.get("seventh",{}).is_empty() and not f.done.has("seventh"): return true
	return not undisturbed(view)

static func progress(view: Dictionary) -> Dictionary:
	if not Rules.active(view): return {}
	var f=view.five_day; var event=Rules.current(view)
	var total=event.groups.size(); var finished=0
	for group in event.groups:
		if f.branches.has(group): finished+=1
	for task in event.tasks:
		if not task.required or task.has("group") or not Rules.applicable(view,task): continue
		total+=1
		if f.done.has(task.id): finished+=1
	return {"done":finished,"total":total,"ratio":float(finished)/maxi(1,total)}
