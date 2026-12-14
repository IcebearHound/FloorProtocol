extends RefCounted
## Only the host measures an impact. Slots are milliseconds from the start
## of the cycle, not device timestamps or raw recorded audio.
const LIMIT=3
const CYCLE_MS=5650
const RECOVERY_MS=200
const GLASS="five_laundry_dryer"

static func valid(state) -> bool:
	if not state is Dictionary: return false
	if not state.has("beats"): return true # Existing saves used the authored knocks.
	var beats=state.beats
	if not beats is Array or beats.size()>LIMIT: return false
	var last=-RECOVERY_MS
	for at in beats:
		if not (at is int or at is float) or not is_finite(at) or int(at)!=at: return false
		if at-last<RECOVERY_MS or at>=CYCLE_MS: return false
		last=at
	return true

static func running(view: Dictionary) -> bool:
	var f=view.get("five_day",{})
	if f.get("event","")!="D2-02" or not f.done.has("load") or f.done.has("cloth"): return false
	var s=f.world.laundry
	return not s.collected and float(s.loaded_at)>=0 and float(view.total_time)<float(s.ready_at)

static func record(state: Dictionary,now: float) -> bool:
	var offset=floori((now-float(state.loaded_at))*1000.0)
	var beats: Array=state.get("beats",[])
	if beats.size()>=LIMIT or offset<0 or offset>=CYCLE_MS or now>=float(state.ready_at) or state.collected: return false
	if not beats.is_empty() and offset-int(beats.back())<RECOVERY_MS: return false
	beats.append(offset); state["beats"]=beats
	if beats.size()==LIMIT:
		# The drum obeys the third knock. Allow the operator's real line to
		# finish; never require knocking, and never extend a nearly done cycle.
		state.ready_at=minf(state.ready_at,maxf(state.loaded_at+2.55,now+.28))
	return true

static func reply(state: Dictionary) -> Array:
	var beats: Array=state.get("beats",[])
	if beats.is_empty(): return [.29,.69,1.66]
	var times=[]
	for at in beats: times.append(.29+(float(at)-float(beats[0]))*.001)
	return times
