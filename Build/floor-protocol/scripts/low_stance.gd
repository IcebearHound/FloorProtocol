extends RefCounted
## Only a local control preference, never another replicated stance. The
## normal crouching bit still drives hearing, cameras, head height and speed.
var low=false
var last_free=-2

func wants(p,can_move: bool,rail: bool,paired: bool) -> bool:
	var now=Engine.get_physics_frames()
	var toggle=p.game.tap_to_crouch
	# A real pose owner (hiding, falling, ladders, transport...) skips this
	# input path. Never carry its last pose out of a cabinet or across a retry.
	if not toggle or rail or paired or now>last_free+1 or p.game.phase!="playing":
		low=false
	last_free=now
	if not toggle:
		return can_move and not paired and (rail or Input.is_action_pressed("crouch"))
	if paired: return false
	if rail: return true
	# Opening a phone or ungrabbing the cursor doesn't stand a hidden
	# survivor up in the middle of a search. Ignore UI key presses entirely.
	if not can_move: return low
	if Input.is_action_just_pressed("crouch"):
		low=not low
	elif low and (Input.is_action_just_pressed("sprint") or Input.is_action_just_pressed("jump")):
		low=false
	return low
