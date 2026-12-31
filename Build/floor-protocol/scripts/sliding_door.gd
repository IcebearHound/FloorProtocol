extends RefCounted
## All leaf and contact transforms share one hinge datum. For the concertina
## pairs the outer joint is pinned to the jamb and the inner joint rides the
## track; both panels travel the same arc, in opposite senses.
const Sheet=preload("res://scripts/campaign/section_sheet.gd")
const Air=preload("res://scripts/campaign/safe07_airlock.gd")
const SEALED={
	"door_holding":"收容门由复核台控制。请使用门外的身份复核面板。",
	"door_b1_25":"留置室内部通道，已落锁。",
	"door_survey":"封板没有外侧把手。",
	"door_b3_32":"风道已封闭，旁边的检修窗还能看见里面。",
	"door_b4_07":"签收后，由回程廊一侧解锁。",
	"door_b4_16":"底联未处理，出口闭锁。"
}

static func register(world,root: Node3D) -> Dictionary:
	var key=String(root.name)
	var area=root.get_node("Interaction")
	var action=String(root.get_meta("mechanism"))
	var width=float(root.get_meta("clear_width"))
	var norm=root.global_basis.z
	var normal=Vector2(roundf(norm.x),roundf(norm.z))
	var leaves=[]
	for leaf in root.get_children():
		if not leaf is StaticBody3D: continue
		leaf.set_meta("closed_position",leaf.position)
		leaf.set_meta("slide_offset",Vector3.RIGHT*leaf.get_meta("slide"))
		leaves.append(leaf)
	var item={
		"key":key,"root":root,"slab":leaves[0],"leaves":leaves,"opened":false,"amount":0.0,
		"mechanism":action,"normal":normal,"angle":atan2(-normal.y,normal.x),
		"reversed":false,"want_reverse":false,
		"locked":SEALED.has(key),"ai_next":0.,"opening_width":width,"moving":false,
		"duration":.62 if action=="pneumatic" else .76 if action=="fold" else .58,
		"light":null if action=="pneumatic" else Sheet.strike(root)
	}
	if Air.RAIL.has(key): item["opposing"]=Air.other(key)
	if action=="fold":
		item["fold"]=float(leaves[0].get_meta("fold"))
		item["angle_limit"]=acos(.079/(width*.25))
	world.doors[key]=item
	var title=Air.LABEL.get(key,root.get_meta("title"))
	world.targets[key]={"position":area.global_position,"area":area,"title":title}
	tick(item,0.)
	return item

static func pack(world,states: Dictionary) -> PackedByteArray:
	var bits=PackedByteArray()
	bits.resize((world.door_keys.size()+7)>>3)
	for i in world.door_keys.size():
		if states.get(world.door_keys[i],false): bits[i>>3]|=1<<(i&7)
	return bits

static func unpack(world,s: Dictionary) -> bool:
	var bits=s.get("doors")
	if not bits is PackedByteArray or bits.size()!=((world.door_keys.size()+7)>>3): return false
	var flips=s.get("door_reverse")
	if s.has("door_reverse") and (not flips is PackedByteArray or flips.size()!=bits.size()): return false
	var states={}
	var reversed={}
	for i in world.door_keys.size():
		var key=world.door_keys[i]
		states[key]=bool(bits[i>>3]&(1<<(i&7)))
		if flips!=null and (flips[i>>3]&(1<<(i&7)))!=0: reversed[key]=true
	s.doors=states
	if flips!=null: s.door_reverse=reversed
	return true

# The authored first swing leaf reaches along +X, so positive yaw carries
# both meeting edges towards -Z. A fold's elbow travels along its fold sign.
# Only a fresh opening chooses a side. Closing and safety rebounds retrace it.
static func command(door: Dictionary,s: Dictionary,opened: bool,actor:=Vector3.INF):
	if opened and door.amount==0. and actor.is_finite():
		var z=door.root.to_local(actor).z
		match door.mechanism:
			"swing": door.reversed=door.slab.get_meta("swing")*z<0.
			"fold": door.reversed=door.fold*z>0.
	door.opened=opened
	door.want_reverse=door.reversed
	s.doors[door.key]=opened
	if opened and door.reversed:
		var flips=s.get_or_add("door_reverse",{})
		flips[door.key]=true
	elif s.has("door_reverse"):
		s.door_reverse.erase(door.key)
		if s.door_reverse.is_empty(): s.erase("door_reverse")

static func sync(door: Dictionary,s: Dictionary,snap:=false):
	door.opened=s.has("doors") and s.doors.get(door.key,false)
	door.want_reverse=door.opened and s.has("door_reverse") and s.door_reverse.has(door.key)
	if snap:
		door.reversed=door.want_reverse
		door.amount=1. if door.opened else 0.
		tick(door,0.)

static func set_locks(world,s: Dictionary):
	var file=s.get("section_file",{})
	var signed=file.has("choice")
	for key in ["door_survey","door_b4_07","door_b4_16"]:
		var door=world.doors[key]
		var barred=not (file.has("opened") if key=="door_survey" else signed)
		if door.locked==barred: continue
		door.locked=barred
		if key=="door_survey" and not barred and world.game.authority:
			door.opened=true
			s.doors[key]=true
		Sheet.signal_lens(door.light,not barred,door.opened,false)

static func pose(door: Dictionary,leaf: StaticBody3D,index: int,eased: float) -> Transform3D:
	var closed: Vector3=leaf.get_meta("closed_position")
	var yaw=0.
	var travel=-eased if door.reversed else eased
	match door.mechanism:
		"swing": yaw=leaf.get_meta("swing")*travel
		"fold":
			var angle=door.angle_limit*travel
			var side=signf(closed.x)
			var width=door.opening_width*.25
			var outer=index%2==0
			closed.x=side*width*(2.-(.5 if outer else 1.5)*cos(angle))
			closed.z=door.fold*width*.5*sin(angle)
			yaw=door.fold*side*angle*(1. if outer else -1.)
		_: closed+=leaf.get_meta("slide_offset")*eased
	return Transform3D(Basis(Vector3.UP,yaw),closed)

static func intersects(door: Dictionary,actor: Vector3,eased: float) -> bool:
	if actor.distance_squared_to(door.root.global_position)>9.: return false
	var at=door.root.to_local(actor)
	if absf(at.y)>1.98: return false
	for i in door.leaves.size():
		var leaf=door.leaves[i]
		var part=leaf.get_node("Contact")
		var offset=pose(door,leaf,i,eased).inverse()*at-part.position
		var half=part.shape.size*.5
		var dx=maxf(0.,absf(offset.x)-half.x)
		var dz=maxf(0.,absf(offset.z)-half.z)
		if dx*dx+dz*dz<.28*.28: return true
	return false

static func tick(door: Dictionary,delta: float,game=null):
	var target=1. if door.opened else 0.
	# A peer can miss the closed snapshot between two opposite pushes.
	# Meet at the jamb first rather than teleporting a collider across it.
	if door.opened and door.want_reverse!=door.reversed:
		if door.amount==0.: door.reversed=door.want_reverse
		else: target=0.
	if delta>0. and door.amount==target: return
	var stroke=move_toward(door.amount,target,delta/door.duration)
	var eased=stroke*stroke*(3.0-2.0*stroke)
	if game and delta>0. and (not door.opened or door.mechanism in ["swing","fold"]):
		# Pause at the visitor's shoulder rather than carry or crush a body.
		# The safety edge on a pressure door also re-opens its cycle on host.
		for p in game.players.values():
			if p.hidden or p.captured or not (p.collision_mask&9): continue
			if intersects(door,p.position,eased): return
	door.amount=stroke
	door.moving=stroke!=target or (door.opened and target==0.)
	for i in door.leaves.size():
		var leaf=door.leaves[i]
		leaf.transform=pose(door,leaf,i,eased)
	if door.light: Sheet.signal_lens(door.light,not door.locked,door.opened,door.moving)
