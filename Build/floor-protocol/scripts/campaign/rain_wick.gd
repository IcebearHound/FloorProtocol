extends Node3D
## The light, not the person, calls it forward. The beam can be swept past
## it, lowered or switched off. It spends one more step on its old heading
## and will never redirect that step through a hedge or a closing gate.
const Guest=preload("res://scripts/campaign/rain_wrapped.gd")
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const TAUT=preload("res://assets/audio/field/rain_taut.wav")
const LOOSE=preload("res://assets/audio/field/rain_loose.wav")
const STOP=3.58
var c
var guest: Guest
var origin=Vector3.ZERO
var bearing=Vector3.ZERO
var normal=Vector3.UP
var speed=0.
var beam=0.
var glare=0.
var run_at=1.43
var dark=0.
var lost=0.
var age=0.
var drawn=false
var racing=false
var slack=false
var hold=-1.
var leaving=-1.
var last_sound=0.
var footfalls=0
var travelled=0.

func route(start: Vector3,eye: Vector3,heading: Vector3,span: float) -> Vector3:
	var foot=start
	var lift=Vector3.UP*.025
	for i in 7:
		var next=start+heading*span*(i+1.)/7.
		next.y=foot.y
		var hit=Ground.floor_hit(c,next,.21,.26)
		if hit.is_empty() or not c.residential_space.valid_motion(c,foot+lift,hit.position+lift): return Vector3.INF
		foot=hit.position
		normal=hit.normal
	if not c.game.clear_line(eye,foot+Vector3.UP*1.65) or not c.game.clear_line(eye,foot+Vector3.UP*.32): return Vector3.INF
	if not c.game.clear_line(foot+lift,foot+Vector3.UP*4.6): return Vector3.INF
	return foot

func offer(chapter,p,_card: String,rng: RandomNumberGenerator,inside: bool) -> bool:
	if inside or p.inventory.amount("flashlight",p)<1: return false
	c=chapter
	var front=Ground.flat(-p.camera.global_basis.z)
	if front.length()<.75: return false
	var span=rng.randf_range(12.9,16.44)
	var yaw=rng.randf_range(.134,.216)*(-1. if rng.randf()<.5 else 1.)
	for angle in [yaw,-yaw,.0]:
		var heading=front.normalized().rotated(Vector3.UP,angle)
		origin=route(p.global_position,p.camera.global_position,heading,span)
		if origin.is_finite():
			bearing=-heading
			break
	if not origin.is_finite(): return false
	# Never materialise right on another player in a shared lane.
	for other in c.game.players.values():
		if is_instance_valid(other) and other.global_position.distance_squared_to(origin)<25.: return false
	run_at=rng.randf_range(1.29,1.71)
	name="PulledByTheLight"
	guest=Guest.new()
	add_child(guest)
	guest.global_position=origin
	guest.global_rotation=Vector3(0,atan2(bearing.x,bearing.z)+signf(yaw)*.81,0)
	if not guest.dress(): return false
	guest.hide()
	return true

func move_on_street(dt: float,gap: float) -> bool:
	if speed<.001: return true
	var distance=minf(speed*dt,maxf(0.,gap-STOP))
	if distance<=.001: return false
	var at=guest.global_position
	var next=Ground.floor_hit(c,at+bearing*distance,.186,.217)
	if next.is_empty(): return false
	var lift=Vector3.UP*.025
	if not c.residential_space.valid_motion(c,at+lift,next.position+lift): return false
	# Apply the same camera exclusion to teammates crossing the path.
	for other in c.game.players.values():
		if is_instance_valid(other) and other.global_position.distance_squared_to(next.position)<2.78*2.78: return false
	guest.global_position=next.position
	normal=next.normal
	travelled+=distance
	return true

func advance(p,dt: float) -> bool:
	var prior=age
	age+=dt
	if prior<.18 and age>=.18: c.game.sound.spatial("step_scrape",origin,-11.)
	var toward=Ground.flat(p.global_position-guest.global_position)
	var gap=toward.length()
	if gap<2.52 or gap>25. or absf(guest.global_position.y-p.global_position.y)>1.35: return true
	if age<.29: return false
	var chest=guest.global_position+Vector3.UP*1.39
	var seen=c.game.clear_line(p.camera.global_position,chest)
	var lit=seen and Guest.lit(c,p,chest)
	beam=move_toward(beam,float(lit),dt*6.3)
	dark=0. if lit else dark+dt
	lost=0. if seen and -p.camera.global_basis.z.dot(p.camera.global_position.direction_to(chest))>.42 else lost+dt
	if age>1.34 and leaving<0.:
		glare=clampf(glare+(dt if lit else -dt*1.74),0.,run_at+.58)
		if glare>.16 and not drawn:
			drawn=true
			Guest.friction(guest,Vector3.UP*1.36,TAUT,6.,-8.,1.48/run_at)
		if glare>run_at-.38 and not racing:
			racing=true
			c.game.sound.spatial("enemy_wick_draw",chest,-10.,guest)
		if hold<0.:
			if lit:
				bearing=toward.normalized()
				guest.global_rotation.y=lerp_angle(guest.global_rotation.y,atan2(bearing.x,bearing.z),1.-exp(-5.2*dt))
			var target=0.
			if lit and drawn:
				target=lerpf(.84,5.19,smoothstep(run_at-.04,run_at+.39,glare))
			speed=move_toward(speed,target,dt*(14. if lit else 17.))
			if gap<=STOP+.04 or not move_on_street(dt,gap):
				speed=0.; hold=age
				c.game.sound.spatial(Ground.splash(footfalls),guest.global_position,-10.)
				footfalls+=1
		if racing and not slack and speed<.12 and travelled>1.:
			slack=true
			Guest.friction(guest,Vector3.UP*.86,LOOSE,4.6,-12.,.94)
		var cooling=drawn and dark>2.31 or hold>=0. and age-hold>1.51
		if cooling or lost>1.72 or age>11.86:
			leaving=age
			c.game.sound.spatial(Ground.splash(footfalls),guest.global_position,-16.)
	if leaving>=0.: speed=move_toward(speed,0.,dt*17.)
	var fade=1.-smoothstep(.29,1.48,age)
	if leaving>=0.: fade=smoothstep(.0,1.64,age-leaving)
	# Even with the torch off, a player can sprint up to the place where
	# it stopped. Let the water break up before the camera reaches it.
	fade=maxf(fade,1.-smoothstep(2.66,STOP,gap))
	guest.rainfall(guest,Vector3.UP*.13,1.-fade,5.2,-20.5)
	guest.show()
	if guest.animate(dt,age,speed,beam,normal,fade) and age-last_sound>.138 and hold<0. and leaving<0.:
		last_sound=age
		var heel=guest.to_global(guest.heels[guest.wet_step])
		var cue="step_heavy" if speed>2.5 and footfalls%2 else Ground.splash(footfalls)
		c.game.sound.spatial(cue,heel,-10. if racing else -13.)
		footfalls+=1
	return leaving>=0. and age-leaving>1.66
