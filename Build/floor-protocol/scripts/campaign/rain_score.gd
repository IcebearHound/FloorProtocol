extends RefCounted
## The score is keyed to *saved* story time. Loading never rolls new odds
## every frame or changes a code, inventory roll or other resident's RNG.
const Rules=preload("res://scripts/campaign/rain_rules.gd")
const STREET=["crossing","soles","borrow","wick"]
const HOUSE=["dial","climb","soles","sill"]
const PERIOD=47.
const RECOVERY=27.
const SCENES=["D1-02","D1-04","D1-05","D2-01","D2-02","D3-02","D3-03","D3-05","D4-02","D5-02","D5-03"]

static func eligible(f: Dictionary) -> bool:
	if f.get("failed",false) or f.get("event","") not in SCENES: return false
	var done=f.done
	match f.event:
		"D1-02": return not done.has("parcel")
		"D1-04": return done.has("callback")
		"D1-05": return not done.has("flashlight")
		"D2-01": return done.has("receive")
		"D2-02": return not done.has("ticket")
		"D3-02": return not done.has("cargo")
		"D3-03": return not done.has("gather")
		"D4-02": return not done.has("windows")
		"D5-03": return not done.has("breaker")
	return true

# Deal without replacement within a hand. The first hand starts in a
# different place in each investigation. Empty hands are rest, not a scare.
static func hand(seed_value: int,index: int,inside: bool) -> Array:
	var choices=(HOUSE if inside else STREET).duplicate()
	var rng=Rules.random_stream(seed_value,7501+index*2+int(inside))
	for i in range(choices.size()-1,0,-1):
		var other=rng.randi_range(0,i)
		var card=choices[other]; choices[other]=choices[i]; choices[i]=card
	return choices

static func window(seed_value: int,slot: int) -> Vector2:
	var rng=Rules.random_stream(seed_value,383+slot*31)
	var when=rng.randf_range(5.7,12.7)
	return Vector2(when,when+rng.randf_range(19.2,28.3))

# A shared encounter takes an existing street opening, never an extra roll.
# Keep some isolated footsteps, and leave the end of an obstructed window
# to the ordinary local deck. The private hand must not decide the host's slot.
const FALLBACK=3.
static func linked(seed_value: int,slot: int) -> bool:
	var lead=hand(seed_value,floori(float(slot)/STREET.size()),false)[slot%STREET.size()]
	return lead=="crossing" or lead=="soles" and Rules.random_stream(seed_value,3017+slot).randf()<.56

static func pursued(f: Dictionary) -> bool:
	if f.world.get("rain",{}).get("mode","gone")!="gone": return true
	for actor in f.world.get("actors",{}).values():
		if actor.get("chasing",false) or actor.has("tell") or actor.get("phase")=="pursuit": return true
	return false

static func options(seed_value: int,slot: int,inside: bool,previous: String) -> Array:
	var count=HOUSE.size() if inside else STREET.size()
	var choices=hand(seed_value,floori(float(slot)/count),inside)
	for i in slot%count: choices.push_back(choices.pop_front())
	if choices.front()==previous: choices.push_back(choices.pop_front())
	return choices
