extends RefCounted
## Signed yaw in rad/s. Integrate the area under the response curve, not
## the end-of-tick rate, so a quick tap turns through the same angle at
## different physics rates. The driver can always catch a turn by opposing it.
var rate=0.

func advance(wanted: float,dt: float,lag: float) -> float:
	if rate==wanted: return wanted*dt
	if lag<=.001:
		rate=wanted
		return wanted*dt
	if rate*wanted<0.: lag*=.26
	var before=rate
	rate=lerpf(rate,wanted,1.-exp(-dt/lag))
	if absf(rate-wanted)<.004: rate=wanted
	return wanted*dt+(before-rate)*lag
