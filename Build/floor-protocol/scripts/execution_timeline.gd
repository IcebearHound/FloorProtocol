extends RefCounted

# Seconds, shared by server, third-person clips and the victim presentation.
const DURATION=2.15
const WINDUP=.22
const BRUTE_WINDUP=.62
const HIT_DELAY=.10
const MIMIC_CONTACT=.20
const MIMIC_REVEAL_GRACE=.65
const IMPACTS=[.12,.78,1.43]

static func style(kind: String) -> String:
	return "slam" if kind=="brute" else "rake" if kind=="watcher" else "grab"

static func curve(t: float,keys: Array) -> float:
	for i in range(1,keys.size()):
		if t<=keys[i][0]:
			return lerpf(keys[i-1][1],keys[i][1],smoothstep(keys[i-1][0],keys[i][0],t))
	return keys.back()[1]

static func impact(t: float) -> float:
	var strength=0.0
	for at in IMPACTS:
		if t>=at: strength+=exp(-(t-at)*22.0)
	return minf(strength,1.0)

static func fall(t: float) -> float:
	return smoothstep(1.43,1.95,t)

static func blackout(t: float) -> float:
	return smoothstep(1.78,2.12,t)

static func bone(role: String,kind: String,t: float) -> Vector3:
	var p=Vector3.ZERO
	var left=role.begins_with("left")
	var sign_side=1.0 if left else -1.0
	var grab=curve(t,[[0,0],[.12,1],[.45,.85],[.66,.75],[.78,1],[1.15,.85],[1.43,1],[2.15,.95]])
	var strike=curve(t,[[0,0],[.12,.9],[.40,.55],[.64,0],[.78,1],[1.1,.55],[1.29,0],[1.43,1],[2.15,.85]])
	if role.ends_with("_arm"):
		p.x=lerpf(-.45,-1.65,grab) if left else lerpf(.25,-1.85,strike)
		p.z=sign_side*lerpf(.25,-.16,grab)
		if kind=="slam": p.x=lerpf(-2.7,-1.4,strike); p.z=sign_side*.20
		if kind=="rake" and not left: p.y=lerpf(-.7,.65,strike); p.z=-.4+strike*.65
	if role.ends_with("_forearm"):
		p.x=-.35-.55*grab if left else -.25-.75*(1.0-strike)
		if kind=="slam": p.x=-.4-.8*(1-strike)
	if role.ends_with("_hand"): p.x=-.12; p.z=sign_side*.12
	if role=="spine": p.x=.08+.09*grab+.08*strike; p.y=.10*(1.0-strike)
	if role=="chest": p.x=.02+.03*strike
	if role=="head": p.x=.02+.04*grab; p.z=.05 if kind=="slam" else -.08+.12*strike
	if role=="hips": p.x=.04*strike; p.y=-.08*(1.0-strike)
	if role.ends_with("_thigh"): p.x=.18*strike if left else -.12
	if role.ends_with("_shin"): p.x=-.18*strike
	return p

static func body(t: float) -> Vector3:
	return Vector3(0,-.06*curve(t,[[0,0],[.12,1],[.55,.3],[.78,1],[1.2,.4],[1.43,1],[2.15,1]]),curve(t,[[0,0],[.12,.13],[.45,.05],[.66,-.07],[.78,.12],[1.28,-.07],[1.43,.15],[2.15,.08]]))
