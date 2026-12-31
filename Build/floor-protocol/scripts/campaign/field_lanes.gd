extends RefCounted
## Coordinates in the exploration canvas. Captions, held interactions and
## the dashboard own their space first. Chips are laid out before map pins.
const GAP=10.
const DASH_HEIGHT=164.
var c
var hints
var feedback
var card_top=INF
var card_shift=0.
var layout=""
var signout=Rect2()
var held=Rect2()
var pickup=Rect2()

# The optional top-right slot follows the same floor as the director.
# The physical receiver and the dialogue skip key have their own priority.
static func hold_post(chapter) -> bool:
	if not chapter.active: return false
	if chapter.scene_has_floor() or chapter.vitals.view.busy(): return true
	if chapter.survival.close_call.visible or chapter.survival.hunt_warning.visible: return true
	if chapter.five_day.night.quiet_hud(chapter.public) or chapter.five_day.evacuation.ride.active(chapter.public): return true
	for control in [chapter.actions.textbox,chapter.actions.observation_hint,chapter.milestone_receipt]:
		if is_instance_valid(control) and control.is_visible_in_tree(): return true
	return chapter.interaction_indicator.visible and chapter.interaction_indicator.current.get("status","") in ["active","pending","blocked"]

func bind(chapter):
	c=chapter
	hints=c.icon_hints
	hints.lanes=self
	for node in hints.get_parent().get_children():
		if node.get_script()==hints.get_script() and node.is_notice:
			feedback=node
			feedback.lanes=self
			break

static func bounds(surface: Control,item: Control) -> Rect2:
	if not is_instance_valid(item) or not item.is_visible_in_tree() or item.modulate.a<=.01: return Rect2()
	var local=surface.get_global_transform_with_canvas().affine_inverse()*item.get_global_transform_with_canvas()
	return local*Rect2(Vector2.ZERO,item.size.max(item.get_combined_minimum_size()))

func occupied(surface: Control,include_prompt: bool,include_notice: bool) -> Array[Rect2]:
	var boxes: Array[Rect2]=[]
	if signout.has_area(): boxes.append(signout)
	if held.has_area(): boxes.append(held)
	if pickup.has_area(): boxes.append(pickup)
	var caption=caption_bounds(surface)
	if caption.has_area(): boxes.append(caption.grow(GAP))
	for item in [c.interaction_indicator,c.objective_hud,c.survival.close_call.caption,c.five_day.carbon.cue]:
		var area=bounds(surface,item)
		if area.has_area(): boxes.append(area.grow(GAP))
	if is_instance_valid(c.actions.observation_hint) and c.actions.observation_hint.is_visible_in_tree():
		boxes.append(c.actions.observation_hint.get_rect().grow(GAP))
	if c.survival.hunt_warning.visible:
		boxes.append(Rect2(surface.size*Vector2(.5,.126)-Vector2(225,40),Vector2(450,100)))
	if is_instance_valid(c.rides.gauge) and c.rides.gauge.is_visible_in_tree():
		boxes.append(Rect2(0,surface.size.y-DASH_HEIGHT,surface.size.x,DASH_HEIGHT))
	else:
		if c.survival.health_bar.is_visible_in_tree() and c.survival.health_bar.modulate.a>.01:
			boxes.append(Rect2(36,786,324,94))
		if c.campaign_inventory.slots.is_visible_in_tree() and c.campaign_inventory.slots.modulate.a>.01:
			boxes.append(c.campaign_inventory.slots.get_rect().grow(GAP))
			var footer=c.handbook.quickbar.get_rect()
			if signout.has_area():
				# The right-aligned key row has a wide transparent lead-in.
				# Leave the centre below the broadcast free for the notice.
				var keys=c.handbook.quickbar.get_node_or_null("ActionHints")
				if keys:
					var ink=keys.get_combined_minimum_size().x
					footer.position.x=footer.end.x-ink
					footer.size.x=ink
			boxes.append(footer.grow(GAP))
	if include_prompt and hints.is_visible_in_tree(): boxes.append(hints.ink_rect().grow(GAP))
	if include_notice and is_instance_valid(feedback) and feedback.is_visible_in_tree():
		boxes.append(feedback.ink_rect().grow(GAP))
	var toast=bounds(surface,c.services.notifications.toast)
	if toast.has_area(): boxes.append(toast.grow(GAP))
	var receipt=bounds(surface,c.game.hud.achievements.receipt)
	if receipt.has_area(): boxes.append(receipt.grow(GAP))
	return boxes

func caption_bounds(surface: Control) -> Rect2:
	var line=c.actions.textbox
	if not is_instance_valid(line) or not line.is_visible_in_tree(): return Rect2()
	if not line.walking: return bounds(surface,line)
	var local=surface.get_global_transform_with_canvas().affine_inverse()*line.get_global_transform_with_canvas()
	return local*line.walk_rect()

# The handset is composited from the hand camera; the carton is a world
# mesh. Reserve only this player's visible prop, never a queued pickup or
# the parcel in a teammate's arms.
func held_bounds(surface: Control) -> Rect2:
	var p=c.game.local_player
	if not is_instance_valid(p) or not p.camera.current: return Rect2()
	var eye: Camera3D=p.camera
	var local=surface.get_global_transform_with_canvas().affine_inverse()
	var part: MeshInstance3D
	var arms=p.arm_motion
	var box=c.five_day.parcel
	if is_instance_valid(arms.lock_slip) and arms.lock_slip.clock.is_visible_in_tree() and arms.surface.is_visible_in_tree():
		part=arms.lock_slip.get_parent().get_node("HandsetOLED")
		eye=arms.view_camera
		local=local*arms.surface.get_global_transform_with_canvas()*Transform2D.IDENTITY.scaled(arms.surface.size/Vector2(arms.viewport.size))
	elif is_instance_valid(box) and p.inventory.equipped=="parcel" and c.five_day.carrying(c.public,p.peer_id):
		part=box.get_node("SealedCarton")
	if not is_instance_valid(part) or not part.is_visible_in_tree(): return Rect2()
	return project_prop(surface,eye,local,part,part.get_aabb())

static func project_prop(surface: Control,eye: Camera3D,local: Transform2D,part: Node3D,mesh: AABB) -> Rect2:
	var area=Rect2()
	for i in 8:
		var corner=part.to_global(mesh.get_endpoint(i))
		if eye.is_position_behind(corner): return Rect2()
		var at=local*eye.unproject_position(corner)
		area=Rect2(at,Vector2.ZERO) if i==0 else area.expand(at)
	if not area.intersects(Rect2(Vector2.ZERO,surface.size)): return Rect2()
	return area.grow(GAP)

# A loose print may lie indoors or out. The 101 box has its own pickup
# area; its rising second copy belongs to the same reading space.
func pickup_bounds(surface: Control) -> Rect2:
	if not c.active or c.panel.visible or c.game.ui_block or c.prompt.text.is_empty(): return Rect2()
	var p=c.game.local_player
	if not is_instance_valid(p) or not p.camera.current or p.revive_target!=0: return Rect2()
	# On the moving train the original sheet is attached to the patient's
	# skeleton, not the inventory. Reserve its actual printed face for the
	# local reader, independent of seat, head turn and camera projection.
	if p.traversing and c.five_day.evacuation.ride.active(c.public):
		var ride=c.five_day.evacuation.ride
		if is_instance_valid(ride.handoff) and ride.handoff.eq==p.equipment:
			var face: MeshInstance3D=ride.medical_card.face
			if is_instance_valid(face) and face.is_visible_in_tree():
				return project_prop(surface,p.camera,surface.get_global_transform_with_canvas().affine_inverse(),face,face.get_aabb())
	var frame=Engine.get_process_frames()
	var ground=c.game.ground
	var loose=ground.hint_frame==frame and is_instance_valid(ground.hint_visual)
	if not loose and (c.aim_frame!=frame or c.aim_key!="five_cargo"): return Rect2()
	var local=surface.get_global_transform_with_canvas().affine_inverse()
	if loose:
		var prop=ground.hint_visual
		if prop.is_visible_in_tree(): return project_prop(surface,p.camera,local,prop,prop.get_meta("pickup_bounds"))
		return Rect2()
	var w=c.five_day
	if not is_instance_valid(w.moving_parcel) or w.moving_parcel.collision_layer==0: return Rect2()
	if not is_instance_valid(w.parcel) or not w.parcel.is_visible_in_tree(): return Rect2()
	var shell=w.parcel.get_node("SealedCarton")
	var area=project_prop(surface,p.camera,local,shell,shell.get_aabb())
	var guest=w.air.other
	if guest.current=="D1-02" and is_instance_valid(guest.stage) and is_instance_valid(guest.stage.chit):
		var page=guest.stage.chit.get_node("CarbonCopy")
		if page.is_visible_in_tree():
			var slip=project_prop(surface,p.camera,local,page,page.get_aabb())
			if slip.has_area(): area=area.merge(slip) if area.has_area() else slip
	return area

# Only the five numbered, public service rays. Project fixed work spaces,
# never the moving wrists. In the fitted window frame +Z faces the queue;
# the Rx hatch is turned a quarter and its enamel extends below the till.
func clinic_top(surface: Control,box: Rect2,blocked: Array[Rect2]) -> float:
	var key=c.aim_key
	if not key.begins_with("hospital_") or c.aim_frame!=Engine.get_process_frames() or pickup.has_area(): return box.position.y
	var desks=c.civic_view.Windows
	var number=1+[desks.FRONT,desks.FEE,desks.RX,desks.DRAW,desks.LAB].find(key)
	# A mission or teammate may own the E action even on the same ray.
	if number==0 or not c.targets.has(desks.FEE) or not c.prompt.text.begins_with("[ E ] %02d "%number): return box.position.y
	var window=c.targets.get(key)
	var p=c.game.local_player
	if not is_instance_valid(window) or window.collision_layer==0 or not is_instance_valid(p) or not p.camera.current: return box.position.y
	if c.game.ui_block or not c.actions.talking.is_empty(): return box.position.y
	var room=window.get_parent()
	var front=window.basis*window.get_meta("public_side")
	var origin=window.position
	origin.y=0.
	var frame=Transform3D(Basis(Vector3.UP.cross(front),Vector3.UP,front),origin)
	var rx=key==desks.RX
	var lab=key in [desks.DRAW,desks.LAB]
	# Laminate, work copies, both hands and the reader behind the glass.
	# Keep the opening below the numbered fascia free as a second choice.
	var bottom=.54 if rx else (.90 if lab else 1.048)
	var depth=2.05 if rx else 1.23
	var lip=-.04 if rx else .025
	var half=.82 if rx else .63
	var work=AABB(Vector3(-half,bottom,-depth),Vector3(2.*half,1.80-bottom,depth+lip))
	var beam=AABB(Vector3(-half,2.08,-.18),Vector3(2.*half,.39,.23))
	var local=surface.get_global_transform_with_canvas().affine_inverse()
	var area=project_prop(surface,p.camera,local,room,frame*work)
	if not area.has_area(): return box.position.y
	blocked.append(area)
	var sign=project_prop(surface,p.camera,local,room,frame*beam)
	if sign.has_area(): blocked.append(sign)
	var low=box
	low.position.y=maxf(low.position.y,ceilf(area.end.y+3.))
	var row=free_row(low,blocked,surface.size.y*.9,1)
	if is_finite(row): return row
	# A subtitle or a very close lens can use all of the lower panel.
	# Try above the work before the ordinary nearest-free-row fallback.
	var high=box
	high.position.y=floorf(area.position.y-box.size.y-3.)
	row=free_row(high,blocked,surface.size.y-16.,-1)
	return row if is_finite(row) and row>=surface.size.y*.1 else box.position.y

# Prefer the space beside the phone to climbing over the pickup prompt.
# Keep a steady centre while the hand sways; wide lines move up instead.
func beside_hand(box: Rect2,width: float) -> float:
	if held.position.x<=width*.5 or not box.intersects(held): return 0.
	var edge=floorf(held.position.x-4.-box.size.x)
	if edge<24.: return 0.
	return clampf(roundf(width*.4-box.size.x*.5),24.,edge)-box.position.x

func fit_walking(surface: Control):
	var line=c.actions.textbox
	held=Rect2()
	if not is_instance_valid(line): return
	# The director's other baselines, close-ups and calls own their frames.
	if not c.active or c.game.ui_block or c.panel.visible or not c.actions.talking.is_empty() or signout.has_area() or line.field_baseline!=739. or line.on_line:
		line.place_walk(false)
		return
	held=held_bounds(surface)
	if not line.is_visible_in_tree() or line.bottom_limit<=0. or line.reply_height>0. or line.decorated or line.facts.visible:
		line.place_walk(false)
		return
	# Shape the live phrase before reserving space for it and the player's hands.
	line.follow_walk(c.dialogue_audio)
	var box=line.walk_rect()
	var origin=line.position.x+box.position.x-line.walk_dx
	box.position.y=line.position.y
	var placed=walking_band(surface,box)
	line.place_walk(true,placed.position.x-origin)
	line.position.y=placed.position.y

# The carton sweeps through the centre and its passenger reaches above
# the lid. Give the same courier line one reading position from the
# offer through the catch; don't chase the moving mesh with the text.
func at_counter() -> bool:
	var world=c.five_day
	if world.counter_pickup.lifting(world): return true
	var entry=c.dialogue_audio.current
	if entry.get("source_key","")!="parcel_courier" or str(entry.id)!=c.actions.textbox.identity: return false
	var p=c.game.local_player
	if not is_instance_valid(p) or int(entry.actor)!=p.peer_id or not world.counter_pickup.settled(c): return false
	return world.counter_pickup.on_pan(world) or (p.inventory.equipped=="parcel" and world.carrying(c.public,p.peer_id))

func walking_band(surface: Control,box: Rect2) -> Rect2:
	box.position.x=roundf((surface.size.x-box.size.x)*.5)
	box.position.y=minf(box.position.y,surface.size.y-16.-box.size.y)
	if at_counter():
		box.position.y=18.
		var goal=bounds(surface,c.objective_hud).grow(GAP)
		if box.intersects(goal):
			if goal.end.x+box.size.x<=surface.size.x-18.: box.position.x=ceilf(goal.end.x)
			else: box.position.y=ceilf(goal.end.y)
	else:
		box.position.x+=beside_hand(box,surface.size.x)
	if (held.has_area() and box.intersects(held)) or (pickup.has_area() and box.intersects(pickup)):
		var blocked: Array[Rect2]=[]
		if held.has_area(): blocked.append(held)
		if pickup.has_area(): blocked.append(pickup)
		var task=bounds(surface,c.objective_hud)
		if task.has_area(): blocked.append(task.grow(GAP))
		box.position.y=nearest(box,blocked,surface.size.y-16.)
	box.position.y=maxf(12.,box.position.y)
	return box

# The 02 line keys stop being targets as soon as the call succeeds. Follow
# the actual print, including on a restored shift, not the interaction ray.
func signout_bounds(surface: Control) -> Rect2:
	if not c.active or c.panel.visible or c.public.get("five_day",{}).get("event","")!="D2-03": return Rect2()
	var stage=c.five_day.fuel.stage
	var p=c.game.local_player
	if not is_instance_valid(stage) or not is_instance_valid(p) or not p.camera.current: return Rect2()
	var slip=stage.dispatch.slip
	if not is_instance_valid(slip) or not slip.is_visible_in_tree(): return Rect2()
	var eye: Camera3D=p.camera
	var toward=eye.global_position-slip.global_position
	if toward.length_squared()>10.24 or slip.global_basis.z.dot(toward)<=0.: return Rect2()
	for face in slip.get_children():
		if not face is MeshInstance3D or not face.mesh is QuadMesh or not face.is_visible_in_tree(): continue
		# Reserve the full sheet at the first feed, rather than scrolling
		# a sentence downwards as the printer extends the paper.
		var pose: Transform3D=slip.global_transform.orthonormalized()*face.transform
		var local=surface.get_global_transform_with_canvas().affine_inverse()
		var half: Vector2=face.mesh.size*.5
		var box=Rect2()
		for i in 4:
			var corner=pose*Vector3(-half.x if i%2==0 else half.x,-half.y if i<2 else half.y,0.)
			if eye.is_position_behind(corner): return Rect2()
			var point=local*eye.unproject_position(corner)
			box=Rect2(point,Vector2.ZERO) if i==0 else box.expand(point)
		if box.intersects(Rect2(Vector2.ZERO,surface.size)): return box.grow(GAP)
	return Rect2()

# Ev sets the walking baseline anew before this pass. Move only this
# frame's reflowed band; never change its text, width, reveal or audio.
func fit_signout(surface: Control):
	signout=signout_bounds(surface)
	if not signout.has_area(): return
	var line=c.actions.textbox
	if not line.is_visible_in_tree() or line.bottom_limit<=0. or line.reply_height>0.: return
	var box=line.get_rect()
	if not box.intersects(signout): return
	var below=ceilf(signout.end.y+3.)
	var limit=minf(line.bottom_limit,surface.size.y-16.)
	if below+box.size.y<=limit:
		line.position.y=maxf(below,minf(limit,surface.size.y*.9)-box.size.y)
	else:
		line.position.y=maxf(12.,floorf(signout.position.y-box.size.y-3.))

# Fit the held-action card after the walking subtitle, before the key rows.
func fit_card(surface: Control):
	pickup=pickup_bounds(surface)
	fit_signout(surface)
	fit_walking(surface)
	var card=c.interaction_indicator
	if not card.visible: return
	var box=card.get_rect()
	if layout==card.card_layout and is_equal_approx(card_top,card.offset_top):
		box.position.y-=card_shift
	var top=box.position.y
	var caption=caption_bounds(surface)
	var prop=signout if signout.has_area() else held
	if (caption.has_area() and box.intersects(caption.grow(GAP))) or (prop.has_area() and box.intersects(prop)) or (pickup.has_area() and box.intersects(pickup)):
		var blocked: Array[Rect2]=[]
		if caption.has_area(): blocked.append(caption.grow(GAP))
		if prop.has_area(): blocked.append(prop)
		if pickup.has_area(): blocked.append(pickup)
		var task=bounds(surface,c.objective_hud)
		if task.has_area(): blocked.append(task.grow(GAP))
		top=nearest(box,blocked,surface.size.y-16.)
	if not is_equal_approx(card.position.y,top): card.position.y=top
	card_shift=top-box.position.y
	card_top=card.offset_top
	layout=card.card_layout

# Jump over the entire obstructing rectangle, not just the last obstacle
# checked. This also handles a tall caption pushing a notice onto a key.
static func free_row(box: Rect2,obstacles: Array[Rect2],bottom: float,direction: int) -> float:
	for attempt in obstacles.size()+1:
		if box.position.y<12. or box.end.y>bottom: return INF
		var hit=false
		for other in obstacles:
			if not box.intersects(other): continue
			box.position.y=ceilf(other.end.y+3.) if direction>0 else floorf(other.position.y-box.size.y-3.)
			hit=true
			break
		if not hit: return box.position.y
	return INF

static func nearest(box: Rect2,obstacles: Array[Rect2],bottom: float) -> float:
	box.position.y=clampf(box.position.y,12.,maxf(12.,bottom-box.size.y))
	var down=free_row(box,obstacles,bottom,1)
	if down==box.position.y: return down
	var up=free_row(box,obstacles,bottom,-1)
	# A failed upward search also returns +INF. Subtracting that from
	# the current row used to pick it over every valid lower position.
	if not is_finite(up): return down if is_finite(down) else box.position.y
	if not is_finite(down): return up
	return up if box.position.y-up<=down-box.position.y else down
