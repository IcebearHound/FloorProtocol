extends RefCounted
## Shared timing for both the shift rules and the local sound mix.
static func active(s: Dictionary) -> bool:
	var phase=fmod(float(s.elapsed),48.0)
	return s.rules.has("bell") and phase>=40.0 and phase<44.0
