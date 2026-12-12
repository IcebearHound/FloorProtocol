extends RefCounted
## Pure host rules. Clients submit a round nonce; they never submit an angle,
## grade, duration, or progress. Existing task effects still own consumables.
const TASKS=[]
const TRIGGER=.38
const WARNING=.5
const PERIOD=1.9
const WIDTH=.18
const GREAT=.04
const RECEIPT=.7
const PENALTY=.4
const BONUS=.3

static func selected(event: String,task: String) -> bool: return event+"/"+task in TASKS
static func retired(event: String,task: String) -> bool: return event+"/"+task in ["D2-04/module","D3-05/front_fit","D3-05/back_fit","D3-05/shutter_fit","D3-05/inner_fit","D4-04/repair_shutter","D4-04/repair_inner","D5-03/module","D5-07/dress"]

static func ensure(hold: Dictionary,token: String="") -> Dictionary:
	if not hold.has("skill_check"):
		hold.skill_check={"phase":"armed","clock":0.0,"round":"","start":0.0,"owner":int(hold.actor),"token":token,"passed":false,"attempts":0}
	var s=hold.skill_check
	if int(s.owner)!=int(hold.actor) or s.token!=token:
		# Patient work survives a handoff. An unresolved needle belongs only to
		# the caregiver who saw it, so the new caregiver gets a fresh warning.
		s.owner=int(hold.actor); s.token=token; s.clock=0.0; s.round=""
		s.phase="passed" if s.passed else "armed"
	return s

static func advance(hold: Dictionary,seconds: float,dt: float) -> bool:
	var s=hold.skill_check
	if s.passed:
		if s.phase!="passed":
			s.clock+=dt
			if s.clock>=RECEIPT: s.phase="passed"; s.clock=0.0
		return true
	if s.phase=="armed":
		if float(hold.progress)<seconds*TRIGGER and int(s.attempts)==0: return true
		s.phase="warning"; s.clock=0.0; s.start=randf_range(.24,.65)
		s.round=Crypto.new().generate_random_bytes(16).hex_encode(); s.attempts+=1
	elif s.phase=="warning":
		s.clock+=dt
		if s.clock>=WARNING: s.phase="active"; s.clock=0.0
	elif s.phase=="active":
		s.clock=minf(PERIOD,float(s.clock)+dt)
		if s.clock>=PERIOD: settle(hold,seconds,"miss")
	elif s.phase=="miss":
		s.clock+=dt
		if s.clock>=RECEIPT: s.phase="armed"; s.clock=0.0
	return false

static func grade(s: Dictionary) -> String:
	if s.phase!="active": return "miss"
	var angle=float(s.clock)/PERIOD
	if angle<float(s.start) or angle>float(s.start)+WIDTH: return "miss"
	return "great" if angle<=float(s.start)+GREAT else "good"

static func press(hold: Dictionary,seconds: float,round_id: String) -> String:
	var s=hold.get("skill_check",{})
	if s.is_empty() or s.passed or s.phase not in ["warning","active"] or round_id.is_empty() or s.round!=round_id: return ""
	var outcome=grade(s); settle(hold,seconds,outcome); return outcome

static func settle(hold: Dictionary,seconds: float,outcome: String):
	var s=hold.skill_check; s.phase=outcome; s.clock=0.0; s.passed=outcome!="miss"
	if outcome=="miss": hold.progress=maxf(0,float(hold.progress)-PENALTY)
	elif outcome=="great": hold.progress=minf(seconds,float(hold.progress)+BONUS)

static func complete(hold: Dictionary) -> bool: return hold.get("skill_check",{}).get("passed",false)

static func valid(s: Variant,actor: int) -> bool:
	if not s is Dictionary: return false
	if s.get("phase","") not in ["armed","warning","active","good","great","miss","passed"]: return false
	if not s.get("passed") is bool or bool(s.passed)!=(s.phase in ["good","great","passed"]): return false
	if not s.get("round") is String or (s.round!="" and (s.round.length()!=32 or not s.round.is_valid_hex_number(false))): return false
	if s.phase in ["warning","active","good","great","miss"] and s.round.is_empty(): return false
	if not s.get("token") is String or s.token.length() not in [0,64]: return false
	for key in ["clock","start","owner","attempts"]:
		var n=s.get(key)
		if not (n is int or n is float) or not is_finite(float(n)): return false
	if s.owner!=actor or s.attempts<0 or s.attempts!=floor(s.attempts): return false
	if s.start<0 or s.start>.65 or (s.phase in ["warning","active","good","great","miss"] and s.start<.24): return false
	var limit=PERIOD if s.phase=="active" else WARNING if s.phase=="warning" else RECEIPT if s.phase in ["good","great","miss"] else 0.0
	return s.clock>=0 and s.clock<=limit+.001
