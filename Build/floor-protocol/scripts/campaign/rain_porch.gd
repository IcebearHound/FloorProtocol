extends "res://scripts/campaign/rain_keeper.gd"
## The caller can account for both of his hands. The answering knocks
## belong to the house. Nothing in this scene can satisfy a ticket check.
var far_step=Vector3.ZERO
var near_step=Vector3.ZERO
var moved=false
var elapsed=0.
var inside=0.
var facing=0.

func place(c,cam: Camera3D):
	set_meta("optical_only",true)
	dress(false)
	for part in draw_parts:
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.set_meta("optical_only",true)
	# Q may have run in input before the next host pulse sets the live
	# camera outside the leaf. Use the same measured eye as that pulse,
	# not the temporary transform inside the locked door.
	var frame=c.five_day.visitors.peek.lens_transform()
	far_step=stand(c,frame,[10.24,11.2,9.7,9.],[.87,.94,.765])
	near_step=stand(c,frame,[4.84,5.2,5.65,6.15],[.574,.645,.73])
	if far_step==Vector3.ZERO:
		hide()
		return
	global_position=far_step
	# The first time we see the coat it's crossing the street in profile.
	var towards=cam.global_position-global_position
	facing=atan2(towards.x,towards.z)+1.47
	global_rotation=Vector3(0,facing,0)

func stand(c,frame: Transform3D,distances: Array,offsets: Array) -> Vector3:
	var eye=frame.origin
	var space=get_world_3d().direct_space_state
	var ahead=-frame.basis.z; ahead.y=0.; ahead=ahead.normalized()
	var right=ahead.cross(Vector3.UP)
	# Stay clear of the porch columns, flower bed and bin. Probe real
	# pavement; never put the umbrella on a parked vehicle or in the hedge.
	for offset in offsets:
		for distance in distances:
			var pos=eye+(ahead+right*offset)*distance
			var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(pos-Vector3.UP*.65,pos-Vector3.UP*3.,9))
			if hit.is_empty() or hit.normal.y<.95 or eye.y-hit.position.y<1.71: continue
			var base=hit.position+Vector3.UP*.013
			if c.game.clear_line(eye,base+Vector3.UP*1.56) and c.game.clear_line(eye,base+Vector3.UP*.34) and c.game.clear_line(base+Vector3.UP*.09,base+Vector3.UP*2.53):
				return base
	return Vector3.ZERO

func off_glass(cam: Camera3D,at: Vector3) -> bool:
	# Include the outermost rib, not just the head. This also works at
	# ultrawide aspect ratios where the screen extends well past the rim.
	var screen=cam.get_viewport().get_visible_rect().size
	for h in [.05,1.37,2.35]:
		var point=at+Vector3.UP*h-cam.global_basis.x*.81
		var uv=cam.unproject_position(point)/screen
		if ((uv-Vector2(.5,.445))*Vector2(screen.aspect(),1.)).length()<.507: return false
	return true

func observe(c,lens,home: Node3D,asked: bool,verified: bool,dt: float):
	var cam: Camera3D=lens.camera
	elapsed+=dt
	var then=inside
	if asked: inside+=dt
	if then<.37 and inside>=.37: c.game.sound.spatial("step_water_3",home.to_global(Vector3(.13,3.56,2.56)),-17.)
	if then<1.03 and inside>=1.03: c.game.sound.spatial("step_water_0",home.to_global(Vector3(-.92,3.56,4.26)),-13.)
	if far_step==Vector3.ZERO: return
	if not moved and asked and lens.zoom and near_step!=Vector3.ZERO and off_glass(cam,far_step) and off_glass(cam,near_step):
		global_position=near_step
		moved=true
		c.game.sound.spatial("rain_tap",near_step+Vector3.UP*1.07,-14.)
	var to=cam.global_position-global_position
	var target=atan2(to.x,to.z)
	if moved or verified:
		facing=lerp_angle(facing,target,1.-exp(-4.8*dt))
	global_rotation=Vector3(0,facing,0)
	animate(elapsed,"waiting",.04)
