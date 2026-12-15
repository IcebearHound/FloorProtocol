extends RefCounted
## Motor targets for the door: partial movements, a pause and a held stare.
## A session/event seed varies the cuts without changing them on time seeks.
const DURATION=4.30
const PULSES=[Vector2(0.0,.26),Vector2(.39,.48),Vector2(.60,.87),Vector2(2.14,2.32),Vector2(2.53,3.05)]

static func sample(age: float,variation: int=0) -> float:
	if age<0 or age>=DURATION: return 0.0
	for i in PULSES.size():
		var jitter=sin(float(variation%8191)*.73+float(i)*2.17)*.035
		var start=0.0 if i==0 else PULSES[i].x+jitter
		var end=PULSES[i].y+jitter
		if age>=start and age<end: return 1.0
	return 0.0
