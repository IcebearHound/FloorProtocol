extends RefCounted
## One vertical lane per body. The capsule stays over a known landing;
## bank, circling rain and the loose papers carry the spin, not mouse yaw.
const RISE=1.02
const HANG=.38
const RELEASE=RISE+HANG
const FALL=.69
const END=RELEASE+FALL
const HEIGHT=5.4

static func lane(p,stamp: float) -> Dictionary:
	# Use the whole walking shape. A narrow awning beside the head can
	# intersect a shoulder even where the sky ray used by the rain is clear.
	var hit=KinematicCollision3D.new()
	if not p.test_move(p.global_transform,Vector3.DOWN*2.6,hit) or hit.get_normal().y<.65: return {}
	var foot=p.position+Vector3.UP*hit.get_travel().y
	var start=maxf(0.,p.position.y-foot.y)
	var height=HEIGHT
	if p.test_move(p.global_transform,Vector3.UP*HEIGHT,hit):
		height=minf(height,start+maxf(0.,hit.get_travel().y-.08))
	if height<.08: return {}
	return {"foot":foot,"start":start,"height":height,"at":stamp}

static func attach(w,p,path: Dictionary):
	p.wind_lift=path
	if p.perch.amount>0.: p.perch.clear_pose(p)
	p.impact.pin(p)
	p.campaign_pose_history.clear()
	p.velocity=Vector3.ZERO
	p.grounded=false
	p.step_supported=false
	p.ground_grace=0.
	if p.local:
		w.local_hold=""
		w.clear_hold_attempt()

static func altitude(path: Dictionary,t: float) -> float:
	if t<RISE: return lerpf(path.start,path.height,smoothstep(0.,RISE,t))
	if t<RELEASE:
		var sway=sin(PI*(t-RISE)/HANG)
		return path.height-minf(.12,path.height*.06)*sway*sway
	var drop=clampf((t-RELEASE)/FALL,0.,1.)
	return path.height*(1.-drop*drop)

static func pose(p,t: float):
	var pull=smoothstep(0.,.64,t)*(1.-smoothstep(RELEASE,END,t))
	var turn=t*4.8
	if is_instance_valid(p.avatar):
		p.avatar.moving=false
		p.avatar.locomotion="jump"
		p.avatar.rotation.z=pull*(.19*sin(turn)+.08)
	if not p.local or not is_instance_valid(p.camera): return
	var eye=1.04 if p.crouching else 1.64
	p.camera.position=Vector3.UP*eye
	p.camera.rotation=Vector3(p.pitch,p.yaw-p.rotation.y,0.)
	p.camera.fov=p.game.walking_fov
	if not p.game.head_bob: return
	# The horizon lifts first, then the eyes find the landing. Do not
	# spin the view through a full revolution with the paper and spray.
	var look=smoothstep(.43,RELEASE+.18,t)*(1.-smoothstep(END-.27,END,t))
	p.camera.rotation.x=lerpf(p.pitch+.07*pull,-.67,.67*look)
	p.camera.rotation.z=.062*sin(turn)*pull
	p.camera.position.x=.086*cos(turn)*pull
	p.camera.fov+=4.2*pull+3.7*look

static func follow(p,clock: float):
	var path=p.wind_lift
	var t=clock-path.at
	p.position=path.foot+Vector3.UP*altitude(path,t)
	p.target_pos=p.position
	p.grounded=false
	pose(p,t)

# Only a downward sweep into walkable support constitutes a hit. Do
# not score the apex, a ceiling contact, or a timeout over a missing floor.
static func sweep(p,clock: float,dt: float) -> bool:
	var path=p.wind_lift
	var t=clock-path.at
	var target=path.foot.y+altitude(path,t)
	if t>=END: target-=.16
	var dy=target-p.position.y
	var hit=p.move_and_collide(Vector3.UP*dy) if absf(dy)>.00001 else null
	p.velocity=Vector3.UP*(dy/maxf(dt,.001))
	p.target_pos=p.position
	pose(p,t)
	return t>=RELEASE and dy<0. and hit!=null and hit.get_normal().y>=.65

static func release(p,at: Vector3,landed: bool):
	p.wind_lift={}
	p.position=at
	p.last_safe=at
	p.target_pos=at
	p.velocity=Vector3.ZERO
	p.grounded=true
	p.step_supported=true
	p.motion_guard.air_since=-1.
	p.motion_guard.travel_credit=0.
	p.campaign_pose_history.clear()
	p.remote_walk.reset()
	if is_instance_valid(p.avatar):
		p.avatar.rotation.z=0.
		p.avatar.locomotion="crouch" if p.crouching else "idle"
	if p.local:
		p.consume_jump()
		if is_instance_valid(p.camera):
			p.camera.rotation=Vector3(p.pitch,p.yaw-p.rotation.y,0.)
			p.camera.fov=p.game.walking_fov
			# Compress on impact; the walking camera springs back from here.
			var dip=.29 if landed and p.game.head_bob else 0.
			p.camera.position=Vector3.UP*((1.04 if p.crouching else 1.64)-dip)
