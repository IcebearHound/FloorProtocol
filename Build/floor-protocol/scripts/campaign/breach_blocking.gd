extends RefCounted
## Blocking is expressed in authored house space. Both spectator views and
## the physical resident consume this same spline, including on the network.
const Beat=preload("res://scripts/campaign/breach_rhythm.gd")
const STEPS=[-5.51,-5.06,-4.61,-4.14,-3.72,-3.37,-3.02,-2.69,-2.37,-2.05,-1.73,-1.39,-1.02,-.62,-.29]
const TIMES=[Beat.SNAP,-5.18,-4.83,-4.13,-3.55,-3.165,-2.67,-2.18,-1.815,-1.518,-1.065,-.76,-.5,-.22,0.]
const BEND=9 # clear of the stair banister on the bathroom side
var front: Vector3
var jamb: Vector3
var bath: Vector3
var points: Array[Vector3]=[]
var open_start=false

func survey(c):
	var start=c.Layout.home_point(c,"RetreatRoute/Point0")
	var corner=c.Layout.home_point(c,"RetreatRoute/Point1")
	var hall=c.Layout.home_point(c,"RetreatRoute/Point2")
	var pivot=c.door_pivot("home_door")
	var local=pivot.to_local(c.targets.home_door.global_position)
	var frame=pivot.global_transform*Transform3D(Basis(Vector3.UP,-pivot.rotation.y),Vector3.ZERO)
	front=frame*local; front.y=start.y
	jamb=front+(front-pivot.global_position)*.92; jamb.y=start.y
	bath=c.door_pivot("bath_door").global_position+Vector3.RIGHT*.45; bath.y=start.y
	var stop=bath+Vector3(0.,0.,.57)
	# The old retreat markers straddle the stairwell, not a single aisle.
	# Carry the heel beyond the swinging front door, pass the foyer closet,
	# then thread the gap between the telephone stand and the dining chair.
	var last=c.Layout.home_point(c,"RetreatRoute/Point3")
	points=[
		front+Vector3.BACK*.43, start+Vector3.FORWARD*.061,
		corner+Vector3(-1.113,0,-.021), corner+Vector3(.342,0,-.11),
		corner+Vector3(1.697,0,-.239), corner+Vector3(2.171,0,-.939),
		hall+Vector3(2.19,0,1.024), hall+Vector3(2.017,0,-.354),
		hall+Vector3(1.805,0,-1.326), last+Vector3(1.882,0,.034),
		last+Vector3(.849,0,-.026), last+Vector3(.275,0,-.056),
		last+Vector3(.026,0,-.106), stop+Vector3.BACK*.015, stop
	]

static func pulse(t: float,knock: float) -> float:
	var age=t-knock
	return smoothstep(-.265,-.015,age)*(1.-smoothstep(.035,.34,age))

func approach(t: float) -> Vector3:
	if t<Beat.SNAP:
		var z=.776
		if open_start:
			z=lerpf(2.62,.43,smoothstep(-Beat.FILM,Beat.SNAP,t))
		else:
			z+=.87*(1.-smoothstep(-Beat.FILM,-7.65,t))
			for beat in Beat.KNOCKS: z-=.346*pulse(t,beat)
		return front+Vector3(0.,-.09,z)
	if t>=0.: return points.back()
	for i in TIMES.size()-1:
		if t>TIMES[i+1]: continue
		var u=inverse_lerp(TIMES[i],TIMES[i+1],t)
		var a=points[maxi(0,i-1)]
		var b=points[i]
		var d=points[i+1]
		var e=points[mini(points.size()-1,i+2)]
		if i==0: b+=Vector3.DOWN*.09
		if i==TIMES.size()-2: u=1.-pow(1.-u,2.)
		return b.cubic_interpolate(d,a,e,u)
	return points.back()

func travel(s: Dictionary,t: float) -> Vector3:
	if t<0.: return approach(t)
	var foot=points.back()
	if s.phase=="quiet":
		var retreat=smoothstep(.28,2.07,t-s.changed)
		return foot.lerp(points[BEND],retreat)
	if s.phase=="lost":
		return foot+Vector3.FORWARD*1.2*smoothstep(.08,.75,t-s.changed)
	var windup=0.
	for at in Beat.STRIKES:
		if s.phase=="last" and at>s.changed: break
		windup+=.24*smoothstep(at-.55,at-.24,t)*(1.-smoothstep(at-.24,at,t))
		windup-=.12*pulse(t,at)
	if s.phase=="last": windup-=.14*pulse(t,s.changed+1.16)
	return foot+Vector3.BACK*windup

func apply(body,s: Dictionary,t: float):
	var pos=travel(s,t)
	var yaw=PI
	var walking=t>Beat.SNAP+.05 and t<-.28
	if t<Beat.SNAP: walking=(s.opened and t<Beat.SNAP-.08) or t< -7.73
	if t>=Beat.SNAP and t<-.25:
		var heading=approach(t+.18)-approach(t-.04)
		if heading.length_squared()>.0001:
			yaw=lerp_angle(atan2(heading.x,heading.z),PI,smoothstep(-.75,-.27,t))
	elif s.phase=="quiet":
		yaw-=1.45*smoothstep(.1,.81,t-s.changed)
		walking=t-s.changed>.36 and t-s.changed<2.03
	elif s.phase=="lost": walking=t-s.changed>.08
	body.global_position=pos
	body.rotation.y=yaw
	body.velocity=Vector3.ZERO; body.hopping=false; body.moving=walking
	body.avatar.locomotion="run" if s.phase=="lost" or (walking and t> -4.14 and t< -1.17) else "walk" if walking else "idle"

func hinge(s: Dictionary,t: float) -> float:
	if s.opened: return s.angle
	if t<Beat.SNAP: return signf(s.angle)*.041*Beat.impact(s,t)
	var age=t-Beat.SNAP
	# Fast release, hard stop, two increasingly small rebounds.
	var snap=1.-pow(1.-clampf(age/.222,0.,1.),2.35)
	var bounce=maxf(0.,age-.222)
	return s.angle*(snap-.125*absf(sin(17.*bounce))*exp(-5.9*bounce))

func inner(s: Dictionary,t: float) -> float:
	if s.phase=="lost": return 1.52*smoothstep(.0,.245,t-s.changed)
	if s.phase=="film": return 0.
	var split=.014*(1.-s.integrity*.01)
	if s.phase=="quiet": split*=1.-smoothstep(.0,.54,t-s.changed)
	var flex=.055
	if s.phase=="brace":
		var planted=0
		for grip in s.held.values():
			if Beat.effort(grip,t)>.08: planted+=1
		flex-=.036*planted/maxi(1,s.held.size())
	return split+flex*Beat.impact(s,t)

func shot(eye: Camera3D,t: float):
	var aim: Vector3
	var location: Vector3
	var fov=55.
	var roll=0.
	var pos=approach(t)
	var shock=0.
	if not open_start:
		for at in Beat.KNOCKS: shock+=Beat.kick(t-at)*(1. if at==Beat.SNAP else .47)
	if t< -7.15:
		# Interior: a short rack along the latch before the first blow.
		var u=smoothstep(-Beat.FILM,-7.15,t)
		location=front+Vector3(.15-u*.14,1.22-.064*u,-.94+u*.23)
		aim=jamb+Vector3(.075,1.09+.045*u,.015)
		fov=47.-3.*u; roll=-.033
	elif t< -6.03:
		# Cut outside on the inhale. The second blow lands in profile.
		var u=smoothstep(-7.15,-6.03,t)
		location=front+Vector3(-1.34+.23*u,1.14+.25*u,.38)
		aim=pos+Vector3(-.018,1.39+.11*u,-.13)
		fov=50.; roll=.024-.045*u
	elif t< -4.65:
		# Against the foyer wall, in front of the closet. Pan with the
		# shoulder as it slips past the inward-opening door.
		var u=smoothstep(Beat.SNAP,-4.65,t)
		location=front+Vector3(-.48-.05*u,1.21-.18*u,-1.60-.19*u)
		aim=front.lerp(pos,.29+.71*u)+Vector3(0.,1.24+.08*u,0.)
		fov=57.+6.*u
	elif t< -3.32:
		# Tile level. The turn at the end of the sofa motivates the cut.
		var u=inverse_lerp(-4.65,-3.32,t)
		location=points[4]+Vector3(-.05+.70*u,.18+.16*u,-.36-.53*u)
		aim=pos+Vector3(0.,.35+.33*u,-.05)
		fov=53.; roll=-.034
	elif t< -.94:
		# Retreat along the living room aisle, swinging around the post
		# before the face reaches the landing. Never back through the wall.
		var u=inverse_lerp(-3.32,-.94,t)
		var turn=smoothstep(-2.28,-1.51,t)
		var lead=pos+Vector3(.085-.14*u,0.,-1.48+.43*u)
		var track=pos+Vector3(-1.09,0.,-.18)
		location=lead.lerp(track,turn)
		location.y=pos.y+1.32+.124*u
		location.z=clampf(location.z,bath.z+.34,points[7].z+.98)
		aim=pos+Vector3(.028,1.48+.044*u,0.)
		fov=49.-5.*u; roll=.027*u
	else:
		# Stay on the hall side of the bathroom. Finish with fingers,
		# spindle and profile sharing the frame; never cut to a broken WC.
		var u=smoothstep(-.94,-.04,t)
		location=bath+Vector3(1.40-.12*u,1.04+.10*u,.48-.15*u)
		aim=bath+Vector3(.055,1.30-.088*u,.49-.18*u)
		fov=59.-4.*u; roll=-.048+.046*u
	var jolt=shock*.036
	location+=Vector3(.72*jolt,jolt,-jolt*.7)
	eye.global_position=location
	eye.look_at(aim,Vector3.UP)
	eye.rotate_object_local(Vector3.FORWARD,roll+shock*.042+.002*sin(t*6.))
	eye.fov=fov+shock*2.1
