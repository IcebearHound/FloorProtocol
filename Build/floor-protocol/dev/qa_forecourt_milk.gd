extends "./qa_delivery_cabs.gd"
## Daylight close-ups only. Sample the local performance clock with the
## scene paused as in the yard survey. No story state or crate is moved.
const Load=preload("res://scripts/campaign/forecourt_supply.gd")
const TAKES={
	"unload":[1.19,false],
	"milk-lift":[2.16,false],
	"milk-count":[3.41,false],
	"milk-turn":[3.84,true],
	"milk-call":[4.64,true],
	"milk-return":[7.99,false]
}
var worker
var trolley: TriangleMesh
var posed=[]
var sight: Transform3D
var planted={}

func inspect_apron():
	inspect_wheels()
	worker=c.five_day.fuel.stage.life.milk
	trolley=TriangleMesh.new()
	trolley.create_from_faces(worker.cart.mesh.get_faces())
	check(not worker.actor.has_node("FreshMilk") and worker.cart.get_node("ShoeContact").is_visible_in_tree(),
		"one trolley load and the worker's sole contacts")
	for i in 2:
		var cap=Load.near_cap(i)
		var face=cap+Vector3(.006,0,.003)
		var hit=trolley.intersect_segment(face+Vector3.UP*.1,face-Vector3.UP*.06)
		check(not hit.is_empty() and hit.position.distance_to(face)<.0005,"actual near-row lid "+str(i))
	worker.rig.skeleton_updated.connect(record_skin)

# Snapshot while the modifier is still applied. Ordinary process reads
# return the idle clip, not the skin seen by the player.
func record_skin():
	var source=worker.actor.detailed_face
	if not is_instance_valid(source) or worker.actor.animation_sleeping: return
	var inverse=worker.cart.global_transform.affine_inverse()
	var rig=worker.rig
	var local=inverse*rig.global_transform
	sight=local*rig.get_bone_global_pose(worker.body.head)
	sight.basis=sight.basis.orthonormalized()*worker.rest[worker.body.head].inverse()
	posed.clear()
	for bind in source.skin.get_bind_count():
		var bone=source.skin.get_bind_bone(bind)
		if bone<0: bone=rig.find_bone(source.skin.get_bind_name(bind))
		posed.append(local*rig.get_bone_global_pose(bone)*source.skin.get_bind_pose(bind))

func measure(label: String):
	check(not posed.is_empty(),label+" visible 08 skin after modifiers")
	if posed.is_empty(): return
	var arrays=worker.actor.detailed_face.mesh.surface_get_arrays(0)
	var vertices=arrays[Mesh.ARRAY_VERTEX]
	var bones=arrays[Mesh.ARRAY_BONES]
	var weights=arrays[Mesh.ARRAY_WEIGHTS]
	var stride=int(bones.size()/vertices.size())
	var feet=[Vector3.INF,Vector3.INF]
	var soles=[-1,-1]
	var shift=[INF,INF]
	var rail=[INF,INF]
	var cap=Load.near_cap(1 if label in ["milk-count","milk-turn"] else 0)
	var pad=Vector3.INF
	var low=INF
	for i in vertices.size():
		var point=Vector3.ZERO
		var total=0.
		for j in stride:
			var k=i*stride+j
			if weights[k]<=0.: continue
			point+=(posed[bones[k]]*vertices[i])*weights[k]
			total+=weights[k]
		if total<=0.: continue
		point/=total
		var side=int(point.x>0.)
		if point.y<feet[side].y:
			feet[side]=point
			soles[side]=i
		# The minimum changes from one tread vertex to the next as he
		# transfers weight. Measure slip on the same vertex throughout.
		if planted.has(side) and i==planted[side].index:
			shift[side]=point.distance_to(planted[side].at)
		if absf(point.x)<.246:
			var gap=(point-Load.PUSH_RAIL).slide(Vector3.RIGHT).length()-Load.RAIL_RADIUS
			rail[side]=minf(rail[side],gap)
		if point.z<.37 and absf(point.x)<.284: low=minf(low,point.y-cap.y)
		if (point-cap).slide(Vector3.UP).length()<Load.CAP_RADIUS*.94 and point.y<pad.y: pad=point
	for side in 2:
		var toe=feet[side]
		var foot=worker.cart.to_global(toe)
		var hit=game.local_player.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.12,foot-Vector3.UP*.15,1,excluded))
		if not planted.has(side):
			planted[side]={"at":toe,"index":soles[side]}
			shift[side]=0.
		check(not hit.is_empty() and absf(foot.y-hit.position.y)<.002 and shift[side]<.003,
			label+" planted skinned sole on surveyed slab "+str(side))
	check(rail[0]>-.001 and rail[1]>-.001 and rail[1]<.004 and low>-.001,label+" support hand bears on rail, load stays clear")
	var aim=(Sheet.BAY-Sheet.BOTTLES if label=="milk-call" else cap)-sight.origin
	var alignment=sight.basis.z.dot(aim.normalized())
	if label in ["unload","milk-count","milk-return"]:
		check(absf(pad.y-cap.y)<.003 and pad.distance_to(cap)<.02 and alignment>.98,
			label+" fingertip on the counted lid with gaze down")
	elif label=="milk-call":
		check(rail[0]<.004 and alignment>.99,label+" two hands braced and looking at 03")
	else:
		check(low>.05 and rail[0]>.025,label+" hand clears the load and rail in transit")
	print("MILK_TOUCH ",label," soles_mm=",Vector2(feet[0].y,feet[1].y)*1000.," slip_mm=",Vector2(shift[0],shift[1])*1000.,
		" rail_mm=",Vector2(rail[0],rail[1])*1000.,
		" lid_mm=",(pad.y-cap.y)*1000. if pad.is_finite() else "clear"," aim=",alignment)

func photograph(at: Vector3,toward: Vector3,label: String):
	if label=="family-grade":
		at.y=.42
		await super.photograph(at,toward,label)
		return
	var take=TAKES[label]
	posed.clear()
	worker.present(take[0],take[1])
	if label=="milk-return": at.y=.33
	await super.photograph(at,toward,label)
	measure(label)

func views() -> Array:
	return [
		["unload",Vector3(-125.36,0,34.82),Vector3(-122.95,.788,32.92)],
		["milk-lift",Vector3(-124.11,0,34.14),Vector3(-123.06,1.06,33.91)],
		["milk-count",Vector3(-123.88,0,33.48),Vector3(-123.015,.946,33.932)],
		["milk-turn",Vector3(-121.42,0,33.42),Vector3(-122.92,1.12,34.04)],
		["milk-call",Vector3(-121.42,0,33.42),Vector3(-122.92,1.12,34.04)],
		["milk-return",Vector3(-124.39,0,34.76),Vector3(-122.94,.5,34.19)],
		["family-grade",Vector3(-114.31,0,33.32),Vector3(-117.12,.49,35.18)]
	]
