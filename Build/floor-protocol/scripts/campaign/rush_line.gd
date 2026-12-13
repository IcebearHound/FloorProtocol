extends RefCounted
## The attacker commits to a straight line when its shoulders drop. Test
## against that same line for both the host hit and the local side-step.
const WIDTH=.79
const REACH=1.04
const DURATION=.23
const STRIDE=4.85
var side=0
var motion=Vector2.ZERO
var until=-1.
var next=-1.

static func alignment(m: Dictionary,pos: Vector3) -> Vector2:
	var relative=pos-m.pos
	var normal=Vector3(-m.heading.z,0,m.heading.x)
	return Vector2(relative.dot(normal),relative.dot(m.heading))

static func exposed(at: Vector2) -> bool:
	return absf(at.x)<WIDTH and at.y>=-.12

static func touches(m: Dictionary,pos: Vector3) -> bool:
	var at=alignment(m,pos)
	return exposed(at) and at.y<REACH

func choices(p,m: Dictionary) -> Array:
	if p.game.state.elapsed<next or p.stamina<5. or not p.has_floor_support() or p.sprint_exhausted or p.inventory.busy(p) or not p.can_pivot(): return []
	if p.game.state.case_carrier==p.peer_id or p.turn_phase<1.: return []
	var right=Vector3.RIGHT.rotated(Vector3.UP,p.yaw)
	var options=[]
	for signum in [-1,1]:
		var stride=right*signum*(STRIDE*DURATION)
		if absf(alignment(m,p.position+stride).x)<WIDTH+.03: continue
		# If a wall is close, only offer the side with enough room. Ordinary
		# movement and the actual swept collision still decide the result.
		if p.test_move(p.global_transform,stride*.85): continue
		options.append(signum)
	return options

func start(p,direction: int):
	side=direction
	until=p.game.state.elapsed+DURATION
	next=p.game.state.elapsed+2.5
	var offset=Vector3.RIGHT.rotated(Vector3.UP,p.yaw)*side
	motion=Vector2(offset.x,offset.z)*STRIDE
	p.game.sound.effect("cloth",-19)

func active(p) -> bool:
	return p.game.state.get("elapsed",0.)<until and p.can_pivot() and not p.inventory.busy(p)

func lean(p) -> float:
	return -.035*side*sin(PI*clampf((until-p.game.state.elapsed)/DURATION,0.,1.))
