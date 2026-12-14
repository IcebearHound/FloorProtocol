extends RefCounted
## Body and travel keep the original heading. The eye pose is still the
## real one used by aiming, peer pose packets and a target looking back.
const TURN=.19
const RETURN=.15
const ACTION="shoulder_check"
var amount=0.
var heading=Vector2.ZERO
var sight=Vector2.ZERO
var correction=Vector2.ZERO
var applied=false
var rearm=false

func allowed(p) -> bool:
	var g=p.game; var c=g.campaign
	if not is_instance_valid(c) or not c.active or not c.five_day.enabled() or c.public.get("stage","")!="home": return false
	if g.ui_block or g.phase!="playing" or not g.pointer.gameplay() or c.paused or c.failure: return false
	if p.captured or p.monitor or p.traversing or p.lift_riding or p.hidden or p.downed or p.dev_third_person or p.dev_flying: return false
	if p.inventory.bag_open or p.revive_target or p.death_until>g.state.get("elapsed",0): return false
	return c.actions.talking.is_empty() and c.five_day.local_hold.is_empty() and p.camera.current

func reset():
	amount=0.; correction=Vector2.ZERO; applied=false
	rearm=Input.is_action_pressed(ACTION)

# Restore the steering pose before ladders, furniture, rescue, hiding or
# other camera owners can take over. Never undo a respawn/forced placement.
func unwind(p):
	if rearm and not Input.is_action_pressed(ACTION): rearm=false
	if not applied: return
	applied=false
	if not Vector2(p.yaw,p.pitch).is_equal_approx(sight):
		reset(); return
	p.yaw=heading.x; p.pitch=heading.y
	p.camera.rotation=Vector3(p.pitch,0,0)
	if not allowed(p): reset()

func step(p,dt: float) -> Vector3:
	var down=not rearm and Input.is_action_pressed(ACTION)
	if not down and amount==0.: return Vector3(p.pitch,0,0)
	if not allowed(p):
		reset(); return Vector3(p.pitch,0,0)
	amount=move_toward(amount,1. if down else 0.,dt/(TURN if down else RETURN))
	if amount==0.:
		correction=Vector2.ZERO
		return Vector3(p.pitch,0,0)
	heading=Vector2(p.yaw,p.pitch)
	applied=true
	return pose(p)

func aim(p,motion: Vector2):
	correction-=motion*p.game.sensitivity
	correction=correction.clamp(Vector2(-.85,-.64),Vector2(.85,.64))
	p.camera.rotation=pose(p)

func pose(p) -> Vector3:
	var t=smoothstep(0.,1.,amount)
	var offset=(PI+correction.x)*t
	sight=Vector2(heading.x+offset,lerpf(heading.y,clampf(heading.y,-.18,.18)+correction.y,t))
	p.yaw=sight.x; p.pitch=sight.y
	return Vector3(p.pitch,offset,-.044*sin(t*PI) if p.game.head_bob else 0.)

func cue(p) -> bool:
	if applied or rearm: return false
	var c=p.game.campaign
	var f=c.public.get("five_day",{})
	if f.get("event","")=="D2-03":
		var trail=c.five_day.laundry.stride
		if not is_instance_valid(trail.figure) or not trail.figure.visible or trail.seen_at>=0.: return false
	elif f.get("event","")=="D2-04":
		if not p.view_running or f.done.has("wedge") or f.done.has("escape") or f.world.actors.get("alley_figure",{}).get("phase","")!="pursuit": return false
	else: return false
	return allowed(p)
