extends RefCounted
## One physical circuit, not a local panel timer. A stranger's invitation
## persists but can never add a passenger, credential or seat.
const DIAL_SECONDS=1.32
const Fare=preload("res://scripts/campaign/river_fare.gd")

static func elapsed(f: Dictionary,now: float) -> float:
	var at=float(f.world.evacuation.get("line",{}).get("dial_at",-1.))
	return maxf(0.,now-at) if at>=0. else -1.

static func phase(f: Dictionary,now: float) -> String:
	if f.event!="E-02" or f.world.evacuation.get("boarded",false): return ""
	if f.done.has("answer"): return "reply"
	if not f.done.has("route"): return ""
	var t=elapsed(f,now)
	if t>=DIAL_SECONDS: return "reply"
	if t>=0.: return "redial"
	if Fare.sent(f.world.evacuation): return "returned"
	return "accepted" if f.world.evacuation.get("line",{}).get("invited",false) else "incoming"

static func available(e,id: int) -> bool:
	var c=e.c
	if not e.active(c.model.data) or c.model.data.five_day.event!="E-02": return false
	if e.state().get("boarded",false) or str(c.member_tokens.get(id,"")).is_empty(): return false
	return not e.w.request_context(id,"station_phone").is_empty()

static func request(e,id: int,value: String):
	if not available(e,id): return
	var data=e.c.model.data
	var previous=phase(data.five_day,data.total_time)
	var s=e.state()
	match value:
		"invite":
			if previous!="incoming": return
			s.line={"invited":true,"dial_at":-1.}
		"return":
			if previous!="incoming" or not Fare.kept(data): return
			s.line={"invited":false,"returned":true,"dial_at":-1.}
		"dial":
			if previous not in ["incoming","accepted","returned"]: return
			if previous=="incoming": s.line={"invited":false}
			s.line["dial_at"]=float(data.total_time)
		"register":
			if previous!="reply": return
			var token=e.c.member_tokens[id]
			if s.sources.callback.registry.get(token,false): return
			s.sources.callback.registry[token]=true
			e.c.remember_member(id)
		_: return
	e.w.commit()

static func valid(s: Dictionary) -> bool:
	if not s.has("line"): return true
	var line=s.line
	if not line is Dictionary or not line.get("invited") is bool: return false
	var given=line.get("returned",false)
	if not given is bool or (given and line.invited): return false
	var t=line.get("dial_at")
	return (t is int or t is float) and is_finite(t) and (t>=0. or t==-1. and (line.invited or given))
