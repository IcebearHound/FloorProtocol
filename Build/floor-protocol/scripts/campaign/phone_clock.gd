extends RefCounted
## Chapter clocks are seconds, and reset at scene/story transitions.
const ANCHORS={"intake":1230,"safe_night":1320,"morning":500,"facility":510,"complete":540}
static func text(view: Dictionary,facility: bool=false,elapsed: float=0.0) -> String:
	var at=minutes(view,facility,elapsed)
	return "%02d:%02d"%[at/60,at%60]

static func minutes(view: Dictionary,facility: bool=false,elapsed: float=0.0) -> int:
	if not facility and preload("res://scripts/campaign/five_day_rules.gd").active(view):
		return preload("res://scripts/campaign/five_day_rules.gd").minute(view)
	var stage=str(view.get("stage","home"))
	var seconds=maxf(0,float(view.get("clock",0)))
	var base=int(ANCHORS.get(stage,480)); var limit=1439
	if facility:
		# Standalone shifts retain their original 07:30 start. The campaign follows
		# the recorded 08:20 visit to the bedroom and the witness report.
		base=ANCHORS.facility if stage=="facility" else 450
		seconds=maxf(0,elapsed)
	elif stage=="intake": limit=ANCHORS.safe_night-1
	elif stage=="morning": limit=ANCHORS.facility-1
	elif stage=="home":
		base=480; limit=1079
		if preload("res://scripts/campaign/household_tasks.gd").evening(view):
			base=1080; limit=1319
			seconds=maxf(0,float(view.get("total_time",0))-float(view.get("home_tasks",{}).get("blackout_at",view.get("total_time",0))))
	return mini(limit,base+int(seconds/60.0))
