extends RefCounted
const Levels=preload("res://scripts/campaign/safe07_levels.gd")
## Keep the destination solve independent of steering. A new A* path and
## 81 candidate sight lines are expensive; a leg of the existing path is
## cheap. Never aim at the far wall through a closed, operable shutter.
const Signs=preload("res://scripts/ward_routes.gd")
const REPLAN=1.0
const DRIFT=1.02
const RANGE=6.25
var steps=PackedVector2Array()
var start=0
var gates=[]
var threshold=""
var passage=""
var focus=Vector3.ZERO
var anchor=Vector2.INF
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
	gates.clear()
	start=0
	threshold=""
	passage=""
	anchor=Vector2.INF
	next=0.

func build(game,path:Array[Vector2i],target: Vector3):
	focus=target
	steps.resize(path.size())
	for i in path.size(): steps[i]=Vector2(path[i])*.5
	# A path may run alongside a door without passing through it. Only
	# count a change of side within the two jambs, in the original rail
	# space, not the moving leaf's current transform.
	for portal in game.world.layout.portals:
		var key=portal.key
		var door=game.world.doors[key]
		if door.locked: continue
		var center=Vector2(portal.pos.x,portal.pos.z)+portal.normal*.24
		var half=door.opening_width*.5
		for i in range(1,steps.size()):
			if steps[i].distance_squared_to(center)>(half+.75)*(half+.75): continue
			var a=steps[i-1]-center
			var b=steps[i]-center
			var u=a.dot(portal.normal)
			var v=b.dot(portal.normal)
			if u*v>0 or absf(u-v)<.01: continue
			if absf(a.lerp(b,u/(u-v)).cross(portal.normal))>half: continue
			var leads=portal.zone if u>0. else Signs.ONWARD.get(key.trim_prefix("door_"),"")
			var nameplate=preload("res://scripts/campaign/safe07_airlock.gd").LABEL.get(key,Signs.PLATES.get(leads,["通道"])[0])
			gates.append({"index":i,"key":key,"name":nameplate})
			break
	gates.sort_custom(func(a,b): return a.index<b.index)

func stair() -> String:
	for i in range(start,mini(start+22,steps.size())):
		var step=Levels.flight(steps[i])
		if not step.is_empty() and step.upper<3: return Levels.LETTERS[step.tag]+" 梯"
	return ""

func walkable(space,from: Vector3,to: Vector2) -> bool:
	var feet=Levels.seated(from)
	query.transform=Transform3D(Basis.IDENTITY,feet+Vector3.UP*.915)
	query.motion=Levels.ground(to.x,to.y)-feet
	var result=space.cast_motion(query)
	return result.size()==2 and result[0]>=.999

func due(now: float,destination: Vector3,p) -> bool:
	if now<next or steps.is_empty(): return false
	next=now+.064
	var here=Vector2(p.position.x,p.position.z)
	if focus.distance_squared_to(destination)>.04: return true
	return here.distance_squared_to(anchor)>=.0064 or not gates.is_empty()

func steer(guide,p,now: float) -> bool:
	var game=guide.game
	var here=Vector2(p.position.x,p.position.z)
	anchor=here
	next=now+.064
	threshold=""
	passage=""
	var distance=INF
	for i in range(start,mini(steps.size(),start+17)):
		var sq=here.distance_squared_to(steps[i])
		if sq<distance: start=i; distance=sq
	if distance>DRIFT*DRIFT: return false
	var space=game.get_world_3d().direct_space_state
	var end=mini(steps.size()-1,start+13)
	for gate in gates:
		if gate.index>end: break
		var door=game.world.doors[gate.key]
		if gate.index<start or (door.opened and door.amount>=.70): continue
		var panel: Vector3=game.world.targets[gate.key].position
		var point=Vector2(panel.x,panel.z)
		var reach=here.distance_to(point)
		# Stop short of the slab when testing a lane. Crossing it is the
		# player's choice; an open action must not aim through a corner.
		if reach<=RANGE and (reach<=.85 or walkable(space,p.position,point.move_toward(here,.76))) and guide.can_aim(p.position,gate.key):
			threshold=gate.key
			passage=gate.name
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
		guide.waypoint=Levels.ground(cell.x,cell.y)+Vector3.UP*1.25
		guide.routed=true
		return true
	return false
