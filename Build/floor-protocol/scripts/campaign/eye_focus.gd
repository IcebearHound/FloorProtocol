extends RefCounted
## A resident peering at a distant detail. Project through the *same*
## walking camera: no second view, auto-aim or extra reach.
const POWER=2.75
const STUDY_PACE=.54
const IN_TIME=.24
const OUT_TIME=.16
var held=false
var latched=false
var phase=0.
var scale=1.
var plain=0.
var projected=0.
var inspection_time=0.

func allowed(p) -> bool:
	if p.traversing: return p.shoulder.allowed(p,true)
	if not p.free_look_presented or p.turn_phase<1. or p.view_running or p.shoulder.applied: return false
	var g=p.game
	if is_instance_valid(g.campaign) and g.campaign.active: return p.shoulder.allowed(p)
	return p.camera.current and g.pointer.gameplay() and not g.pointer.blocked() and not g.hud.grabbed() and not g.hud.recorder.open and not (p.hidden or p.downed or p.lift_riding or p.revive_target or p.restrained() or p.dev_third_person or p.dev_flying or p.inventory.bag_open)

func press(p,event: InputEventMouseButton) -> bool:
	if event.button_index!=MOUSE_BUTTON_MIDDLE: return false
	if not event.pressed:
		var owned=held
		if not latched: held=false
		return owned
	if not allowed(p): return false
	inspection_time=0.
	latched=not held and p.game.tap_to_study and not event.has_meta(&"field_pad")
	held=latched or not p.game.tap_to_study or event.has_meta(&"field_pad")
	return true

func hint(p,verb="按住细看") -> String:
	if not is_instance_valid(p) or held or phase!=0. or not allowed(p): return ""
	return "[ 鼠标中键 ] "+(verb.replace("按住","点按") if p.game.tap_to_study and not preload("res://scripts/pad_caps.gd").active else verb)

# Step lightly at full magnification. Use the optical travel itself: no
# second toggle or deceleration timer left behind on sprint or pause.
func footing() -> float:
	return lerpf(STUDY_PACE,1.,inverse_lerp(1./POWER,1.,scale))

func reset():
	held=false; latched=false
	inspection_time=0.
	phase=0.; scale=1.; projected=0.

# Undo only this lens before a scripted pose (chair, cabinet, rescue,
# forced pivot) gets the camera. Never undo a new owner's field of view.
func unwind(p):
	if projected!=0.:
		if not is_equal_approx(p.camera.fov,projected):
			reset(); return
		p.camera.fov=plain
		projected=0.
	if not allowed(p):
		reset(); return
	if held and not latched and not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE): held=false

func apply(p,delta: float,running: bool):
	if not held and phase==0. and inspection_time<=0.: return
	if running or not allowed(p):
		reset(); return
	inspection_time=maxf(0.,inspection_time-delta)
	var studying=held or inspection_time>0.
	phase=move_toward(phase,1. if studying else 0.,delta/(IN_TIME if studying else OUT_TIME))
	# Linear travel in log magnification; the same screen motion produces
	# the same displacement near the reticle at every configured FOV.
	scale=pow(POWER,-smoothstep(0.,1.,phase))
	if phase==0.: return
	plain=p.camera.fov
	projected=rad_to_deg(2.*atan(tan(deg_to_rad(plain)*.5)*scale))
	p.camera.fov=projected
