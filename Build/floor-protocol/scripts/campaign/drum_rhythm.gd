extends RefCounted
## Only the host measures an impact. Slots are milliseconds from the start
## of the cycle, not device timestamps or raw recorded audio.
const LIMIT=3
const CYCLE_MS=5650
const RECOVERY_MS=200
const GLASS="five_laundry_dryer"

static func valid(state) -> bool:
	if not state is Dictionary: return false
	var taken=state.get("taken",{})
	if not taken is Dictionary or taken.size()>64: return false
	for owner in taken:
		if not owner is String or owner.length()!=64 or taken[owner] not in ["wet","dry"]: return false
	var released=state.get("returned_at",-1.)
	if not (released is float or released is int) or not is_finite(released) or released< -1.: return false
	if not state.has("beats"): return true # Existing saves used the authored knocks.
	var beats=state.beats
	if not beats is Array or beats.size()>LIMIT: return false
	var last=-RECOVERY_MS
	for at in beats:
		if not (at is int or at is float) or not is_finite(at) or int(at)!=at: return false
		if at-last<RECOVERY_MS or at>=CYCLE_MS: return false
		last=at
	return true

# A returned coat can be put down. What the machine remembers is the
# resident, never the hand now holding it or the peer number after reconnect.
static func claimed(view: Dictionary,peer: int) -> bool:
	var owner=view.get("physical_items",{}).get("members",{}).get(str(peer),"")
	return view.get("five_day",{}).get("world",{}).get("laundry",{}).get("taken",{}).has(owner)

static func instruction(view: Dictionary,peer: int) -> String:
	var members=view.get("physical_items",{}).get("members",{})
	var taken=view.get("five_day",{}).get("world",{}).get("laundry",{}).get("taken",{})
	if members.size()<2: return "从 04 号洗衣机取回自己的外套"
	var count=0
	for owner in members.values():
		if taken.has(owner): count+=1
	var goal="等同伴取衣" if taken.has(members.get(str(peer),"")) else "每人从 04 号洗衣机取一件外套"
	return goal+"  %d/%d"%[count,members.size()]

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
