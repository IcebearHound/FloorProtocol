extends RefCounted
## Mounted look belongs to a seat on this client, never to the vehicle.
## The chase boom keeps solving behind us (including its wall fallback).
## Neither a turn of the head nor a lens switch changes replicated poses.
const Body=preload("res://scripts/campaign/ride_body.gd")
const Cars=preload("res://scripts/campaign/road_models.gd")
const Glass=preload("res://shaders/ride_glass.gdshader")
const PadMotion=preload("res://scripts/pad_motion.gd")
const REAR=preload("res://scripts/campaign/shoulder_check.gd").ACTION
const EYE_NEAR=.028
const HINT="ride_view"
static var offered=false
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
var max_drop=.273
var fitted_seat=-1
var posed_seat=-1
var posed_rig=0
var opening_yaw=0.
var panes=[]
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
		fit_car(rec)
		prepare_glass(rec.v.model)
	elif rec.v.motor:
		# Look past the pilot's shoulder, not through the back of their head.
		eye=Vector3(.236*rec.side,1.681,.61) if rec.seat else Vector3(0.,1.478,.15)
		rest=-.127 if rec.seat else -.213
		if rec.seat==0:
			var fork=rec.v.steering
			var grip=fork.position+fork.get_node("GripL").position
			controls=atan2(eye.y-grip.y,eye.z-grip.z)
	else:
		eye=Vector3(0.,1.832,-.043)
		rest=-.123

func fit_car(rec: Dictionary):
	var code=rec.v.code
	var spec=Cars.MODELS[code]
	var roof=Cars.roof(code)
	var hip: Vector3=rec.hip
	var row=Cars.row_at(code,rec.seat)
	fitted_seat=rec.seat
	controls=0.; opening_yaw=0.
	eye=hip+Vector3(0.,.64,-.077)
	if code not in ["elva","spagattialfresco"]:
		# The last row sits under the descending edge of the headliner.
		eye.y=minf(eye.y,roof-(.192 if row else .151))
		if code in ["frackcruiser91baero","frackenforcer"]: eye.y-=.028
		if code=="spagattivongola": eye.y-=.014
	if row:
		# Use a gap between the headrests. On a full bench lean toward
		# the window instead of moving over the middle passenger's lap.
		var ahead=spec.rows[row-1]
		if spec.rows[row].w==3. and hip.x!=0.:
			eye.x=signf(hip.x)*minf(ahead.x+.178,absf(hip.x)+.164)
		elif hip.x!=0.:
			eye.x=signf(hip.x)*maxf(absf(hip.x)-.169,ahead.x*.5 if ahead.w==3. else .149)
		rest=-.028
		if code in Cars.DUTY:
			# Real security partitions: the cruiser has a split sightline;
			# the other two have a solid panel. Start at the nearest window,
			# keeping the divider and the grilles intact. G still faces ahead.
			var side=-signf(hip.x)
			if code=="frackcruiser91baero":
				opening_yaw=side*.42 if side!=0. else .135
			else:
				opening_yaw=side*.80 if side!=0. else 1.09
			if code=="frackwarden": eye.y=hip.y+.568
	else:
		rest=-.082 if code!="spagattishu" else -.056
		if rec.seat==0:
			# Fit the seat's fore/aft travel to the actual wheel. Use the
			# neutral grip 27 mm above its hub, not the rotating hand bones.
			var wheel=rec.v.steering.position
			var drop=eye.y-wheel.y-.027
			max_drop=.058 if code=="spagattishu" else .103
			var reach=drop/tan(.469+max_drop)+.012
			eye.z=clampf(wheel.z+reach,hip.z-.077,hip.z+.028)
			controls=atan2(drop,eye.z-wheel.z)
	gaze=Vector2(opening_yaw,0.)
	returning=false; idle=0.
	# A rear check is taken at the trailing glass, inside the swept hull.
	# It stays useful even with every headrest and every seat occupied.
	tail=Vector3(0.,roof-.112,spec.hull.y+spec.size.z*.5-.118)
	if code=="elva": tail.y=roof-.026 # Clear the raised air brake.

func prepare_glass(model: Node3D):
	# Door glass moves with its parent. Override only this instance's
	# surface, sharing a shader per factory material, never the mesh.
	var finishes={}
	for pane in model.find_children("Glass","MeshInstance3D",true,false):
		var stock=pane.get_active_material(0)
		if not stock is StandardMaterial3D: continue
		if not finishes.has(stock):
			var inside=ShaderMaterial.new()
			inside.shader=Glass
			inside.set_shader_parameter("tint",stock.albedo_color)
			inside.set_shader_parameter("finish",Vector2(stock.metallic,stock.roughness))
			finishes[stock]=inside
		panes.append({"pane":pane,"inside":finishes[stock],"prior":null})

# The split dashboard owns C/G. Only teach the extra hold once, with the
# chapter's own key chip, and get out of the way when it is used.
func hint(c,rec: Dictionary) -> bool:
	if c.notice_time>0. or not c.notice.visible or not c.actions.talking.is_empty(): return false
	if not c.game.ride_first_person:
		if not rec.eye: return false
		c.message("离开障碍后恢复跟车",1.8,HINT)
	else:
		if offered or not rec.boarded: return false
		offered=true
		if rec.v.car and rec.seat!=0 and rec.v.seats[0]!=0: return false
		c.message("[ 按住 Alt ] 回望",2.,HINT)
	return true

func clear_hint(c):
	if is_instance_valid(c) and c.notice_kind==HINT and is_instance_valid(c.notice):
		c.notice.text=""; c.notice_kind=""; c.notice_time=0.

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
	gaze=Vector2(opening_yaw,0.); glance=Vector2.ZERO; idle=0.; returning=false
	rearm=Input.is_action_pressed(REAR)
	var chapter=p.game.campaign
	clear_hint(chapter)
	if p.game.save_settings()!=OK:
		chapter.message("视角已切换，偏好未能保存。",2.2)
	elif not hint(chapter,rec):
		p.game.sound.ui("tab")
	return true

func look(p,rec: Dictionary,motion: Vector2) -> bool:
	if not p.game.ride_first_person or not rec.boarded: return false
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
	if held and not rearm and not rear:
		offered=true
		clear_hint(chapter)
	rear=held and not rearm
	if not rear: glance=Vector2.ZERO
	if interrupted or rear: return
	if not offered and rec.time>=.6 and chapter.modal_key.is_empty(): hint(chapter,rec)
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
		if rec.seat:
			# At the inside of a bend the sweep limit (.309 m) brings
			# the pillion's eye back over the rider's shoulder. Clear the
			# helmet vertically instead of clipping out through a wall.
			if not rear: point.y+=.079*(smoothstep(.058,.21,lean*rec.side) if bob else 1.)
		else:
			if bob: point.z-=.037*smoothstep(0.,6.,absf(rec.v.motion.speed))
			if rear:
				point.x+=rec.side*.293; point.y+=.16
				# With two aboard, take the check just behind the grab rail.
				# It cannot turn into a close-up of the passenger mid-turn.
				if rec.v.seats[1]!=0: point.z=.938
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
		if rec.v.car and rec.seat<2:
			point.z-=.110*smoothstep(.39,1.16,-gaze.y)
		elif not rec.v.motor:
			point.z-=.091*smoothstep(.36,1.2,-gaze.y)
	if not rec.v.car:
		point.x=clampf(point.x,-.309,.309)
	return point

func engage(p,v):
	for panel in panes:
		panel.prior=panel.pane.get_surface_override_material(0)
		panel.pane.set_surface_override_material(0,panel.inside)
	# Include the eye skin in the same cabin bounce as the original
	# sleeves. Never light the walking view or alter a shared material.
	if is_instance_valid(v.reflection) and not (v.reflection.light_cull_mask&2):
		hand_light=v.reflection; hand_light.light_cull_mask|=2
	body=p.get_node_or_null("RidingSkin")
	if not body:
		body=Body.new(); body.name="RidingSkin"; body.hide()
		p.add_child(body)
	active=true

# The local skin shares its rig across mounts. The render callback can
# precede the equipment modifier, especially when a snapshot seats us in
# one step. Keep the boom until this seat has actually driven that rig.
func posed(seat: int,rig: int):
	posed_seat=seat; posed_rig=rig

func pose_ready(p,rec: Dictionary) -> bool:
	var e=p.equipment
	if not is_instance_valid(e) or not is_instance_valid(e.rig): return true
	var rig=e.rig.get_instance_id()
	if posed_seat==rec.seat and posed_rig==rig and rec.bones.get("rig")==rig: return true
	if not e.modification_processed.is_connected(posed):
		e.modification_processed.connect(posed.bind(rec.seat,rig),CONNECT_ONE_SHOT)
	return false

func present(p,rec: Dictionary,fraction: float,pose: Transform3D):
	drawn=pose
	if rec.v.car and rec.seat!=fitted_seat:
		# A parked passenger can move to the wheel without dismounting.
		# The authority keeps the same record but changes its seat and hip.
		fit_car(rec)
		rearm=Input.is_action_pressed(REAR)
	if not rec.boarded: posed_seat=-1
	if not rec.boarded or not pose_ready(p,rec) or not p.game.ride_first_person:
		if active: release(p)
		return
	var now=rec.time+fraction/Engine.physics_ticks_per_second
	var dt=clampf(now-previous_time,0.,.1)
	previous_time=now
	var m=rec.v.motion
	if not active or absf(height-pose.origin.y)>.4:
		height=pose.origin.y
		bank=0. if rec.v.car else m.bank
		load_pitch=0. if rec.v.car else m.pitch
		dt=0.
	if not active: engage(p,rec.v)
	# Frame the grips below the road. A long bonnet or the upper rim of
	# a low windscreen must not occupy the centre at narrow walking FOVs.
	if controls>0.:
		var pitch=atan(.61*tan(deg_to_rad(p.game.walking_fov)*.5))-controls
		rest=clampf(pitch,-max_drop,-.052 if rec.v.car else -.162)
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
	elif rear:
		# The pitched body can carry a roof-mounted rear lens beyond the
		# upright collision envelope when reversing up a kerb.
		var over=(origin-pose.origin).dot(level.z)-tail.z
		if over>0.: origin-=level.z*over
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
	if rear or not p.camera.current: body.hide()
	else: body.follow(p.equipment)

# A front phone lens looks at the actual resident, not at the offset
# used to see around another person's helmet or along the aisle.
func portrait(p,rec: Dictionary) -> Transform3D:
	var focus=eye
	if rec.v.car:
		focus.x=rec.hip.x; focus.z=rec.hip.z-.067
	elif rec.v.motor: focus.x=0.
	focus.y-=.069
	var base=drawn
	if not rec.v.car: base=rec.v.model.global_transform.orthonormalized()
	var target=base*focus
	var turn=gaze.x if active else rec.orbit
	var tilt=gaze.y if active else rec.pitch+.268
	var reach=.422 if rec.seat else .87
	if rec.v.car:
		reach=.302 if rec.v.code=="frackenforcer" or rec.seat>1 else .354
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
	for panel in panes:
		if is_instance_valid(panel.pane) and panel.pane.get_surface_override_material(0)==panel.inside:
			panel.pane.set_surface_override_material(0,panel.prior)
	if is_instance_valid(body): body.hide()
	if is_instance_valid(hand_light): hand_light.light_cull_mask&=~2
	hand_light=null

func close(p,_rec: Dictionary):
	if is_instance_valid(p.equipment) and p.equipment.modification_processed.is_connected(posed):
		p.equipment.modification_processed.disconnect(posed)
	if active: release(p)
	clear_hint(p.game.campaign)
	p.shoulder.reset(); p.study.reset()
