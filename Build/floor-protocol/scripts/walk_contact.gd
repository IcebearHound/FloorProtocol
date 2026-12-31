extends RefCounted
## A local, short-lived reach. No input prediction, collision, inventory or
## save data. Only the operator receives the accepted fitting / stock cue.
const LIFE=.41
const Fitting=preload("res://scripts/walk_fitting.gd")
var fitting=Fitting.new()
var age=-1.
var epoch=0
var started=0
var stance=Vector3.ZERO
var slot=""
var left=false
var part: Node3D
var center=Vector3.ZERO
var tangent=Vector3.RIGHT
var axis=Vector3.RIGHT
var last_uv=Vector2.INF
var loose_id=""
var taking=false
var loose: Node3D
var retired=false
var rest=Vector3.ZERO
var heard=false

func finish():
	fitting.reset()
	# Only a mesh retired by GroundItems.sync belongs to this gesture.
	# Restore a landing even on reversal or a floor change.
	if is_instance_valid(loose):
		if retired: loose.queue_free()
		elif loose.is_inside_tree(): loose.global_position=loose.get_meta("landing")+rest
	loose=null; part=null; loose_id=""; retired=false
	age=-1.; heard=false

func available(p) -> bool:
	if not p.local or p.dev_third_person or p.hidden or p.captured or p.downed or p.traversing or p.monitor or p.revive_target!=0: return false
	if p.game.phase!="playing" or p.game.ui_block or p.inventory.bag_open or p.game.campaign_loading.busy: return false
	if p.carrying_cargo() or p.get_viewport().get_camera_3d()!=p.camera: return false
	var c=p.game.campaign
	if not c.active: return true
	if c.failure or c.paused or c.receiving_boot or c.rides.riders.has(p.peer_id): return false
	return c.five_day.local_hold.is_empty() or not c.five_day.hold_attempt.get("live",false)

func begin(p,node: Node3D,at: Vector3,direction: Vector3):
	finish()
	if not available(p) or not is_instance_valid(node) or not node.is_inside_tree(): return
	age=0.; started=Time.get_ticks_msec()
	epoch=p.game.campaign.session_clock_epoch
	stance=p.global_position; slot=p.inventory.equipped
	part=node; center=at; tangent=direction
	left=slot!="none" or p.camera.to_local(part.to_global(center)).x<-.04
	axis=Vector3.RIGHT; last_uv=Vector2.INF

# Coordinates of the brass sleeve, the porcelain lever and the apartment
# handle, respectively. Pick a face ONCE; reselecting it while the hinge
# swings past the eye would put the fingers through the other side.
func door(p,pivot: Node3D):
	var spindle=pivot.get_node_or_null("Latch/Spindle")
	var at=Vector3.ZERO
	if spindle and spindle.has_node("LuckyCord"):
		at=Vector3(.084,0,absf(spindle.get_node("LuckyCord").position.z))
	elif pivot.has_node("ReturnSpring"):
		spindle=pivot.get_node("ReturnSpring")
		at=Vector3(-.082,0,.03386+.051)
	elif pivot.has_node("Spindle"):
		spindle=pivot.get_node("Spindle")
		at=Vector3(-.106,0,.108)
	elif pivot.get_meta("door_motion","")=="sliding" and pivot.has_meta("slide_clearance"):
		var slab=pivot.get_meta("slide_clearance").shape.size
		spindle=pivot
		at=Vector3(-slab.x*.5+.09,1.03,slab.z*.5)
	else: return
	if spindle.to_local(p.camera.global_position).z<0.: at.z=-at.z
	begin(p,spindle,at,Vector3.UP if spindle==pivot else Vector3.RIGHT)
	if age>=0. and spindle.has_node("LuckyCord"): fitting.clip=Fitting.LEVER

func cabinet(p,rig):
	var nearest=INF
	var anchor: Node3D
	var seat=Vector3.ZERO
	var direction=Vector3.RIGHT
	for leaf in rig.leaves:
		var hinge=leaf.node
		var slab=hinge.get_node_or_null("DoorCollision")
		if not slab or not slab.get_child_count(): continue
		var panel=slab.get_child(0)
		var knob=hinge.has_node("Louvres")
		var edge=leaf.width*.5-(.044 if knob else .07)
		var spot=panel.position+Vector3(-leaf.side*edge,-.159 if knob else 0.,.05 if knob else .036)
		var d=p.camera.global_position.distance_squared_to(hinge.to_global(spot))
		if d>=nearest: continue
		nearest=d; anchor=hinge; seat=spot
		direction=Vector3.RIGHT if knob else Vector3.UP
	for i in rig.drawers.size():
		if int(rig.get_meta("selected_drawer",-1)) not in [-1,i]: continue
		var front=rig.drawers[i].node
		var bounds=rig.global_transform.affine_inverse()*front.global_transform*front.get_aabb()
		var point=bounds.get_center()
		point.z=bounds.end.z
		var d=p.camera.global_position.distance_squared_to(rig.to_global(point))
		if d>=nearest: continue
		nearest=d; anchor=front; seat=front.to_local(rig.to_global(point))
		direction=front.global_basis.inverse()*rig.global_basis.x
	if anchor:
		begin(p,anchor,seat,direction)
		if age>=0. and anchor.has_node("Louvres"): fitting.clip=Fitting.KNOB

func stock(p,receipt: Dictionary):
	if int(receipt.epoch)!=p.game.campaign.session_clock_epoch: return
	begin(p,p.game.world,p.game.world.to_local(receipt.contact),Vector3.RIGHT)
	if age<0.: return
	taking=receipt.flow=="take"
	loose_id=receipt.ground_id
	if not taking:
		left=false
		if p.inventory.equipped=="none": p.held_item.release(receipt.key)

func retire(body: Node3D,id: String) -> bool:
	if age<0. or not taking or loose_id!=id or retired: return false
	loose=body; retired=true
	rest=loose.global_position-loose.get_meta("landing")
	return true

func move_stock(p) -> Vector3:
	var at=part.to_global(center)
	if not taking and not is_instance_valid(loose):
		var prop=p.game.ground.visuals.get(loose_id)
		if is_instance_valid(prop):
			loose=prop
			rest=loose.global_position-loose.get_meta("landing")
	if is_instance_valid(loose):
		at=loose.get_meta("landing")+Vector3.UP*float(loose.get_meta("pad_height"))
		var rise=smoothstep(.137,.36,age) if taking else 1.-smoothstep(0.,.235,age)
		# Same mesh, same measured centre. Pull to the hip as the palm
		# closes, or let gravity finish the last part after the fingers open.
		var hip=p.camera.to_global(Vector3(-.235 if left else .235,-.54,-.365))
		if not taking:
			hip=p.camera.project_position(p.camera.get_viewport().get_visible_rect().size*Vector2(.755,.81),.47)
		var next=(hip-at)*rise+Vector3.UP*.072*sin(PI*rise)
		loose.global_position=loose.get_meta("landing")+rest+next
		at+=next
	if not heard and age>=(.126 if taking else .235):
		heard=true
		if is_instance_valid(loose):
			preload("res://scripts/world_interaction_audio.gd").play(p.game.campaign,loose,"cargo_pickup" if taking else "cargo_place",0.,1.12)
	return at

func draw(view,delta: float):
	var p=view.player
	var floor_item=not loose_id.is_empty()
	age+=delta
	if age>=LIFE or not is_instance_valid(part) or not part.is_inside_tree() or not available(p) or not is_instance_valid(p.equipment) or not p.equipment.palms.has("right"):
		finish(); return
	# A client's receipt can precede the equipment snapshot. Accept the
	# one expected transition to empty, never a switch to another item.
	if floor_item and not taking and p.inventory.equipped=="none": slot="none"
	if epoch!=p.game.campaign.session_clock_epoch or Time.get_ticks_msec()-started>750 or stance.distance_squared_to(p.global_position)>1.44 or p.inventory.equipped!=slot:
		finish(); return
	var at=move_stock(p) if floor_item else part.to_global(center)
	var cam=p.camera
	# Stop following the hinge once the fingers open. A fast swing can
	# continue behind the eye while the forearm is already withdrawing.
	var let_go=.225 if fitting.clip.is_empty() else Fitting.LET_GO
	if floor_item or age<=let_go or not last_uv.is_finite():
		if cam.is_position_behind(at) or cam.global_position.distance_squared_to(at)>10.24:
			finish(); return
		var uv=cam.unproject_position(at)/cam.get_viewport().get_visible_rect().size
		if floor_item: uv.y=minf(.94,uv.y)
		if not Rect2(-.06,-.04,1.12,1.11).has_point(uv):
			finish(); return
		last_uv=uv
		if not floor_item and fitting.clip.is_empty(): axis=project_axis(cam,at,part.global_basis*tangent,left,axis)
	if not fitting.clip.is_empty():
		fitting.draw(view,self)
		return
	var plant=smoothstep(.0,.082,age)
	var release=smoothstep(.22,LIFE,age)
	var pressure=smoothstep(.04,.105,age)*(1.-smoothstep(.194,.287,age))
	if floor_item:
		plant=smoothstep(0.,.095,age) if taking else 1.
		pressure=smoothstep(.064,.148,age) if taking else 1.-smoothstep(.026,.125,age)
		release=smoothstep(.272,LIFE,age) if taking else smoothstep(.118,.34,age)
	var press=smoothstep(.082,.14,age)*(1.-smoothstep(.146,.215,age))
	var extension=plant*(1.-release)
	var roll=.12*press-.18*release
	view.fit_clutch(last_uv,axis,extension,pressure,roll,left)

# Screen tangent of a real moving cylinder, including perspective. Its two
# ends are interchangeable; retain the previous sign through edge-on views.
static func project_axis(cam: Camera3D,at: Vector3,along: Vector3,mirror: bool,previous: Vector3) -> Vector3:
	var inv=cam.get_camera_transform().affine_inverse()
	var point=inv*at
	var ray=(inv.basis*along).normalized()
	var flat=ray-point*(ray.z/point.z)
	if flat.length_squared()<.008: return previous
	if mirror: flat.x=-flat.x
	flat=flat.normalized()
	return -flat if previous.dot(flat)<0. else flat
