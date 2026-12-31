extends RefCounted
## Ground queries are shared by the footfall, the shadow and the pursuer.
## All parameters here are global metres. Only saved points use map space.
const HEELS=[0,2,1,3,2,0,3,1]

static func splash(index: int) -> String:
	return "step_water_%d"%HEELS[index%HEELS.size()]

static func floor_hit(c,guess: Vector3,top=.54,bottom=.67) -> Dictionary:
	var ray=PhysicsRayQueryParameters3D.create(guess+Vector3.UP*top,guess-Vector3.UP*bottom,9)
	var hit=c.game.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit if not hit.is_empty() and hit.normal.y>.86 else {}

static func floor_at(c,guess: Vector3,top=.54,bottom=.67) -> Vector3:
	return floor_hit(c,guess,top,bottom).get("position",Vector3.INF)

static func road(c,guess: Vector3) -> Vector3:
	var pos=floor_at(c,guess)
	if not pos.is_finite() or not c.residential_space.clear_position(c,pos+Vector3.UP*.012): return Vector3.INF
	if not c.game.clear_line(pos+Vector3.UP*.09,pos+Vector3.UP*5.6): return Vector3.INF
	return pos

# A returning guest has a restored street position before the map loads.
# Don't use that pose to trigger an encounter or count a witness.
static func arrived(c,p) -> bool:
	return p==c.game.local_player or c.ready_peers.has(p.peer_id)

static func forward(p) -> Vector3:
	return -Basis.from_euler(Vector3(p.pitch,p.yaw,0.)).z

static func watching(c,p,pos: Vector3,alignment: float) -> bool:
	var eye=p.global_position+Vector3.UP*(1.04 if p.crouching else 1.64)
	return forward(p).dot(eye.direction_to(pos))>alignment and c.game.clear_line(eye,pos)

static func flat(d: Vector3) -> Vector3: return Vector3(d.x,0,d.z)

static func save(pos: Vector3) -> Array: return [pos.x,pos.y,pos.z]
static func read(point: Array) -> Vector3: return Vector3(point[0],point[1],point[2])

static func through_gate(c,feet: Vector3,entry: Vector3) -> bool:
	if feet.distance_squared_to(entry)<12.*12.: return true
	# Test the inside half-plane of every gate, including the rotated west
	# and east pair. Heading to a different open entrance is a real way out.
	var gates=c.compound_gates.gates
	if gates.size()!=4: return false
	for gate in gates.values():
		var post: Node3D=gate.node
		var sign_in=signf(post.to_local(entry).z)
		if post.to_local(feet).z*sign_in<.6: return false
	return true
