extends RefCounted
## Explicit opt-in timing for development builds; silent during normal play.
static var samples=[]
var enabled="--profile-loading" in OS.get_cmdline_user_args()
var scope: String
var last: int
func _init(label: String):
	scope=label; last=Time.get_ticks_usec()
func mark(label: String,print_min_ms: float=0):
	if not enabled: return
	var now=Time.get_ticks_usec(); var ms=(now-last)/1000.0
	if samples.size()<50000: samples.append({"scope":scope,"label":label,"ms":ms,"started_us":last,"ended_us":now})
	# Fixed-tick samples stay in memory: console/file output changes the very
	# frame timings being measured, especially during physics catch-up.
	if ms>=print_min_ms and scope not in ["first_tick","game_fixed_tick"]: print("LOAD_SPAN ",scope,"/",label," ",ms," ms")
	last=now
