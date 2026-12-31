extends RefCounted
## Zero is the instant the intruder reaches the *outside* of the bathroom.
## The host owns this clock. No player timestamp, key repeat or press count
## contributes force. Every impact closes before the next signal appears.
const FILM=8.25
const KNOCKS=[-7.54,-6.66,-5.82]
const SNAP=-5.82
const STRIKES=[4.2,6.12,7.61,9.35,10.64,11.86,13.37,14.56]
const DAMAGE=[33.,36.,35.,39.,36.,40.,37.,44.]
const GRACE=.23
# Enough to turn and sprint from the front row, reach the rim and get
# one's head under the panel. Waiting until the latch fails is still risky.
const LAST_CHANCE=3.15
const KEYS=["A","W","D"]
const ARROWS=["←","↑","→"]

static func active(s: Dictionary) -> bool:
	return s.get("phase","") in ["film","brace","last","lost","quiet"]

static func fixed(s: Dictionary,id: int) -> bool:
	return active(s) and (s.phase in ["film","lost","quiet"] or s.held.has(id) or s.runners.has(id))

static func cue(i: int) -> float:
	return STRIKES[i]-[1.55,1.36,1.1,1.28,.98,.92,1.12,.87][i]

static func span(i: int) -> float:
	return lerpf(.39,.235,float(i)/(STRIKES.size()-1))

static func direction(s: Dictionary,id: int) -> int:
	# Only the current direction is in flight. A held key cannot satisfy
	# the next cue, and nearby peers often need opposite shoulders.
	return posmod(int(s.counter)+id,3)

static func stamp(s: Dictionary,command: String) -> String:
	# Changing grips or escaping exactly on a beat must not lose E to the
	# wave boundary. Only QTE inputs are bound to a particular blow.
	return "%d:%d"%[s.take,s.wave] if command in KEYS else str(s.take)

static func strike(s: Dictionary,id: int,command: String) -> bool:
	var i=int(s.wave)
	if s.phase!="brace" or i>=STRIKES.size() or not s.held.has(id) or s.picks.has(id): return false
	if command not in KEYS or s.time<cue(i) or s.time>STRIKES[i]+(.075 if id==1 else GRACE): return false
	var correct=KEYS[direction(s,id)]==command
	var early=s.time<STRIKES[i]-span(i)
	s.picks[id]="early" if early else "hit" if correct else "wrong"
	if s.picks[id]=="hit":
		var grip=s.held[id]
		grip.drive=s.time
		grip.side=direction(s,id)-1
	return true

# Successful inputs plant the shoulder before the knock. The timestamp is
# shared with the other avatars, so the visible effort follows each player.
static func effort(grip: Dictionary,t: float) -> float:
	var age=t-float(grip.get("drive",-10.))
	return smoothstep(0.,.082,age)*(1.-smoothstep(.18,.56,age))

static func resolve(s: Dictionary,crew: Array):
	var right=0
	var floor_count=0
	for id in crew:
		if s.runners.has(id): continue
		floor_count+=1
		if s.held.has(id) and s.picks.get(id)=="hit": right+=1
	# A partner who actually made it to the hatch no longer needs covering.
	# An absent hand on the floor still costs its share of the impact.
	var share=float(right)/maxi(1,floor_count)
	var i=int(s.wave)
	if floor_count>0:
		s.integrity=clampf(s.integrity-DAMAGE[i]*(1.-share)+(4. if right==floor_count else 0.),0.,100.)
	s.previous=s.picks
	s.picks={}
	s.covered=right
	s.exposed=floor_count
	s.wave=i+1
	if s.wave<STRIKES.size(): s.counter=(int(s.counter)+randi_range(1,2))%3

static func impact(s: Dictionary,t: float) -> float:
	var amount=0.
	if t<0.:
		if s.opened: return 0.
		for at in KNOCKS: amount+=kick(t-at)*(1. if at==SNAP else .52)
	elif s.phase in ["brace","last","lost","quiet"]:
		for at in STRIKES:
			if s.phase!="brace" and at>s.changed: break
			amount+=kick(t-at)
		if s.phase=="last": amount+=.6*kick(t-s.changed-1.16)
		if s.phase=="lost": amount+=1.3*kick(t-s.changed)
	return amount

static func kick(age: float) -> float:
	if age<0. or age>.56: return 0.
	return (1.-exp(-110.*age))*exp(-8.1*age)*sin(32.*age+1.1)
