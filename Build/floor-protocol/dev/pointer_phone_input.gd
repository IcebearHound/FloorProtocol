extends "res://scripts/pointer_policy.gd"
## Deterministic input routing without capturing the desktop pointer during hidden QA.
# A mouse gesture must go through the mouse branch, not the physical
# keyboard or InputMap. Mouse button numbers are not keyboard keycodes.
static func field_event(command: int,down: bool=true) -> InputEvent:
	if command==MOUSE_BUTTON_LEFT:
		var button=InputEventMouseButton.new()
		button.button_index=MOUSE_BUTTON_LEFT; button.pressed=down
		return button
	var key=InputEventKey.new()
	key.keycode=command; key.physical_keycode=command; key.pressed=down
	return key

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
