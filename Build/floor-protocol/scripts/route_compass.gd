extends RefCounted
const Levels=preload("res://scripts/campaign/safe07_levels.gd")
## Keep the destination solve independent of steering. A new A* path and
## 81 candidate sight lines are expensive; a leg of the existing path is
## cheap. Never aim at the far wall through a closed, operable shutter.
const Air=preload("res://scripts/campaign/safe07_airlock.gd")
const REPLAN=1.0
const DRIFT=1.02
const RANGE=6.25
# First full-width row on the storey landing (atrium/egress.py).
# The rail ends at v=6.48. Keep extra turning room for diagonal
# approaches and the swinging door without changing the .5 m cells.
const TURN_ROW=7.
const TURN_OUT=.2
const DOOR_ROW=7.5
# The widest open leaf ends at v=8.1; leave room for the capsule.
const DOOR_CLEAR=7.8
var steps=PackedVector3Array()
var remaining=PackedFloat32Array()
var start=0
# Ground path for the current needle, from its last body-width sweep.
var walk=PackedVector3Array()
var turning=false
var gates=[]
var threshold=""
var passage=""
var focus=Vector3.ZERO
var anchor=Vector3.INF
var next=0.
var query=PhysicsShapeQueryParameters3D.new()

func _init():
	var capsule=CapsuleShape3D.new()
	# Same width as the player, leaving the bottom clear of door sills.
	capsule.radius=.274; capsule.height=1.43
	query.shape=capsule
	query.collision_mask=9

func clear():
	steps.clear()
	remaining.clear()
	gates.clear()
	start=0
	walk.clear()
	turning=false
	threshold=""
	passage=""
	anchor=Vector3.INF
	next=0.

static func turn_bay(at: Vector3) -> Dictionary:
	var well=Levels.flight(at)
	if well.is_empty() or Levels.number(at)<=well.first: return {}
	var uv=Levels.local(well,at)
	if snappedf(uv.y,.5)!=TURN_ROW or absf(uv.x)>1.: return {}
	return well

func build(game,path:Array[Vector2i],target: Vector3):
	focus=target
	steps.resize(path.size())
	for i in path.size():
		var step=Levels.point(path[i])
		var well=turn_bay(step)
		if not well.is_empty(): step.z+=well.sign*TURN_OUT
		steps[i]=step
	remaining.resize(path.size())
	if not path.is_empty():
		remaining[-1]=steps[-1].distance_to(Levels.seated(target))
		for i in range(path.size()-2,-1,-1):
			remaining[i]=remaining[i+1]+steps[i].distance_to(steps[i+1])
	# A path may run alongside a door without passing through it. Only
	# count a change of side within the two jambs, in the original rail
	# space, not the moving leaf's current transform.
	for portal in game.world.layout.portals:
		var key=portal.key
		var door=game.world.doors[key]
		if door.locked: continue
		var normal=Vector3(portal.normal.x,0.,portal.normal.y)
		var center=portal.pos+normal*.08
		var half=door.opening_width*.5
		for i in range(1,steps.size()):
			if steps[i].distance_squared_to(center)>(half+.75)*(half+.75): continue
			var a=steps[i-1]-center
			var b=steps[i]-center
			var u=a.dot(normal)
			var v=b.dot(normal)
			if u*v>0 or absf(u-v)<.01: continue
			if absf(a.lerp(b,u/(u-v)).cross(normal).y)>half: continue
			var leads=portal.negative if u>0. else portal.positive
			var nameplate=Air.LABEL.get(key,leads.title)
			gates.append({"index":i,"key":key,"name":nameplate})
			break
	gates.sort_custom(func(a,b): return a.index<b.index)

func stair() -> String:
	for i in range(start,mini(start+22,steps.size())):
		var step=Levels.flight(steps[i])
		if not step.is_empty() and step.tag<5:
			var end=steps[mini(i+23,steps.size()-1)]
			var sign_hint="下行" if end.y<steps[start].y-.65 else "上行" if end.y>steps[start].y+.65 else ""
			return Levels.LETTERS[step.tag]+" 梯"+sign_hint
	return ""

func landing_turn(here: Vector3) -> Vector3:
	# The nearest grid cell may already be on the apron while the body
	# is still beside the rail. A sweep ignores an overlapping start.
	var well=Levels.flight(here)
	if well.is_empty() or Levels.number(here)<=well.first: return Vector3.INF
	var at=Levels.local(well,here)
	if at.y<Levels.EDGE-.5: return Vector3.INF
	var level=Levels.datum(Levels.number(here))
	for i in range(start+1,mini(start+7,steps.size())):
		var ahead=Levels.local(well,steps[i])
		if absf(ahead.x)>2.: break
		# Finish the run in its own lane before turning towards the door
		# or the opposite flight. Stay outside both rail ends.
		if at.y<TURN_ROW+.1 and ahead.y>=TURN_ROW:
			var lane=at.x if absf(at.x)<.5 else signf(at.x)*clampf(absf(at.x),1.,2.)
			return Levels.corner(well,lane,level,TURN_ROW+TURN_OUT)
		# The door swings into the well. Cross the leaf tips on axis,
		# then move across the apron before entering the next run.
		if ahead.y>=8. and ahead.y>at.y and absf(ahead.x)<.5:
			if at.y<DOOR_CLEAR and absf(at.x)>.35: return Levels.corner(well,0.,level,DOOR_ROW)
			break
		if at.y>=TURN_ROW and ahead.y<TURN_ROW:
			if at.y>DOOR_CLEAR:
				# Hold the current doorway axis, including the offset A entrance.
				return Levels.corner(well,at.x,level,DOOR_ROW)
			if absf(at.x)<.75 or at.x*ahead.x<0.:
				return Levels.corner(well,signf(ahead.x),level,TURN_ROW+TURN_OUT)
			break
	return Vector3.INF

func walkable(space,from: Vector3,to: Vector3) -> bool:
	var feet=Levels.seated(from)
	query.transform=Transform3D(Basis.IDENTITY,feet+Vector3.UP*.915)
	query.motion=to-feet
	var result=space.cast_motion(query)
	return result.size()==2 and result[0]>=.999

func due(now: float,destination: Vector3,p) -> bool:
	if now<next or steps.is_empty(): return false
	next=now+.064
	var here=p.position
	if focus.distance_squared_to(destination)>.04: return true
	return here.distance_squared_to(anchor)>=.0064 or not gates.is_empty()

func steer(guide,p,now: float) -> bool:
	var game=guide.game
	var here=p.position
	anchor=here
	next=now+.064
	threshold=""
	passage=""
	turning=false
	walk.clear()
	var distance=INF
	for i in range(start,mini(steps.size(),start+17)):
		var sq=here.distance_squared_to(steps[i])
		if sq<distance: start=i; distance=sq
	if distance>DRIFT*DRIFT: return false
	var bend=landing_turn(here)
	if bend.is_finite():
		turning=true
		walk=PackedVector3Array([here,bend])
		guide.waypoint=bend+Vector3.UP*1.25
		guide.routed=true
		return true
	var space=game.get_world_3d().direct_space_state
	var end=mini(steps.size()-1,start+13)
	var stop=steps.size()
	for gate in gates:
		var door=game.world.doors[gate.key]
		if gate.index<start or (door.opened and door.amount>=.70): continue
		# Stop the painted preview here even when the shutter is beyond
		# steering range. The full route remains available to the floor plan.
		stop=gate.index
		if gate.index>end: break
		var panel: Vector3=game.world.targets[gate.key].position
		var point=door.root.global_position
		var reach=here.distance_to(point)
		# Stop short of the slab when testing a lane. Crossing it is the
		# player's choice; an open action must not aim through a corner.
		if reach<=RANGE and (reach<=.85 or walkable(space,p.position,point.move_toward(here,.76))) and guide.can_aim(p.position,gate.key):
			threshold=gate.key
			passage=gate.name
			walk=PackedVector3Array([here,Levels.seated(point).move_toward(here,.76)])
			guide.waypoint=panel
			guide.routed=true
			return true
		end=mini(end,gate.index)
		break
	# Pick the most distant *body-width* leg. A single ray clips desks
	# and corners, especially on a diagonal run through a one-leaf door.
	for i in range(end,start,-1):
		var cell=steps[i]
		if here.distance_squared_to(cell)>RANGE*RANGE: continue
		if i!=start+1 and not walkable(space,p.position,cell): continue
		# Skip exactly the same cells as the needle. Never paint a new
		# diagonal shortcut across a landing rail or the end of a desk.
		walk=PackedVector3Array([here])
		walk.append_array(steps.slice(i,maxi(i+1,stop)))
		guide.waypoint=cell+Vector3.UP*1.25
		guide.routed=true
		return true
	return false
