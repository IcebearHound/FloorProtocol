extends "res://scripts/pointer_policy.gd"
## QA-only input intent. Native focus/capture policy remains unchanged.
func owns_focus() -> bool: return true
func gameplay() -> bool: return true
func refresh(): Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
