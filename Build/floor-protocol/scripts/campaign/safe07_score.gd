extends RefCounted
## Three sections of the same 105 s recording, chosen at the listener,
## not the closest player on the host. All levels are pre-fader dB.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const THEMES=["countertone","halfpitch","undercopy"]
const OFFICE=Rect2(-21.,-37.98,15.84,8.99)
const TEA=Rect2(10.95,12.,7.05,9.)
const VAULT=Rect2(-24.81,-54.66,14.18,7.58)
const PUMP=Rect2(.0,-59.95,14.,6.39)
const WARD=Rect2(24.58,-45.96,9.47,11.56)
const ENTRY=Rect2(-7.8,-13.3,12.,25.)
const READING=Rect2(-21.,-19.1,9.,12.3)
const DUCT=Rect2(-21.44,-64.51,19.85,7.89)
const TRANSPORT=Rect2(8.67,-25.77,17.12,4.57)
const JOINT=Rect2(-5.55,-46.6,12.13,5.1)
const FALL=Rect2(-1.7,-21.31,8.87,8.44)

static func cue(state: Dictionary,at: Vector3) -> String:
	if not state.has("terraced"): return ""
	var point=Vector2(at.x,at.z)
	if L.switchroom(point)>0: return "duplicate"
	if L.switchroom(point)==0 or L.LOBBY.has_point(point): return "queue"
	if L.SERVICE.has_point(point) or L.SHAFT.has_point(point): return "sounding"
	if L.LOWER.has_point(point) or L.QUEUE.has_point(point): return "duplicate"
	var book=state.get("imprints",{})
	if OFFICE.has_point(point): return "duplicate" if book.has("payroll") else "queue"
	if TEA.has_point(point) and book.has("edition"): return "duplicate"
	if VAULT.has_point(point) and book.has("call_slip"): return "duplicate"
	if PUMP.has_point(point) and book.has("inversion") and state.elapsed-book.get("discharge",INF)<5.: return "sounding"
	if WARD.has_point(point) and book.has("drape"): return "duplicate"
	if DUCT.has_point(point): return "duplicate" if book.has("train") else "queue"
	if TRANSPORT.has_point(point): return "duplicate" if book.has("transit") else "queue"
	if JOINT.has_point(point) or FALL.has_point(point) or not L.flight(point).is_empty(): return "sounding"
	if L.in_car(point,.6)>=0: return "sounding"
	if ENTRY.has_point(point) or READING.has_point(point): return "queue"
	if state.elapsed-book.get("extra",-INF)<7. and at.distance_squared_to(Vector3(0,-4,-20))<124.: return "sounding"
	if state.elapsed-book.get("ahead",-INF)<7. and at.distance_squared_to(Vector3(.5,-6,-44))<116.: return "sounding"
	return ""

static func swell(t: float,duration: float) -> float:
	if t<-.16 or t>=duration: return .0
	return smoothstep(-.16,.0,t)*(1.-smoothstep(duration*.49,duration,t))

static func adjustment(state: Dictionary,key: String,at: Vector3) -> float:
	var clock=state.elapsed
	var book=state.get("imprints",{})
	var file=state.get("section_file",{})
	var retreat=.0
	match key:
		"queue":
			if L.switchroom(Vector2(at.x,at.z))==0:
				return -12.*swell(clock-book.get("ring",{}).get("closed",INF),3.91)
			retreat=swell(clock-book.get("tracks",INF),3.27)
			retreat=maxf(retreat,swell(clock-book.get("rollcall",INF),3.21))
			retreat=maxf(retreat,swell(clock-book.get("overprint",INF)-1.26,3.87))
			retreat=maxf(retreat,swell(clock-book.get("drawers",INF),1.59))
			retreat=maxf(retreat,swell(clock-state.get("double_entry",{}).get("echo_at",INF),3.48))
		"sounding":
			var water=book.get("water",{})
			if PUMP.has_point(Vector2(at.x,at.z)):
				return -11.*maxf(swell(clock-book.get("inversion",INF)-1.48,2.808),swell(clock-book.get("discharge",INF),3.189))
			if L.SHAFT.has_point(Vector2(at.x,at.z)):
				var staff=book.get("sounding",{})
				return -13.*maxf(swell(clock-staff.get("at",INF),1.66),swell(clock-staff.get("restored",INF),3.09))
			retreat=swell(clock-water.get("crossed",book.get("extra",INF)),1.87)
			retreat=maxf(retreat,swell(clock-water.get("touch",INF),1.36))
			retreat=maxf(retreat,swell(clock-water.get("restored",INF),2.475))
			retreat=maxf(retreat,swell(clock-book.get("ahead",INF)-1.37,1.83))
		"duplicate":
			if L.off_hook(at):
				var call=book.get("ring",{})
				var phase=maxf(swell(clock-call.get("strike",INF),1.61),swell(clock-call.get("reply",INF),2.76))
				return -4.55-10.*phase
			retreat=swell(clock-book.get("train",INF),1.72)
			if TEA.has_point(Vector2(at.x,at.z)):
				retreat=maxf(swell(clock-book.get("edition",INF)-.573,3.02),swell(clock-book.get("last_copy",INF),1.848))
			if OFFICE.has_point(Vector2(at.x,at.z)):
				retreat=maxf(swell(clock-book.get("payroll",INF),3.67),swell(clock-book.get("payroll",INF)-8.22,1.621))
				retreat=maxf(retreat,swell(clock-book.get("payee",INF)-.448,1.954))
			if VAULT.has_point(Vector2(at.x,at.z)):
				var record=book.get("call_slip",{})
				retreat=maxf(swell(clock-record.get("seen",INF)-1.479,1.782),swell(clock-record.get("sealed",INF),2.13))
			if WARD.has_point(Vector2(at.x,at.z)):
				retreat=swell(clock-book.get("drape",INF)-3.98,2.9)
				retreat=maxf(retreat,swell(clock-book.get("bed_shift",INF),2.27))
			if L.LOWER.has_point(Vector2(at.x,at.z)):
				var print_log=book.get("negative",{})
				retreat=maxf(retreat,swell(clock-print_log.get("dark",INF),2.114))
				retreat=maxf(retreat,swell(clock-print_log.get("press",INF),1.891))
			if L.QUEUE.has_point(Vector2(at.x,at.z)):
				var counter=book.get("refund",{})
				retreat=swell(clock-counter.get("ink",INF),.94)
				retreat=maxf(retreat,swell(clock-counter.get("released",INF)-1.07,2.13))
				retreat=maxf(retreat,swell(clock-counter.get("claimed",INF),1.51))
			retreat=maxf(retreat,swell(clock-file.get("filed",INF),4.57))
	# Nearly drop to room tone for both taps. Only the player at the
	# panel should hear the gap, not a teammate still at the file desk.
	if at.distance_squared_to(Vector3(-21.4,-8.4,-60.))<49.:
		if file.has("knock") and not file.has("opened"): return -15.
		retreat=maxf(retreat,swell(clock-file.get("opened",INF),2.52))
	return -9.*retreat
