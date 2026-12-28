extends RefCounted
## From the far jamb to the handle. The fourth visitor is the woman held
## at the small gate: leave her offer and the returning voice alone.
const CELLS=preload("res://scripts/campaign/compound_gates.gd").CELLS
const GROUP=[0,3,2]
const TRAINS={
	# leaf, first post from hinge, left/right contact height, time, sound
	0:[1,6,1.359,1.424,.62,preload("res://assets/after_hours/post_tap.wav")],
	3:[1,9,1.41,1.348,1.11,preload("res://assets/after_hours/post_knuckle.wav")],
	2:[0,6,1.316,1.361,2.39,preload("res://assets/after_hours/post_shiver.wav")],
}
var players={}
var arms={}
var elapsed=-1.
var struck=0

# Use the actual moving metalwork. A damaged leaf rests slightly out of
# square after it hits the stop; that angle also affects the approach.
const SETTLED=.018
static func iron(row,which: int,rest:=false) -> Transform3D:
	var k=TRAINS[which]
	var leaf=row.leaves[k[0]]
	var step=float(leaf.span)/CELLS
	var x=float(leaf.anchor)+float(leaf.sign)*step*(k[1]+.5)
	var pose=leaf.node.global_transform
	# Only the arms follow a blow. Chasing the 2 cm vibration with
	# move_direct would turn the whole body around for a single frame.
	if rest:
		pose.basis=leaf.node.get_parent().global_basis*Basis(Vector3.UP,SETTLED*float(leaf.sign))
	return pose*Transform3D(Basis.IDENTITY,Vector3(x,0,0))

func approach(g,body,index: int,delta: float):
	var row=g.c.compound_gates.gates[g.KEY]
	var frame=iron(row,index,true)
	var at=frame*Vector3(0,.128,.551)
	var yaw=body.rotation.y
	if not body.near(at,.016):
		body.travel_speed=1.82
		body.move_direct(at,delta,.012)
		body.avatar.locomotion="walk" if body.moving else "idle"
		if body.moving and not body.near(at,.19): return
	if body.near(at,.016): body.moving=false
	if not body.moving:
		body.velocity=Vector3.ZERO
		body.avatar.locomotion="idle"
	body.rotation.y=lerp_angle(yaw,atan2(-frame.basis.z.x,-frame.basis.z.z),1.-exp(-delta*16.))

func clear():
	for joint in arms.values():
		if is_instance_valid(joint): joint.queue_free()
	for voice in players.values():
		if is_instance_valid(voice): voice.queue_free()
	arms.clear(); players.clear(); elapsed=-1.; struck=0

func sync(g,delta: float):
	var f=g.c.public.five_day
	var s=f.world.get("camp",{})
	if f.event!="D3-05" or not s.get("locked",false) or not g.c.compound_gates.gates.has(g.KEY):
		if not arms.is_empty() or not players.is_empty(): clear()
		return
	var row=g.c.compound_gates.gates[g.KEY]
	var clock=float(f.event_seconds)
	var time=clock-float(s.rap_at) if s.has("rap_at") else -10.
	var owner=g.c.game.local_player
	for index in GROUP:
		var key="camp_pursuer_"+str(index)
		var body=g.w.actors.get(key)
		if not is_instance_valid(body) or f.world.actors.get(key,{}).get("phase","")!="blocked": continue
		var frame=iron(row,index)
		var where=frame.affine_inverse()*body.global_position
		var k=TRAINS[index]
		if where.z>.77 or where.z<.32 or absf(where.x)>.16: continue
		if not is_instance_valid(arms.get(index)):
			var hands=preload("res://scripts/campaign/gate_palms.gd").new()
			hands.install(body.avatar,index)
			arms[index]=hands
		var joint=arms[index]
		joint.age=clock
		joint.strength=clampf(joint.strength+delta*3.6,0.,1.)
		joint.influence=smoothstep(0.,1.,joint.strength)
		var half=float(row.leaves[k[0]].span)/(2.*CELLS)
		joint.goals={"left":frame*Vector3(-half,k[2],.122),"right":frame*Vector3(half,k[3],.122)}
		if is_instance_valid(owner):
			var look=body.to_local(owner.global_position)
			var angle=clampf(atan2(look.x,maxf(.35,look.z)),-.64,.64)
			joint.bearing=lerpf(joint.bearing,angle,1.-exp(-delta*4.))
		joint.elapsed=time-k[4]
		# Joining a game or loading a completed scene never replays it.
		if elapsed<k[4] and time>=k[4] and joint.elapsed<.16 and not players.has(index):
			var sound=g.fittings.sound(g.props,Vector3.ZERO,k[5],-5.)
			players[index]=sound
			sound.global_position=joint.goals[joint.side_hit]
			sound.play()
			struck+=1
	elapsed=time

static func shake(f: Dictionary,s: Dictionary) -> float:
	if f.event!="D3-05" or not s.has("rap_at"): return 0.
	var now=float(f.event_seconds)-float(s.rap_at)
	var force=0.
	for i in GROUP:
		var t=now-TRAINS[i][4]
		if t>=0. and t<.44:
			force=sin(t*66.)*exp(-t*8.6)*(.012 if i==2 else .004)
	return force
