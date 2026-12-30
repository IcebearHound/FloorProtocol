extends Node3D
## Only the four uniformed campaign roles wear the lost shift's coats.
## A borrower keeps the actual teammate rig. Nothing here drives AI or hits.
const Uniform=preload("res://scripts/campaign/night_uniform.gd")
const Strike=preload("res://scripts/execution_timeline.gd")
const Style=preload("res://scripts/style_motion.gd")
const LEG=.45
const ANKLE=.108
var kind=""
var appearance=""
var hips: Node3D
var chest: Node3D
var head: Node3D
var eye: Node3D
var aperture=0.
var badge: Node3D
var limbs=[]
var phase=0.
var landings=0
var serial=-1
var lean=0.
var moving=0.
var lunge=0.
var stagger=0.
var inspect=0.
var run=0.
var previous=Vector3.ZERO
var last=-1.
var normal_width=1.
var poised=0.
var arm_length=1.
var walk_take=Style.take("walk")
var run_take=Style.take("run")
var still_take=Style.take("idle")
var step_at=0.
var still_at=0.

# The stitched coats have mesh joints rather than a Skeleton3D. Sample
# the same bank using their distance clock. The negative-X boot sounds
# at phase zero; in the capture the right foot plants at 3/4.
func sample_clock(now: float):
	step_at=fposmod(phase+.75,1.)
	still_at=fposmod(now/6.4,1.)

func captured(channel: String) -> Vector3:
	var walk=Style.sample(walk_take[channel],step_at)
	var fast=Style.sample(run_take[channel],step_at)
	var rest=Style.sample(still_take[channel],still_at) if still_take.has(channel) else Vector3.ZERO
	return rest.lerp(walk.lerp(fast,run),moving)

var animated_bones: int:
	get: return 3+6*limbs.size()+int(eye!=null)

func part(parent: Node3D,cut: String,offset=Vector3.ZERO) -> MeshInstance3D:
	var item=MeshInstance3D.new()
	item.mesh=Uniform.pattern(kind)[cut]
	item.name=cut
	parent.add_child(item)
	item.position=offset
	return item

func fit(m: Dictionary):
	kind=m.kind
	serial=m.get("serial",-1)
	appearance=m.key
	name="Porter_"+str(m.home)
	if kind=="brute": normal_width=1.32
	elif kind=="listener": normal_width=.86
	elif kind=="stalker": arm_length=1.19
	hips=part(self,"Hem")
	chest=part(hips,"Jacket")
	head=part(chest,"Hood",Vector3(0,.625,.065))
	badge=part(chest,"Badge",Vector3(.114,.446,.216))
	if kind=="watcher": eye=part(head,"Optic",Vector3(0,.107,.153))
	for side in [-1,1]:
		var upper=part(chest,"Upper",Vector3(side*.239,.458,-.022))
		var lower=part(upper,"Cuff",Vector3.DOWN*.315)
		var hand=part(lower,"Glove",Vector3.DOWN*.351)
		var thigh=part(hips,"Trouser",Vector3(side*.109,0,0))
		var skirt=part(thigh,"Tail")
		skirt.scale.x=side
		var shin=part(thigh,"Shin",Vector3.DOWN*LEG)
		var boot=part(shin,"Boot",Vector3.DOWN*LEG)
		upper.scale.y=arm_length
		if side==1: hand.scale.x=-1.
		limbs.append({"side":side,"upper":upper,"lower":lower,"hand":hand,"thigh":thigh,"shin":shin,"boot":boot})
	scale=Vector3(normal_width,1.058 if kind=="stalker" else 1.,1.17 if kind=="brute" else 1.)
	position=m.pos
	rotation.y=m.yaw
	previous=m.pos

func pose(m: Dictionary,now: float,windup: float,still:=false) -> bool:
	var dt=clampf(now-last,0.,.12)
	var jump=last<0. or now<last or now-last>.35 or previous.distance_squared_to(position)>2.25
	if not jump and dt<=0.: return false
	var travel=0. if jump else previous.distance_to(position)
	previous=position; last=now
	# Each stride follows metres travelled, not a wall-clock animation.
	var rush=m.mode=="charge"
	var fast=m.mode=="run" or rush
	var walking=not still and (fast or m.mode in ["walk","inspect"])
	var stride=1.88 if rush else 1.34 if fast else .98
	var landing=walking and floori(phase*2.)<floori((phase+travel/stride)*2.)
	if walking: phase=fposmod(phase+travel/stride,1.)
	if landing: landings+=1
	var blend=1. if jump else 1.-exp(-dt*19.)
	moving=lerpf(moving,1. if walking and travel>.0001 else 0.,blend)
	run=lerpf(run,1. if fast else 0.,blend)
	var wind=clampf(1.-(m.until-now)/windup,0.,1.) if m.mode=="windup" else 0.
	var committed=smoothstep(0.,.69,wind)
	lean=lerpf(lean,1. if rush else committed,blend)
	var hit=0.
	if m.mode=="attack":
		var elapsed=.42-(m.until-now)
		hit=smoothstep(0.,Strike.HIT_DELAY,elapsed)*(1.-smoothstep(Strike.HIT_DELAY,.42,elapsed))
	lunge=lerpf(lunge,hit,1. if hit>lunge or jump else blend)
	# A server hit immediately changes attack to recovery. Hold the
	# follow-through long enough for a hit to read, even on a remote peer.
	if jump: poised=0.
	if m.mode=="attack": poised=now
	if m.mode=="recover" and poised>0. and now-poised<.19:
		lunge=maxf(lunge,1.-smoothstep(.06,.19,now-poised))
	var shock=0.
	if m.mode in ["recover","stun"]: shock=smoothstep(0.,.65,m.until-now)
	stagger=lerpf(stagger,shock,blend)
	inspect=lerpf(inspect,1. if m.mode=="inspect" else 0.,blend)
	var breath=now*2.54+m.home*1.97
	sample_clock(now+m.home*.37)
	var shift=captured("root")
	var torso=captured("hips")+captured("spine")
	var sway=clampf(shift.x*24.,-1.,1.)
	var braced=lean if kind=="brute" else 0.
	var flinch=stagger*(1.-lunge)
	var tension=maxf(braced,lunge)
	var height=.95+shift.y*.84-.143*braced-.07*stagger-.08*inspect
	hips.position=Vector3(shift.x,height,shift.z+.068*tension-.08*stagger)
	# Different tells: lowered shoulders, a cocked ear, a swivelling lens.
	var bow=.11+torso.x+.45*braced+.34*lunge+.36*inspect-.35*flinch
	var tilt=torso.z
	if kind=="listener": tilt+=.17-.18*run
	chest.rotation=Vector3(bow,torso.y+.29*lean*(1.-braced),tilt)
	head.position.y=.614+.011*sin(breath)+(.076 if kind=="listener" else 0.)-.056*braced
	var look=.32*sin(breath*.7)*(1.-run) if not m.target else 0.
	var roll=.15*sin(breath*.4) if kind=="watcher" else 0.
	if kind=="listener": roll=.41+.183*sin(breath)*.6
	elif kind=="stalker": roll=-.27+.23*smoothstep(.88,.99,cos(breath))
	head.rotation=Vector3(-bow*.74+.24*stagger,look-.17*lean*(1.-braced),roll+.26*stagger)+captured("neck")+captured("head")
	badge.rotation=Vector3(-bow-.16-.23*absf(sway),.24*sin(breath),.14+.38*sway+.19*stagger)
	if eye:
		var fixed=m.target!=0 and m.mode in ["run","windup","attack"]
		aperture=lerpf(aperture,1. if fixed else 0.,blend)
		eye.rotation=Vector3(.11*sin(breath)*(1.-aperture),look*.61,1.9*aperture+.14*sin(breath))
		eye.position.z=.147+.051*aperture+.016*lean+.003*sin(breath)
		eye.scale=Vector3.ONE*(.72+.28*aperture)
	for arm in limbs:
		var side=arm.side
		leg_pose(arm,stride)
		var prefix="right_" if side<0 else "left_"
		var swing=captured(prefix+"arm")
		var raise_arm=swing.x-.22*run
		var elbow=-.22+captured(prefix+"forearm").x*.62
		var wide=.13+side*swing.z*.6
		if kind=="brute":
			raise_arm+=.79*braced
			elbow-=.65*braced
			wide+=.31*braced
		else:
			raise_arm+=.98*lean*(1.-lunge)-1.88*lunge
			elbow-=.76*lean
			wide+=.64*lean*(1.-lunge)
		if kind=="listener" and side<0 and m.mode not in ["attack","windup"]:
			raise_arm-=.015*(1.-run)
			elbow-=2.49*(1.-run)
		if kind=="watcher": wide+=.18*run
		arm.upper.rotation=Vector3(raise_arm-bow*.42-.77*inspect-.39*flinch,side*.071,side*(wide+.43*stagger))
		arm.lower.rotation=Vector3(elbow-.22*inspect,0,-side*(.12+.12*lean))
		arm.hand.rotation=Vector3(.18,side*.41,-side*.16)+captured(prefix+"hand")
	return landing

func leg_pose(leg,stride: float):
	var prefix="right_" if leg.side<0 else "left_"
	var path=captured(prefix+"step")
	var forward=path.z*stride/lerpf(walk_take.stride,run_take.stride,run)+leg.side*.058*(1.-moving)-hips.position.z
	var drop=hips.position.y-ANKLE-path.y
	var reach=sqrt(maxf(0.,4.*LEG*LEG-drop*drop))
	forward=clampf(forward,-reach,reach)
	var knee=acos(clampf(Vector2(forward,drop).length()/(LEG*2.),0.,1.))
	var hip=-atan2(forward,drop)-knee
	leg.thigh.rotation.x=hip
	leg.shin.rotation.x=knee*2.
	leg.boot.rotation.x=-hip-2.*knee+captured(prefix+"foot").x
