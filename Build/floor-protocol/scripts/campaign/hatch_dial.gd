extends RefCounted
## One nonce per sweep. Only the host advances the clock or grades a tap.
## Keep the three 0..1.5 pulls in the save: both wrist rigs follow them.
const PERIOD=[1.15,1.03,.92]
const WINDOW=[.120,.105,.090]
const WARNING=.38
const DRAW=.36
const FLINCH=.33
const DRAG=1.05
const MAX_LAG=.18
const Lip=preload("res://scripts/campaign/hatch_lip.gd")

static func arm(s: Dictionary,first: bool=false):
	var previous=float(s.get("target",0.))
	var target=randf_range(.41,.79)
	if absf(target-previous)<.14:
		target=randf_range(.41,.46) if previous>=.60 else randf_range(.74,.79)
	s.target=clampf(target,.41,.79)
	s.round=Crypto.new().generate_random_bytes(12).hex_encode()
	s.beat="sweep"
	s.clock=-(Lip.GRASP_TIME+WARNING if first else .16)
	s.mark=0.

static func begin(s: Dictionary,guarded: bool,first: bool):
	s.mode="dial"; s.misses=0; s.guarded=guarded; s.progress=0.
	arm(s,first)

static func period(s: Dictionary) -> float:
	return PERIOD[mini(2,int(s.phase))]

static func window(s: Dictionary) -> float:
	var aid=s.get("support","")
	return WINDOW[mini(2,int(s.phase))]+(.015 if s.guarded else 0.)+(.055 if aid=="tool" else .03 if aid=="shoulder" else 0.)

static func settle(s: Dictionary,at: float):
	s.mark=clampf(at/period(s),0.,1.)
	s.clock=0.
	if absf(at-float(s.target)*period(s))<=window(s)*.5:
		s.beat="hit"
	else:
		s.misses+=1
		s.beat="miss" if s.misses==1 else "drag"
		if s.beat=="drag": s.support=""

static func press(s: Dictionary,nonce: String,lag: float) -> bool:
	if s.get("beat","")!="sweep" or s.round!=nonce or s.clock<0.: return false
	settle(s,float(s.clock)-lag)
	return true

static func advance(s: Dictionary,dt: float,lag: float):
	s.clock+=dt
	match s.beat:
		"sweep":
			if s.clock>=period(s)+lag: settle(s,period(s))
		"miss":
			if s.clock>=FLINCH: arm(s)
		"hit":
			var duration=.48 if s.phase==2 else DRAW
			s.progress=1.5*minf(1.,float(s.clock)/duration)
			if s.clock>=duration:
				s.phase+=1; s.progress=0.
				if s.phase<3: arm(s)
				else:
					s.beat="free"; s.ready=true; s.support=""; s.clock=0.
		"drag":
			s.clock=minf(DRAG,s.clock)

static func descent(s: Dictionary) -> float:
	return clampf(float(s.clock)/DRAG,0.,1.) if s.get("beat","")=="drag" else 0.

static func valid(s: Dictionary) -> bool:
	if s.get("beat","") not in ["sweep","miss","hit","drag","free"]: return false
	if not s.get("guarded") is bool or not s.get("round") is String or s.round.length()!=24 or not s.round.is_valid_hex_number(false): return false
	for key in ["mark","misses","target","clock"]:
		var n=s.get(key)
		if not (n is int or n is float) or not is_finite(float(n)): return false
	if s.target<.41 or s.target>.79 or s.mark<0. or s.mark>1.: return false
	if s.misses<0 or s.misses>2 or s.misses!=floor(s.misses) or (s.misses==2)!=(s.beat=="drag") or (s.beat=="miss" and s.misses!=1): return false
	if s.ready!=(s.beat=="free") or (s.beat!="hit" and s.progress!=0.): return false
	if s.beat=="sweep": return s.clock>=-Lip.GRASP_TIME-WARNING-.001 and s.clock<=period(s)+MAX_LAG+.001
	var limit=DRAG if s.beat=="drag" else FLINCH if s.beat=="miss" else .48 if s.beat=="hit" else 0.
	return s.clock>=0. and s.clock<=limit+.001
