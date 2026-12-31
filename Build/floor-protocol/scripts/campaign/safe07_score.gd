extends RefCounted
## Three sections of the same 105 s recording, chosen at the listener,
## not the closest player on the host. All levels are pre-fader dB.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const THEMES=["countertone","halfpitch","undercopy"]
const Walk=preload("res://scripts/campaign/safe07_walk.gd")
const OFFICE=Rect2(18.,-16.,24.,7.5)
const TEA=Rect2(18.,-8.5,10.5,7.5)
const VAULT=Rect2(-42.,-16.,10.5,7.5)
const ENTRY=Rect2(-12.,-10.,24.,30.)
const READING=Rect2(-42.,-5.5,24.,10.5)
const WARD=Rect2(18.,-16.,21.,12.)
const TRANSFER=Rect2(-12.,-4.,48.,3.)
const DUCT=Rect2(.5,-4.,12.5,4.)
const PUMP=Rect2(18.,-16.,24.,12.)
const WEST=Vector3(-27.,-8.4,-19.)

static func cue(state: Dictionary,at: Vector3,lane: int=-1) -> String:
	if not state.has("terraced"): return ""
	if lane>=0: return "sounding" if lane in [Walk.MAIN,Walk.WEST,Walk.STAFF] else "duplicate"
	var point=Vector2(at.x,at.z)
	var book=state.get("imprints",{})
	if not L.flight(at).is_empty() or L.in_freight(at,.57): return "sounding"
	match L.number(at):
		1:
			if OFFICE.has_point(point): return "duplicate" if book.has("payroll") else "queue"
			if TEA.has_point(point) and book.has("edition"): return "duplicate"
			if VAULT.has_point(point) and book.has("call_slip"): return "duplicate"
			if L.QUEUE.has_point(point): return "duplicate" if book.has("refund") else "queue"
			if ENTRY.has_point(point) or READING.has_point(point): return "queue"
		2:
			if WARD.has_point(point) and book.has("drape"): return "duplicate"
			if TRANSFER.has_point(point): return "duplicate" if book.has("transit") else "queue"
			if state.elapsed-book.get("ahead",-INF)<7. and at.distance_squared_to(Vector3(0,-4.2,-19.))<104.: return "sounding"
		3:
			if L.off_hook(at): return "duplicate"
			if L.switchroom(point)==0 or L.LOBBY.has_point(point): return "queue"
			if DUCT.has_point(point): return "duplicate" if book.has("train") else "queue"
			if PUMP.has_point(point) and book.has("inversion") and state.elapsed-book.get("discharge",INF)<5.: return "sounding"
			if at.distance_squared_to(WEST)<83.: return "sounding"
		4:
			if L.SHAFT.has_point(point) or Rect2(-42.,-28.,12.,9.).has_point(point): return "sounding"
			if L.LOWER.has_point(point): return "duplicate"
	return ""

static func swell(t: float,duration: float) -> float:
	if t<-.16 or t>=duration: return .0
	return smoothstep(-.16,.0,t)*(1.-smoothstep(duration*.49,duration,t))

static func adjustment(state: Dictionary,key: String,at: Vector3,lane: int=-1,peer: int=1) -> float:
	var deck=L.number(at)
	var here=Vector2(at.x,at.z)
	var clock=state.elapsed
	var book=state.get("imprints",{})
	var file=state.get("section_file",{})
	var retreat=.0
	match key:
		"queue":
			if deck==3 and L.switchroom(here)==0:
				return -12.*swell(clock-book.get("ring",{}).get("closed",INF),3.91)
			retreat=swell(clock-book.get("tracks",INF),3.27)
			retreat=maxf(retreat,swell(clock-book.get("rollcall",INF),3.21))
			retreat=maxf(retreat,swell(clock-book.get("overprint",INF)-1.26,3.87))
			retreat=maxf(retreat,swell(clock-book.get("drawers",INF),1.59))
			retreat=maxf(retreat,swell(clock-state.get("double_entry",{}).get("echo_at",INF),3.48))
		"sounding":
			var water=Walk.water(book,peer)
			if deck==3 and lane<0 and PUMP.has_point(here):
				return -11.*maxf(swell(clock-book.get("inversion",INF)-1.48,2.808),swell(clock-book.get("discharge",INF),3.189))
			if lane==Walk.STAFF or (deck==4 and L.SHAFT.has_point(here)):
				var staff=book.get("sounding",{})
				return -13.*maxf(swell(clock-staff.get("at",INF),1.66),swell(clock-staff.get("restored",INF),3.09))
			if lane<0 and L.in_freight(at):
				retreat=swell(clock-file.get("fourth_lamp",INF)-.358,2.45)
			retreat=maxf(retreat,swell(clock-water.get("crossed",water.get("at",INF)),1.87))
			retreat=maxf(retreat,swell(clock-water.get("touch",INF),1.36))
			retreat=maxf(retreat,swell(clock-water.get("restored",INF),2.475))
			retreat=maxf(retreat,swell(clock-book.get("ahead",INF)-1.37,1.83))
		"duplicate":
			if lane<0 and L.off_hook(at):
				var call=book.get("ring",{})
				var phase=maxf(swell(clock-call.get("strike",INF),1.61),swell(clock-call.get("reply",INF),2.76))
				return -4.55-10.*phase
			if deck==3 and lane<0: retreat=swell(clock-book.get("train",INF),1.72)
			if deck==1 and TEA.has_point(here):
				retreat=maxf(swell(clock-book.get("edition",INF)-.573,3.02),swell(clock-book.get("last_copy",INF),1.848))
			if deck==1 and OFFICE.has_point(here):
				retreat=maxf(swell(clock-book.get("payroll",INF),3.67),swell(clock-book.get("payroll",INF)-8.22,1.621))
				retreat=maxf(retreat,swell(clock-book.get("payee",INF)-.448,1.954))
			if deck==1 and VAULT.has_point(here):
				var record=book.get("call_slip",{})
				retreat=maxf(swell(clock-record.get("seen",INF)-1.479,1.782),swell(clock-record.get("sealed",INF),2.13))
			if deck==2 and WARD.has_point(here):
				retreat=swell(clock-book.get("drape",INF)-3.98,2.9)
				retreat=maxf(retreat,swell(clock-book.get("bed_shift",INF),2.27))
			if lane==Walk.PRINT or (deck==4 and L.LOWER.has_point(here)):
				var print_log=book.get("negative",{})
				retreat=maxf(retreat,swell(clock-print_log.get("dark",INF),2.114))
				retreat=maxf(retreat,swell(clock-print_log.get("press",INF),1.891))
			if lane==Walk.RETURN or (deck==1 and L.QUEUE.has_point(here)):
				var counter=book.get("refund",{})
				retreat=swell(clock-counter.get("ink",INF),.94)
				retreat=maxf(retreat,swell(clock-counter.get("released",INF)-1.07,2.13))
				retreat=maxf(retreat,swell(clock-counter.get("claimed",INF),1.51))
			if deck==4: retreat=maxf(retreat,swell(clock-file.get("filed",INF),4.57))
	# Silence before the second knock belongs to the person at the door.
	if lane<0 and at.distance_squared_to(WEST)<42.:
		if file.has("knock") and not file.has("opened"): return -15.
		retreat=maxf(retreat,swell(clock-file.get("opened",INF),2.52))
	return -9.*retreat
