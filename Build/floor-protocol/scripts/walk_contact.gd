extends RefCounted
## Local contact only. An attempted lock may stay shut. Door motion,
## collision, inventory and persistence remain entirely in the world.
const LIFE=.41
const Fitting=preload("res://scripts/walk_fitting.gd")
var fitting=Fitting.new()
var age=-1.
var epoch=0
var started=0
var stance=Vector3.ZERO
var slot=""
var left=false
var stroke=false
var closing_storage=false
var swing
var part: Node3D
var center=Vector3.ZERO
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
	age=-1.; heard=false; stroke=false; closing_storage=false; swing=null

func left_on_fitting() -> bool:
	return age>=0. and left and not fitting.clip.is_empty() and is_instance_valid(part)

func available(p) -> bool:
	if not p.local or p.dev_third_person or p.hidden or p.captured or p.downed or p.traversing or p.monitor or p.revive_target!=0: return false
	if p.game.phase!="playing" or p.game.ui_block or p.inventory.bag_open or p.game.campaign_loading.busy: return false
	if p.carrying_cargo() or p.get_viewport().get_camera_3d()!=p.camera: return false
	var c=p.game.campaign
	if not c.active: return true
	if c.failure or c.paused or c.receiving_boot or c.rides.riders.has(p.peer_id): return false
	return c.five_day.local_hold.is_empty() or not c.five_day.hold_attempt.get("live",false)

func begin(p,node: Node3D,at: Vector3):
	finish()
	if not available(p) or not is_instance_valid(node) or not node.is_inside_tree(): return
	age=0.; started=Time.get_ticks_msec()
	epoch=p.game.campaign.session_clock_epoch
	stance=p.global_position; slot=p.inventory.equipped
	part=node; center=at
	left=true

# Pick the working face once. Both the point and the frame are children
# of the moving part (including the independent spindle return spring).
func engage(p,node: Node3D,point: Vector3,frame: Basis,grip: String):
	begin(p,node,point)
	if age<0.: return
	fitting.face=frame
	fitting.clip=grip

func door(p,pivot: Node3D,motion_clock=null):
	if not is_instance_valid(pivot) or not pivot.is_inside_tree(): return
	var motion=pivot.get_meta("door_motion","")
	if motion in ["overhead","bath_window"]: return
	if motion=="shutter":
		# Only a pedestrian's deliberate E arrives here. Vehicle proximity
		# uses operator zero, and a fully wound roll has no reachable slat.
		shutter(p,pivot)
		return
	var spindle=pivot.get_node_or_null("Latch/Spindle")
	var at=Vector3.ZERO
	var grip=Fitting.ROUND
	if spindle and spindle.has_node("LuckyCord"):
		at=Vector3(.084,0,absf(spindle.get_node("LuckyCord").position.z))
		grip=Fitting.LEVER
	elif pivot.has_node("ReturnSpring"):
		spindle=pivot.get_node("ReturnSpring")
		at=Vector3(-.082,0,.03386+.051)
	elif pivot.has_node("Spindle"):
		spindle=pivot.get_node("Spindle")
		at=Vector3(-.106,0,.108)
	elif motion=="sliding" and pivot.has_meta("slide_clearance"):
		# The patio datum is the lower left corner, not the glass centre.
		var slab=pivot.get_meta("slide_clearance").shape.size-Vector3(.025,0,.025)
		var middle=pivot.get_meta("slide_center")
		press(p,pivot,AABB(middle-slab*.5,slab),-1.)
		return
	elif pivot.has_node("SideLeaf"):
		var leaf=pivot.get_node("SideLeaf")
		var side=1. if leaf.to_local(p.camera.global_position).z>=0. else -1.
		var frame=Basis(Vector3.UP,PI if side<0. else 0.)*Basis(Vector3.BACK,-PI*.5)
		engage(p,leaf,Vector3(1.20,1.28,side*.10),frame,Fitting.UPRIGHT)
		return
	else:
		# Imported shop, store-room and dormitory leaves. Use the moving
		# slab, not the (also selectable) stationary frame interaction.
		var bounds=AABB()
		var surface: MeshInstance3D
		var inv=pivot.global_transform.affine_inverse()
		for mesh in pivot.find_children("*","MeshInstance3D",true,false):
			if not mesh.visible or not mesh.mesh: continue
			var box=inv*mesh.global_transform*mesh.get_aabb()
			if box.size.y>1.35 and maxf(box.size.x,box.size.z)>.32:
				if box.get_volume()>bounds.get_volume(): bounds=box; surface=mesh
		if surface: press(p,pivot,bounds,0.,surface)
		return
	var eye=p.camera.global_position
	var side_z=spindle.to_local(eye).z
	if motion_clock!=null and not motion_clock.opening and absf(side_z)<.14:
		# At the edge of a fully open leaf both deflected handles can
		# straddle the eye. Choose the face that comes into view on pull.
		var local_eye=pivot.to_local(eye).rotated(Vector3.UP,clampf(pivot.rotation.y,-.22,.22))
		side_z=spindle.to_local(pivot.to_global(local_eye)).z
	var reverse=side_z<0.
	if reverse: at.z=-at.z
	# On a rapid reversal start at the wrist that's still on screen.
	var continuing=motion_clock!=null and swing!=null and part==spindle and fitting.posed
	var previous=fitting.last_aim
	var pressure=fitting.last_curl
	var handle_face=Basis(Vector3.UP,PI if reverse else 0.)
	var pull=motion_clock!=null and not motion_clock.opening and spindle.name==&"ReturnSpring"
	if continuing:
		# A second E reverses the hinge, not the grip already under load.
		at=center
		handle_face=fitting.face
		pull=fitting.pull
	elif pull and reverse:
		# Index towards the free end on this face. Seat the little finger
		# by the inner bead, leaving the end of the porcelain visible.
		at.x+=.015
	engage(p,spindle,at,handle_face,grip)
	if age<0. or motion_clock==null: return
	swing=motion_clock
	fitting.pull=pull
	fitting.release_at=swing.release_time()
	if continuing:
		fitting.start_aim=previous
		fitting.start_curl=pressure

func shutter(p,pivot: Node3D):
	var hand=p.camera.global_position-Vector3.UP*.48
	var nearest=INF
	var slat: MeshInstance3D
	var point=Vector3.ZERO
	var frame=Basis.IDENTITY
	for child in pivot.get_children():
		if not child is MeshInstance3D or not child.has_meta("rest_y") or child.position.y>0.: continue
		var box=child.get_aabb()
		var at=child.to_local(hand)
		if absf(at.y)>.36: continue
		var reverse=at.z<box.get_center().z
		var spot=Vector3(clampf(at.x,box.position.x+.10,box.end.x-.10),0.,box.position.z if reverse else box.end.z)
		var d=at.distance_squared_to(spot)
		if d>=nearest: continue
		nearest=d; slat=child; point=spot
		frame=Basis(Vector3.UP,PI if reverse else 0.)
	if slat: engage(p,slat,point,frame,Fitting.PANEL)

# An unhandled leaf is pushed with the pads against the exposed stile.
# On a pair, the latch edge is the one opposite its own hinge.
func press(p,node: Node3D,box: AABB,edge: float=0.,surface: MeshInstance3D=null):
	var along=Vector3.RIGHT if box.size.x>box.size.z else Vector3.BACK
	var at=box.get_center()
	if edge==0.: edge=1. if at.dot(along)>=0. else -1.
	var normal=along.cross(Vector3.UP)
	if (node.to_local(p.camera.global_position)-at).dot(normal)<0.: normal=-normal
	at+=along*edge*maxf(0.,absf(box.size.dot(along))*.5-.094)
	at.y=box.position.y+minf(1.14,box.size.y*.56)
	var half=absf(box.size.dot(normal))*.5
	at+=normal*half
	# The diner exports a 355 mm deep door including its hardware.
	# Resolve the visible face once at the chosen stile, not at the far
	# extent of an unrelated projecting handle. No per-frame mesh scans.
	if surface and half>.05:
		var local=surface.global_transform.affine_inverse()*node.global_transform
		var start=local*(at+normal*.012)
		var end=local*(at-normal*(2.*half+.012))
		var faces=surface.mesh.get_faces()
		var nearest=INF
		for i in range(0,faces.size(),3):
			var hit=Geometry3D.segment_intersects_triangle(start,end,faces[i],faces[i+1],faces[i+2])
			if hit==null: continue
			var gap=start.distance_squared_to(hit)
			if gap<nearest:
				nearest=gap
				at=local.affine_inverse()*hit
		if not is_finite(nearest): return
	engage(p,node,at,Basis(Vector3.UP.cross(normal),Vector3.UP,normal),Fitting.PANEL)

# Free-play mechanisms are not chapter hinges. Pick one moving leaf of
# the pair, never both. Fold/slide leaves have a centre rather than a jamb
# datum. The powered interlocks and remotely operated panels are excluded.
func section(p,entry: Dictionary):
	if entry.mechanism not in ["swing","fold","slide"]: return
	var nearest=INF
	var anchor: Node3D
	var box=AABB()
	for leaf in entry.leaves:
		if leaf.get_meta("airlock",false): continue
		var body=leaf.get_node("Contact")
		var d=p.camera.global_position.distance_squared_to(body.global_position)
		if d>=nearest: continue
		nearest=d; anchor=leaf
		box=AABB(body.position-body.shape.size*.5,body.shape.size)
	if anchor:
		var edge=0. if entry.mechanism=="swing" else -signf(anchor.get_meta("closed_position").x)
		press(p,anchor,box,edge)

func cabinet(p,rig):
	var closing=rig.opening>0. and preload("res://scripts/campaign/cabinet_policy.gd").storage(rig.key)
	var nearest=INF
	var anchor: Node3D
	var seat=Vector3.ZERO
	var frame=Basis.IDENTITY
	var grip=Fitting.PANEL
	for leaf in rig.leaves:
		var hinge=leaf.node
		var slab=hinge.get_node_or_null("DoorCollision")
		if not slab or not slab.get_child_count(): continue
		var panel=slab.get_child(0)
		var knob=hinge.has_node("Louvres")
		var rail=rig.has_node("Joinery") and hinge.has_node("Panel")
		var exposed=hinge.to_local(p.camera.global_position)-panel.position
		# An open mirror starts past 90 degrees. Push the outside face,
		# not the inside that happens to be facing the eye on frame zero.
		var reverse=not closing and exposed.z<0.
		var edge=leaf.width*.5-(.044 if knob else .07)
		var depth=.0175 if knob else panel.shape.size.z*.5
		var spot=panel.position+Vector3(-leaf.side*edge,-.159 if knob else 0.,-depth if reverse else depth)
		if not reverse:
			if knob: spot.z=panel.position.z+.05
			elif rail: spot=Vector3(.317,1.098 if hinge==rig.leaves[0].node else .394,-.009)-hinge.position
		var d=p.camera.global_position.distance_squared_to(hinge.to_global(spot))
		if d>=nearest: continue
		nearest=d; anchor=hinge; seat=spot
		frame=Basis(Vector3.UP,PI if reverse else 0.)
		grip=Fitting.PANEL
		if not reverse and knob:
			# A pull from the opposite jamb needs the other rim, not a
			# mirrored hand. Keep this choice for the entire swing.
			grip=Fitting.REVERSE if leaf.side<0. or exposed.x>exposed.z*.91 else Fitting.KNOB
		elif not reverse and rail:
			frame=Basis(Vector3.BACK,-PI*.5); grip=Fitting.PULL
	for i in rig.drawers.size():
		if int(rig.get_meta("selected_drawer",-1)) not in [-1,i]: continue
		var front=rig.drawers[i].node
		var bounds=rig.global_transform.affine_inverse()*front.global_transform*front.get_aabb()
		var point=bounds.get_center()
		point.z=bounds.end.z
		var fitted=rig.has_node("Joinery") and rig.key in ["wardrobe","cabinet_housea_wardrobe_1"]
		if fitted:
			var linen=rig.key=="cabinet_housea_wardrobe_1"
			point=Vector3(0,.292+i*.297,-.010) if linen else Vector3(-.213,.282,-.010)
			point.x+=(1.227 if linen else .835)*.29*(1. if rig.to_local(p.camera.global_position).x>=point.x else -1.)
		var d=p.camera.global_position.distance_squared_to(rig.to_global(point))
		if d>=nearest: continue
		nearest=d; anchor=front; seat=front.to_local(rig.to_global(point))
		frame=front.global_basis.orthonormalized().inverse()*rig.global_basis.orthonormalized()
		grip=Fitting.PULL if fitted else Fitting.PANEL
	if not anchor: return
	engage(p,anchor,seat,frame,grip)
	if age>=0. and closing:
		closing_storage=true
		fitting.release_at=.255

func stock(p,receipt: Dictionary):
	if int(receipt.epoch)!=p.game.campaign.session_clock_epoch: return
	begin(p,p.game.world,p.game.world.to_local(receipt.contact))
	if age<0.: return
	left=slot!="none" or p.camera.to_local(part.to_global(center)).x<-.04
	taking=receipt.flow=="take"
	loose_id=receipt.ground_id
	if not taking:
		left=false
		if p.inventory.equipped=="none": p.held_item.release(receipt.key)

# These timed strokes already have an authoritative operator and work
# clock. No E replay, inventory change or secondary animation timer.
func hold(view,handle: Node3D,t: float,grip: String):
	var p=view.player
	if not stroke or not is_instance_valid(part) or part!=handle:
		finish()
		epoch=p.game.campaign.session_clock_epoch
		stance=p.global_position; slot=p.inventory.equipped
		part=handle; left=true; stroke=true
		fitting.clip=grip
		fitting.face=Basis.IDENTITY
		center=Vector3.ZERO
		match grip:
			Fitting.BOLT:
				center.z=-.007
				fitting.face=Basis(Vector3.BACK,-PI*.5)
			Fitting.GATE: center.z=-.018
			Fitting.STOP:
				if handle.get_parent().has_node("GarageBar"): center.z=-.033
			Fitting.CATCH:
				# The deployed crosspiece already tilts up by 1.12 rad.
				# Choose a side once, then follow its full downward sweep.
				if handle.to_local(p.camera.global_position).z<0.:
					fitting.face=Basis(Vector3.RIGHT,PI)
	started=Time.get_ticks_msec()
	age=t
	view.presented_contact=true
	fitting.draw(view,self)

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
	# A hitch before E (or first-use clip setup) must not consume the
	# approach and land a closed hand in one frame. Bound only this
	# visual gesture; keep following the real leaf, never replay its time.
	var step=delta if floor_item or stroke else minf(delta,1./30.)
	if stroke:
		stroke=false
		age=maxf(age,fitting.release_at)
	var life=LIFE
	if swing!=null:
		if swing.cancelled:
			finish(); return
		# Follow the fixed-step leaf under a slow render rate. A clamped
		# independent hand clock would still be reaching as the door shuts.
		if age>0.: step=maxf(delta,swing.elapsed-age)
		if not fitting.unloading: fitting.release_at=swing.release_time()
		life=fitting.release_at+Fitting.RETURN
	age+=step
	if age>=life or not is_instance_valid(part) or not part.is_inside_tree() or not available(p) or not is_instance_valid(p.equipment) or not p.equipment.palms.has("right"):
		finish(); return
	# A client's receipt can precede the equipment snapshot. Accept the
	# one expected transition to empty, never a switch to another item.
	if floor_item and not taking and p.inventory.equipped=="none": slot="none"
	var timeout=1300 if swing!=null else 750
	if epoch!=p.game.campaign.session_clock_epoch or Time.get_ticks_msec()-started>timeout or stance.distance_squared_to(p.global_position)>1.44 or p.inventory.equipped!=slot:
		finish(); return
	if not floor_item:
		# The moving grip is measured after the hinge and its spring tick.
		var point=part.to_global(center)
		if age<=fitting.release_at and (p.camera.is_position_behind(point) or not p.camera.is_position_in_frustum(point)):
			# An open lever can start outside the picture even though the
			# stationary jamb was a valid E. Let it enter on the return.
			if swing!=null and not swing.opening and not fitting.posed: return
			finish(); return
		if swing!=null and not fitting.posed and age>fitting.release_at:
			finish(); return
		fitting.draw(view,self)
		return
	var at=move_stock(p)
	var cam=p.camera
	if cam.is_position_behind(at) or cam.global_position.distance_squared_to(at)>10.24:
		finish(); return
	var uv=cam.unproject_position(at)/cam.get_viewport().get_visible_rect().size
	uv.y=minf(.94,uv.y)
	if not Rect2(-.06,-.04,1.12,1.11).has_point(uv):
		finish(); return
	var plant=smoothstep(0.,.095,age) if taking else 1.
	var pressure=smoothstep(.064,.148,age) if taking else 1.-smoothstep(.026,.125,age)
	var release=smoothstep(.272,LIFE,age) if taking else smoothstep(.118,.34,age)
	var press=smoothstep(.082,.14,age)*(1.-smoothstep(.146,.215,age))
	var extension=plant*(1.-release)
	var roll=.12*press-.18*release
	view.fit_clutch(uv,Vector3.RIGHT,extension,pressure,roll,left)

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
