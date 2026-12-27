extends "res://scripts/pointer_policy.gd"
## Deterministic input routing without capturing the desktop pointer during hidden QA.
func setup(owner):
	super.setup(owner)
	# Other hidden GPU fixtures can change desktop focus during an input test.
	# Explicit lose_focus/gain_focus calls still test the real focus policy.
	owner.get_window().focus_exited.disconnect(lose_focus)
	owner.get_window().focus_entered.disconnect(gain_focus)
	focused=true
func owns_focus() -> bool: return focused
# As in PointerPolicy, taking over with a pad releases the desktop pointer
# but not gameplay. Keep explicit focus and F1 meaningful even headless.
func gameplay() -> bool: return focused and (engaged or PadMotion.active)
func refresh():
	if resume_pending and focused and not blocked(): engaged=true; resume_pending=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
