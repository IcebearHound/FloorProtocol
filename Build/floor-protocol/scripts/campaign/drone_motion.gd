extends RefCounted
## Manual flight only. Velocity is in world space: turning the camera can't
## instantly turn the mass of the aircraft or its parcel.
const ACCEL=58.
const BRAKE=84.
const MIN_IMPACT=2.
const CONTACT_COOLDOWN=.75

static func thrust(velocity: Vector3,wanted: Vector3,dt: float,loaded: bool) -> Vector3:
	if velocity==wanted: return wanted
	var speed=velocity.length()
	var rate: float
	if wanted==Vector3.ZERO:
		# Bleed off speed into a position hold. Catch a descent sooner than
		# a horizontal run, but let a fast pass carry past stick release.
		rate=minf(BRAKE,46.+1.6*speed+14.*absf(velocity.y)/speed)
		rate*=lerpf(.46,1.,smoothstep(0.,2.,speed))
	else:
		# Build thrust as the rotors tip in. A deliberate reversal applies
		# more braking than a turn, without snapping off sideways drift.
		var distance=velocity.distance_to(wanted)
		var alignment=velocity.dot(wanted)/maxf(.0001,speed*wanted.length())
		var opposition=(1.-clampf(alignment,-1.,1.))*.5
		rate=lerpf(ACCEL*.57,lerpf(ACCEL,BRAKE,opposition),smoothstep(0.,5.,speed))
		rate*=lerpf(.32,1.,smoothstep(0.,3.4,distance))
		# Only sideways corrections get the wider high-speed arc. Keep
		# forward acceleration, braking and vertical manoeuvres independent.
		var cross=absf(velocity.x*wanted.z-velocity.z*wanted.x)
		if cross>.0001:
			var lateral=minf(1.,cross/maxf(.0001,speed*distance))
			var grip=lerpf(1.28,.72,smoothstep(3.1,22.,speed))
			rate*=lerpf(1.,grip,lateral)
	var step=dt/(1.06 if loaded else 1.)
	var next=velocity.move_toward(wanted,rate*step)
	# Altitude hold has its own authority. A large sideways command must
	# not keep the aircraft sinking while it tries to reach lateral speed.
	if wanted.y==0. and velocity.y!=0.:
		next.y=move_toward(velocity.y,0.,maxf(32.*step,absf(next.y-velocity.y)))
	return next

# Only a real impact allocates a recovery. The impulse enters the ordinary
# swept velocity once; nothing here writes a position or bypasses a wall.
class Impact:
	var elapsed=0.
	var normal: Vector3
	var duration: float
	var peak: float
	var offset=0.

	func _init(hit: Vector3,heading: float,top: float):
		var strength=clampf(hit.length()/top,0.,1.)
		normal=hit.normalized()
		duration=lerpf(.20,.40,strength)
		var side=hit.dot(Vector3.RIGHT.rotated(Vector3.UP,heading))
		peak=lerpf(.012,.07,strength)*(-1. if side>0. else 1.)

	func advance(row: Dictionary,dt: float) -> float:
		var middle=(elapsed+.5*dt)/duration
		elapsed+=dt
		var t=minf(1.,elapsed/duration)
		# A single deflection with a soft return. Undo just our own offset,
		# not the pilot's turn, including across the +/- pi seam.
		var next=peak*6.75*t*(1.-t)*(1.-t)
		row.yaw=wrapf(row.yaw+next-offset,-PI,PI)
		offset=next
		return lerpf(.14,1.,smoothstep(.06,.88,middle))

	func settle(row: Dictionary):
		row.yaw=wrapf(row.yaw-offset,-PI,PI)

	func steer(wanted: Vector3) -> Vector3:
		# Ease back into the blocked direction. There is no input lock on
		# backing out of a corner or following the wall.
		var inward=minf(0.,wanted.dot(normal))
		return wanted-normal*inward*(1.-smoothstep(.45,1.,elapsed/duration))
