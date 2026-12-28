extends RefCounted
## The same receipt belongs to the whole household. The two stubs stay
## linked even if the person at the station is not the one who took it.
const KEY="five_tin_ferry"
const ACTION="five_take_return"
const FARE="ferry_return"
const TITLE="槐荫渡 · 004 号返程票"
const NOTE="西卧窗下的铁皮船。先后站起来三个小人。票却打到了 004。"

static func kept(data:Dictionary) -> bool:
	var papers=data.get("evidence")
	return papers is Dictionary and papers.has(FARE)

static func sent(s:Dictionary) -> bool:
	return s.get("line",{}).get("returned",false)

static func valid(data:Dictionary) -> bool:
	var world=data.five_day.get("world",{})
	if not kept(data): return not sent(world.get("evacuation",{}))
	var stub=data.evidence[FARE]
	return stub is Dictionary and stub.get("day")==4 and world.get("preparation",{}).get("boarding",{}).get("west_front")==true
