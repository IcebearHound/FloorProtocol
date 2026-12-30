extends RefCounted
## A single distant presence and a single close pass. The latter belongs to
## the first return walk, not to the person who comes back to help a friend.
const Rite=preload("res://scripts/campaign/seventh_rite.gd")
const FACE=preload("res://shaders/seventh_witness.gdshader")
const PRINTS={
	2:preload("res://assets/seventh_rites/betrothed.png"),
	3:preload("res://assets/seventh_rites/bereaved.png"),
	4:preload("res://assets/seventh_rites/master.png")}
var idol: MeshInstance3D
var guest: MeshInstance3D
var clock=-1.
var caller=Vector3.ZERO
var turn=0.
var unseen=0.
var stride=0.
var warning=false
var glanced=false
var submerged=0.

func fit(world):
	var ribs=QuadMesh.new()
	ribs.size=Vector2.ONE
	ribs.subdivide_width=48; ribs.subdivide_depth=52
	idol=world.piece("TheSeventh",ribs,world.paint(FACE))
	guest=world.piece("OneMore",ribs,world.paint(FACE))
	for mask in [idol,guest]:
		mask.material_override.set_shader_parameter("face",PRINTS[world.night])
		mask.extra_cull_margin=.45
		mask.hide()

func pose(n: MeshInstance3D,at: Vector3,size: float,tilt: Vector3):
	n.position=at
	n.rotation=tilt
	n.scale=Vector3.ONE*size
	n.show()

func animate(n: MeshInstance3D,at: Vector3,t: float,focus: float,hinge: float,heat: float,power: float):
	var paint=n.material_override
	var target=n.basis.inverse()*(at+Vector3.UP*1.61-n.position)
	paint.set_shader_parameter("glance",Vector2(target.x,-target.y).limit_length(1.))
	paint.set_shader_parameter("seconds",t)
	paint.set_shader_parameter("scrutiny",focus)
	paint.set_shader_parameter("hinge",hinge)
	paint.set_shader_parameter("approach",heat)
	paint.set_shader_parameter("lamp_energy",power)

func wedding(world,stage,at: Vector3,look: Vector3):
	var t=stage.time
	var dip=world.bow
	var gift=stage.beat==Rite.RELEASED
	var near=1.-smoothstep(3.,13.,at.z)
	var pull=.55*near+.45*dip
	var depth=-34.+12.2*pull
	var size=29.-6.37*pull
	var height=10.3-4.77*dip-34.*world.pall
	var chair=world.sedan
	chair.position=Vector3(.8*sin(.39*t),height,depth)
	chair.rotation=Vector3(.16*dip,.022*at.x,.028*sin(t*.91))
	chair.scale=Vector3.ONE*(size/5.)
	# She changes ends only once the red has left the room, or while the
	# player is looking the other way. The small guest stays on the dais.
	if gift and (world.pall>.85 or look.z>.0): glanced=true
	if glanced:
		var run=world.return_run
		var away=smoothstep(.48,.84,run)
		var pos=Vector3(-.6*at.x,7.8-4.12*run+18.*away,Rite.GATE+14.6-9.4*run)
		pose(idol,pos,20.-5.*run,Vector3(.14,PI,.031*sin(t)))
		animate(idol,at,t,0.,run,.51+.48*run,.99)
	else:
		pose(idol,chair.position,size,chair.rotation+Vector3.RIGHT*.13*dip)
		animate(idol,at,t,0.,dip,.58+.42*pull,1.19)

func funeral(world,stage,at: Vector3,look: Vector3,dt: float):
	var t=stage.time
	var lifted=stage.beat>=Rite.ANSWER
	var placed=stage.beat==Rite.RELEASED
	if not lifted:
		# A whole face hangs from the sky. From halfway across the bridge
		# it goes head first beneath the river and does not bob back out.
		submerged=maxf(submerged,1.-smoothstep(-2.71,4.17,at.z))
		if submerged<1.:
			var head=Vector3(.87*sin(.7*t),11.6-24.*submerged,-27.8)
			pose(idol,head,21.,Vector3(-.11,0.,PI+.12*sin(.46*t)))
			animate(idol,at,t,world.opening,.12,.37+.44*world.opening,.97)
			return
		# A hand on cold rice brings the face up at the wrong end. The
		# warm bowl and its steam remain physically in front of the face.
		var fright=smoothstep(.0,.19,stage.procession.gust)*smoothstep(.02,.31,1.8-stage.procession.gust)
		var rising=Vector3(-signf(stage.pair.position.x)*1.6,-9.4+14.5*fright,-18.5)
		pose(idol,rising,14.,Vector3(-.09,.0,.14*sin(t*1.67)))
		animate(idol,at,t,fright,fright,.92,1.06)
		return
	# The boatman crosses the water only while outside the cone of sight.
	# The ripples and the paper bearers keep moving when the face stops.
	var drop=smoothstep(.18,1.49,stage.since) if not placed else 1.
	if not placed and not world.watched:
		if look.z<.37 and drop>.62:
			unseen+=dt
			if unseen>.24 and stride<1.:
				if not warning:
					warning=true
					stage.cue("step_wet",at+Vector3(-1.4,.12,2.13),-12.)
				stride=minf(1.,stride+dt*.89)
		else: unseen=0.
	var stamp=smoothstep(.0,.28,stage.since) if placed else 0.
	var near=stride
	var pos=Vector3(-2.4+near*3.7,lerpf(-13.,7.45-2.1*near,drop),Rite.GATE+16.7-8.9*near)
	pos+=Vector3(2.,-3.4,-2.1)*stamp
	pose(idol,pos,19.-6.8*near,Vector3(.06,PI,.16*near-.38*stamp))
	animate(idol,at,t,drop,near+.36*stamp,.5+.44*near,.89+.17*stamp)

func theatre(world,stage,at: Vector3):
	var t=stage.time
	var torn=stage.beat==Rite.RELEASED
	# A full-size audience sees a mask hanging in the fly loft. When the
	# last red tie gives, gravity reverses and the mask hits the opening.
	var fall=smoothstep(.0,.48,stage.since) if torn else 0.
	var draw=smoothstep(.7,2.43,stage.since) if torn else 0.
	var shudder=sin(16.2*stage.since)*exp(-2.7*stage.since) if torn else 0.
	var pos=Vector3(.41*at.x,12.82-4.1*world.bow,-28.3+3.27*world.bow)
	pos=pos.lerp(Vector3(.61*at.x,1.62+.89*shudder,-14.53+.72*shudder-17.18*draw),fall)
	var tilt=Vector3(-.31*(1.-fall),-.049*at.x,.18*cos(.91*t)*(1.-fall)+.067*shudder)
	pose(idol,pos,lerpf(21.,7.38,fall)+2.18*draw,tilt)
	animate(idol,at,t,.42*world.bow+fall,fall,.51+.47*fall,1.14)

func crossing(world,stage,at: Vector3,look: Vector3,dt: float):
	# A short visit at a fixed point on the bridge. It cannot pursue a
	# retreat, block the reticle at the tray, or repeat on backtracking.
	if world.watched or not world.departing: return
	if clock<0.:
		if at.z>Rite.TRAY.z-4.21:
			world.watched=true
			return
		if at.z<.55 or look.z<.6 or absf(look.y)>.62: return
		clock=0.
		caller=at+Vector3(0.,1.65,3.74)
		turn=-1. if look.x<0. else 1.
		caller.x=clampf(at.x+look.x*1.21,-1.22,1.22)
		stage.cue({2:"lung_draw",3:"lung_throat",4:"strike_guywire"}[world.night],caller,-11.)
	clock+=dt
	var left=caller.z-at.z
	if left<1.24 or clock>1.47:
		guest.hide()
		world.watched=true
		return
	var arrive=smoothstep(.0,.21,clock)
	var away=maxf(smoothstep(.49,1.39,clock),1.-smoothstep(1.24,2.36,left))
	var pos=caller
	var tilt=Vector3(0.,PI,0.)
	match world.night:
		2:
			# Only the veil is red now. The empty space under it hangs at
			# the resident's own eye level before the canopy snatches it up.
			pos.y+=6.2*(1.-arrive)+9.*away
			tilt.z=turn*(.11+.86*away)
		3:
			pos.x+=turn*(4.3*(1.-arrive)+5.4*away+.87)
			pos.y+=.14-1.94*away
			tilt.z=-turn*(.43-.38*smoothstep(.24,.34,clock))
		4:
			pos.y+=5.2*(1.-arrive)+5.*away
			tilt.z=PI+turn*(.11+PI*away)
	# Withdraw before the lens reaches the bowed surface, even at a sprint.
	var size=minf(3.77,1.29*left)
	pose(guest,pos,size,tilt)
	animate(guest,at,stage.time,arrive,.91,1.,1.19-.64*away)

func perform(world,stage,at: Vector3,look: Vector3,dt: float):
	match world.night:
		2: wedding(world,stage,at,look)
		3: funeral(world,stage,at,look,dt)
		4: theatre(world,stage,at)
	crossing(world,stage,at,look,dt)
