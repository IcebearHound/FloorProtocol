extends RefCounted
## Mounted look belongs to a seat on this client, never to the vehicle.
## The chase boom keeps solving behind us (including its wall fallback).
## Neither a turn of the head nor a lens switch changes replicated poses.
const Body=preload("res://scripts/campaign/ride_body.gd")
const PadMotion=preload("res://scripts/pad_motion.gd")
const Caps=preload("res://scripts/pad_caps.gd")
const REAR=preload("res://scripts/campaign/shoulder_check.gd").ACTION
const EYE_NEAR=.028
const MOUNT=.44
var active=false
var rear=false
var gaze=Vector2.ZERO
var glance=Vector2.ZERO
var idle=0.
var returning=false
var rearm=false
var saved_near=.06
var eye=Vector3.ZERO
var tail=Vector3.ZERO
var rest=0.
var controls=0.
var body
var hand_light: Light3D
var drawn=Transform3D.IDENTITY
var height=0.
var bank=0.
var load_pitch=0.
var previous_time=0.

func begin(p,rec: Dictionary):
	saved_near=p.camera.near
	drawn=rec.v.frame
	p.study.reset(); p.shoulder.reset()
	rearm=Input.is_action_pressed(REAR)
	if rec.v.car:
		fit_car(rec,p.game.campaign.rides.Round.Cars)
	elif rec.v.motor:
		# Look past the pilot's shoulder, not through the back of their head.
		eye=Vector3(.236*rec.side,1.681,.61) if rec.seat else Vector3(0.,1.478,.15)
		rest=-.127 if rec.seat else -.213
		if rec.seat==0: controls=atan2(eye.y-1.19,eye.z+.202)
	else:
		eye=Vector3(0.,1.832,-.043)
		rest=-.123

func fit_car(rec: Dictionary,cars):
	var code=rec.v.code
	var spec=cars.MODELS[code]
	var roof=cars.roof(code)
	var hip: Vector3=rec.hip
	var row=cars.row_at(code,rec.seat)
	eye=hip+Vector3(0.,.64,-.053)
	if code not in ["elva","spagattialfresco"]:
		# The last row sits under the descending edge of the headliner.
		eye.y=minf(eye.y,roof-(.192 if row else .151))
	if row:
		# Use a gap between the headrests. On a full bench lean toward
		# the window instead of moving over the middle passenger's lap.
		var ahead=spec.rows[row-1]
		if spec.rows[row].w==3. and hip.x!=0.:
			eye.x=signf(hip.x)*minf(ahead.x+.178,absf(hip.x)+.164)
		elif hip.x!=0.:
			eye.x=signf(hip.x)*maxf(absf(hip.x)-.169,ahead.x*.5 if ahead.w==3. else .149)
		rest=-.082
	else:
		rest=-.151
		if rec.seat==0:
			var wheel=rec.v.model.get_node("Hull/Wheel").position
			controls=atan2(eye.y-wheel.y,eye.z-wheel.z)
	# A rear check is taken at the trailing glass, inside the swept hull.
	# It stays useful even with every headrest and every seat occupied.
	tail=Vector3(0.,roof-.112,spec.hull.y+spec.size.z*.5-.118)

func aboard(rec: Dictionary) -> bool:
	return rec.boarded if rec.v.car else rec.time>=MOUNT

func input(p,rec: Dictionary,event: InputEvent) -> bool:
	if not event is InputEventKey: return false
	var key=event.physical_keycode if event.physical_keycode else event.keycode
	if key==KEY_F1: return p.game.pointer.input(event)
	if key!=KEY_C and not (key==KEY_G and p.game.ride_first_person): return false
	if not event.pressed or event.echo or event.ctrl_pressed or event.meta_pressed: return true
	if key==KEY_G:
		returning=true; glance=Vector2.ZERO
		return true
	p.game.ride_first_person=not p.game.ride_first_person
	gaze=Vector2.ZERO; glance=Vector2.ZERO; idle=0.; returning=false
	rearm=Input.is_action_pressed(REAR)
	var chapter=p.game.campaign
	if p.game.save_settings()!=OK:
		chapter.message("视角已切换，偏好未能保存。",2.2)
	elif chapter.notice_time<=0. and p.game.ride_first_person:
		chapter.message("第一人称　%s 回正 · 按住 %s 回望"%[Caps.label("G"),Caps.label("Alt")],2.2)
	elif chapter.notice_time<=0. and rec.eye:
		chapter.message("第三人称　离开障碍后恢复跟车",1.8)
	else:
		p.game.sound.ui("tab")
	return true

func look(p,rec: Dictionary,motion: Vector2) -> bool:
	if not p.game.ride_first_person or not aboard(rec): return false
	# FieldPad already applies the user's Y direction to stick samples.
	if p.game.invert_y and not PadMotion.active: motion.y=-motion.y
	var delta=-motion*p.game.sensitivity
	if rear:
		glance=(glance+delta).clamp(Vector2(-.62,-.47),Vector2(.62,.43))
	elif not motion.is_zero_approx():
		var limit=2.58 if rec.seat else 2.14
		gaze=(gaze+delta).clamp(Vector2(-limit,-1.52-rest),Vector2(limit,1.08-rest))
		returning=false; idle=0.
	return true

func advance(p,rec: Dictionary,dt: float):
	var chapter=p.game.campaign
	var interrupted=p.game.ui_block or chapter.modal_key=="handbook" or not p.game.pointer.gameplay() or not chapter.actions.talking.is_empty()
	var held=Input.is_action_pressed(REAR)
	if interrupted or not held: rearm=held
	rear=held and not rearm
	if not rear: glance=Vector2.ZERO
	if interrupted or rear: return
	idle+=dt
	# A parked driver or a passenger can keep looking at a landmark.
	# A moving driver eases back only after they stop moving the mouse.
	var rate=0.
	if returning: rate=15.
	elif rec.seat==0 and idle>1.55:
		rate=4.2*smoothstep(.65,4.,absf(rec.v.motion.speed))*smoothstep(1.55,1.93,idle)
	if rate>0.:
		gaze*=exp(-rate*dt)
		if gaze.length_squared()<.000004:
			gaze=Vector2.ZERO; returning=false

func anchor(rec: Dictionary,bob: bool) -> Vector3:
	if rear and rec.v.car: return tail
	var point=eye
	if not rec.v.car and rec.v.motor:
		var lean=sin(bank)
		point.y-=.44*(1.-cos(bank))
		point.x+=lean*1.19
		if not rec.seat:
			if bob: point.z-=.037*smoothstep(0.,6.,absf(rec.v.motion.speed))
			if rear:
				point.x+=rec.side*.293; point.y+=.16
		if bob: point.z-=load_pitch*.19
	elif not rec.v.car:
		point.x+=bank*.69
		if bob:
			point.y-=.082*smoothstep(0.,5.,absf(rec.v.motion.speed))
			point.z-=load_pitch*.44
	if not rear:
		# Pivot about the neck, not about the front axle or seat origin.
		point.x-=sin(gaze.x)*.063
		point.z+=(1.-cos(gaze.x))*.048
		if not rec.v.car and not rec.v.motor:
			point.z-=.091*smoothstep(.36,1.2,-gaze.y)
	if not rec.v.car:
		point.x=clampf(point.x,-.309,.309)
	return point

func present(p,rec: Dictionary,fraction: float,pose: Transform3D):
	drawn=pose
	if not p.game.ride_first_person or not aboard(rec):
		if active: release(p)
		return
	var now=rec.time+fraction/Engine.physics_ticks_per_second
	var dt=clampf(now-previous_time,0.,.1)
	previous_time=now
	var m=rec.v.motion
	if not active:
		# Include the eye skin in the same cabin bounce as the original
		# sleeves. Never light the walking view or alter a shared material.
		var lamp=rec.v.reflection
		if is_instance_valid(lamp) and not (lamp.light_cull_mask&2):
			hand_light=lamp; hand_light.light_cull_mask|=2
	if not active or absf(height-pose.origin.y)>.4:
		height=pose.origin.y
		bank=0. if rec.v.car else m.bank
		load_pitch=0. if rec.v.car else m.pitch
		dt=0.
	active=true
	# Keep grips or wheel near the lower third across the different racks.
	# Limit downward pitch so a narrow field of view still shows the road.
	if controls>0.:
		rest=clampf(atan(.596*tan(deg_to_rad(p.game.walking_fov)*.5))-controls,-.286,-.132)
	advance(p,rec,dt)
	if not rec.v.car:
		height=lerpf(height,pose.origin.y,1.-exp(-19.*dt))
		bank=lerpf(bank,m.bank,1.-exp(-34.*dt))
		load_pitch=lerpf(load_pitch,m.pitch,1.-exp(-19.*dt))
	var yaw=atan2(pose.basis.z.x,pose.basis.z.z)
	var level=Basis(Vector3.UP,yaw)
	var point=anchor(rec,p.game.head_bob)
	# Four-wheel pose already contains the suspension. Stand-up riders
	# balance over the pads rather than swinging out with cross-camber.
	var origin=pose*point if rec.v.car else pose.origin+level*point
	if not rec.v.car: origin.y=height+point.y
	var aim=Vector2(PI,-.189)+glance if rear else Vector2(0.,rest)+gaze
	var slope=asin(clampf(-pose.basis.z.y,-.32,.32))
	aim.y+=slope*cos(aim.x)*.72
	var roll=0.
	if p.game.head_bob and not rear:
		var camber=atan2(pose.basis.x.y,pose.basis.y.y)
		roll=clampf(camber*.19-bank*.154,-.076,.076)*cos(aim.x)
		aim.y+=load_pitch*.18
	var facing=level*Basis(Vector3.UP,aim.x)*Basis(Vector3.RIGHT,clampf(aim.y,-1.52,1.18))*Basis(Vector3.BACK,roll)
	p.camera.global_transform=Transform3D(facing,origin)
	var mask=(rec.view_mask|2)&~4
	if not is_equal_approx(p.camera.near,EYE_NEAR): p.camera.near=EYE_NEAR
	if p.camera.cull_mask!=mask: p.camera.cull_mask=mask
	if p.camera.fov!=p.game.walking_fov: p.camera.fov=p.game.walking_fov
	if not is_instance_valid(body):
		body=p.get_node_or_null("RidingSkin")
		if not body:
			body=Body.new(); body.name="RidingSkin"; body.hide()
			p.add_child(body)
	if rear or not p.camera.current: body.hide()
	else: body.follow(p.equipment)

# A front phone lens looks at the actual resident, not at the offset
# used to see around another person's helmet or along the aisle.
func portrait(p,rec: Dictionary) -> Transform3D:
	var focus=eye
	if rec.v.car: focus.x=rec.hip.x
	elif rec.v.motor: focus.x=0.
	focus.y-=.069
	var base=drawn
	if not rec.v.car: base=rec.v.model.global_transform.orthonormalized()
	var target=base*focus
	var turn=gaze.x if active else rec.orbit
	var tilt=gaze.y if active else rec.pitch+.268
	var reach=.415 if rec.v.car else .422 if rec.seat else .87
	var swing=clampf(turn,-.56,.56) if rec.v.car else turn
	if not rec.v.car and rec.v.motor and rec.seat:
		swing=clampf(turn,-.17,.17)-rec.side*.84
	var aim=base.basis*Basis(Vector3.UP,swing+PI)*Basis(Vector3.RIGHT,clampf(tilt-.09,-.24,.15))
	var space=p.get_world_3d().direct_space_state
	var gap=p.game.campaign.rides.Rider.clearance(space,rec.ray,target,aim,reach)
	return Transform3D(aim,target+aim.z*gap)

func release(p):
	active=false; rear=false; glance=Vector2.ZERO
	p.camera.near=saved_near
	if is_instance_valid(body): body.hide()
	if is_instance_valid(hand_light): hand_light.light_cull_mask&=~2
	hand_light=null

func close(p,_rec: Dictionary):
	if active: release(p)
	p.shoulder.reset(); p.study.reset()
