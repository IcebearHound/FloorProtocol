extends RefCounted
## The host's persisted event clock is the only edit list. No camera,
## focus, playback acknowledgement or runner position gates progression.
const LENGTH=20.65
const TURN=4.04
const GLASS=5.23
const CALL=5.14
const TRACK=8.17
const GATE=10.16
const SKY=13.06
const WINDOWS=18.65
const ADDRESS="紧急通告。所有人立即返回小区！从东侧折叠门进入。重复，所有人立即返回小区！"
const ORDER_FILE="east_order.wav"
const RED=Color("ff513a")
const BLUE=Color("488aff")

# One slow sweep across the light bar, reflected in the restaurant glass.
static func sweep(t: float) -> float:
	var wave=cos((t-4.54)*TAU/1.88)
	return wave*wave*wave

static func running(f: Dictionary) -> bool:
	if f.get("event","")!="D3-03" or f.get("failed",false): return false
	return f.get("world",{}).get("pizza",{}).get("packed",false) or f.get("done",{}).has("pack")

static func blocks(f: Dictionary,action: String,value: String) -> bool:
	if not running(f): return false
	if action in ["save","retry","menu","pause_vote","leave","five_hold_stop"]: return false
	if action in ["fridge","cabinet"] and value in ["close","storage_close"]: return false
	return true

static func elapsed(f: Dictionary) -> float:
	var now=float(f.get("event_seconds",0.))
	return maxf(0.,now-float(f.world.pizza.get("reel_at",now)))

static func begin(f: Dictionary,peer: int):
	var meal=f.world.pizza
	meal.packed=true
	meal.reel_at=float(f.get("event_seconds",0.))
	meal.packer=peer
	meal.crossing=false
	meal.passed=false

static func line(t: float) -> String:
	if t<1.89: return "店主　托着底，烫。"
	if t>=2.04 and t<4.91: return "店主　喂？……你说谁进去了？"
	if t<CALL: return ""
	if t<CALL+1.06: return "社区广播　紧急通告。"
	if t<CALL+3.10: return "社区广播　所有人立即返回小区！"
	if t<CALL+5.19: return "社区广播　从东侧折叠门进入。"
	if t<CALL+7.85: return "社区广播　重复，所有人立即返回小区！"
	return ""
