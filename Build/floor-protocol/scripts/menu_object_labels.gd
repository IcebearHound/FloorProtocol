extends RefCounted
## Place names outside projected furnishings, favoring authored sides and spacing.
const NAMES=["tv","settings","new","continue","network","exit","identity","modes"]
const FOREGROUND=["tv","settings","lamp","mug","pen","clock","new","continue","network","chair","notice","identity","modes"]
const PREFERRED={"tv":0,"settings":6,"new":4,"continue":4,"network":4,"exit":2,"identity":6,"modes":2}
const GAP=14.0
const MARKERS=["lamp","mug","pen","clock","chair","cabinet","desk","notice","sign"]
const MARKER_POINTS={"lamp":Vector3(.5,.85,.5),"chair":Vector3(.5,.78,.5),"desk":Vector3(.88,.98,.8),"notice":Vector3(.92,.13,.5)}
const MARKER_NUDGES=[Vector2.ZERO,Vector2(0,-16),Vector2(0,16),Vector2(-16,0),Vector2(16,0),Vector2(-11,-11),Vector2(11,-11),Vector2(-11,11),Vector2(11,11)]
var sides={}
var rectangles={}
var marker_anchors={}
var marker_centers={}
var marker_offsets={}
var layout_signature=[]
var solved_centers={}
var name_offsets={}
var solve_age=0.0

func reset_layout():
	sides.clear(); marker_centers.clear(); marker_offsets.clear()
	layout_signature.clear(); solved_centers.clear(); name_offsets.clear(); solve_age=0.0

func project(stage,key: String) -> Rect2:
	var data=stage.props.items[key]
	var box: AABB=data.label_bounds
	var first=true
	var result=Rect2()
	for i in 8:
		var world: Vector3=data.node.to_global(box.get_endpoint(i))
		# A close drawer can put the rest of the room behind the camera.
		if stage.camera.is_position_behind(world): continue
		var point: Vector2=stage.camera.unproject_position(world)/stage.game.hud.canvas.scale
		if first: result=Rect2(point,Vector2.ZERO); first=false
		else: result=result.expand(point)
	return result

func arrange(stage,delta: float=1.0/60.0):
	var limits=Rect2(40 if stage.navigation.exploring else 500,115,1362 if stage.navigation.exploring else 902,615)
	var occupied: Array[Rect2]=[]
	var marker_space: Array[Rect2]=[]
	var centers={}
	var signature=[stage.navigation.exploring,stage.drawer_inspecting,stage.game.hud.canvas.scale]
	var solve=delta<=0.0
	solve_age+=maxf(0.0,delta)
	for key in NAMES:
		var button=stage.room_buttons.get(key) if key in stage.PRIMARY else stage.buttons.get(key)
		if not is_instance_valid(button): continue
		signature.append([key,button.visible,button.size])
		if not button.visible: continue
		var center: Vector2=stage.camera.unproject_position(stage.props.center(key))/stage.game.hud.canvas.scale
		centers[key]=center
		if not solved_centers.has(key) or center.distance_squared_to(solved_centers[key])>16.0: solve=true
	# Keep projection and marker damping at display rate. The combinatorial
	# overlap search only needs rerunning after a meaningful layout change.
	solve=solve or signature!=layout_signature or solve_age>=.15
	if not solve:
		for key in centers:
			var button=stage.room_buttons.get(key) if key in stage.PRIMARY else stage.buttons.get(key)
			button.position=(centers[key]+name_offsets[key]).clamp(limits.position,limits.end-button.size)
			occupied.append(button.get_rect())
		arrange_markers(stage,limits,occupied,delta,false)
		return
	layout_signature=signature; solved_centers=centers; solve_age=0.0
	if not stage.drawer_inspecting:
		for key in MARKERS:
			var marker=stage.buttons.get(key)
			if not is_instance_valid(marker): continue
			var anchor: Vector2=stage.camera.unproject_position(marker_world(stage,key))/stage.game.hud.canvas.scale
			var half: Vector2=marker.size*.5
			anchor=anchor.clamp(limits.position+half,limits.end-half)
			marker_space.append(Rect2(anchor-half,marker.size).grow(16))
			if marker_centers.has(key): marker_space.append(Rect2(marker_centers[key]-half,marker.size).grow(4))
	rectangles.clear()
	for key in FOREGROUND:
		if stage.props.items[key].node.is_visible_in_tree(): rectangles[key]=project(stage,key)
	for key in NAMES:
		var button=stage.room_buttons.get(key) if key in stage.PRIMARY else stage.buttons.get(key)
		if not is_instance_valid(button) or not button.visible: continue
		var center: Vector2=stage.camera.unproject_position(stage.props.center(key))/stage.game.hud.canvas.scale
		# The exit is a concrete backdrop, not a foreground prop to surround.
		var subject: Rect2=rectangles.get(key,Rect2(center-Vector2(12,12),Vector2(24,24)))
		var options=positions(subject,button.size)
		var preferred=int(PREFERRED[key])
		var preference=[preferred,preferred+8,preferred+16,preferred+24,int(sides.get(key,preferred))]
		if key=="settings": preference.append_array([4,12,20,28])
		for i in options.size():
			if i not in preference: preference.append(i)
		var best=Rect2(); var best_cost=INF; var best_side=preference[0]
		for index in preference:
			var candidate=Rect2(options[index].clamp(limits.position,limits.end-button.size),button.size)
			var cost=overlap(candidate.grow(6),subject)*1000
			for previous in occupied: cost+=overlap(candidate.grow(8),previous)*1000
			for blocked in marker_space: cost+=overlap(candidate.grow(6),blocked)*1000
			for other in rectangles:
				if other!=key: cost+=overlap(candidate.grow(6),rectangles[other])
			if cost<best_cost:
				best=candidate; best_cost=cost; best_side=index
			if cost==0: break
		button.position=best.position; occupied.append(best); sides[key]=best_side
		name_offsets[key]=best.position-center
	arrange_markers(stage,limits,occupied,delta)

func arrange_markers(stage,limits: Rect2,occupied: Array[Rect2],delta: float,solve: bool=true):
	var dt=clampf(delta,0.0,.05)
	for key in MARKERS:
		var marker=stage.buttons.get(key)
		if not is_instance_valid(marker): continue
		# The close drawer has its own document labels; room hotspots cannot act here.
		if stage.drawer_inspecting:
			marker.hide(); continue
		var data=stage.props.items[key]
		if not data.node.is_visible_in_tree():
			marker.hide(); continue
		var world=marker_world(stage,key)
		var anchor: Vector2=stage.camera.unproject_position(world)/stage.game.hud.canvas.scale
		# Keep the same local anchor even when a ray hits a different prop. View motion
		# must never trigger a new surface search, a distant fallback, or hiding.
		var previous: Vector2=marker_offsets.get(key,Vector2.ZERO)
		var best=previous
		if solve:
			var best_cost=marker_cost(anchor,previous,previous,marker.size,occupied)
			for offset in MARKER_NUDGES:
				var cost=marker_cost(anchor,offset,previous,marker.size,occupied)
				if cost<best_cost-4.0: best=offset; best_cost=cost
		marker_offsets[key]=best
		var half: Vector2=marker.size*.5
		# Screen edges retain the marker rather than dropping it out of the room UI.
		var target=(anchor+best).clamp(limits.position+half,limits.end-half)
		var current: Vector2=marker_centers.get(key,target)
		var eased=current.lerp(target,1.0-exp(-dt*12.0))
		var center=current.move_toward(eased,360.0*dt)
		marker_centers[key]=center
		marker.position=center-half; marker.show(); occupied.append(marker.get_rect())

func marker_world(stage,key: String) -> Vector3:
	var data=stage.props.items[key]
	if not marker_anchors.has(key):
		var box: AABB=data.label_bounds
		marker_anchors[key]=box.position+box.size*MARKER_POINTS.get(key,Vector3(.5,.5,.5))
		if key=="cabinet":
			var front=data.node.find_child("FirstDrawerFront",true,false)
			marker_anchors[key]=data.node.to_local(front.to_global(front.get_aabb().get_center()))
	return data.node.to_global(marker_anchors[key])

func marker_cost(anchor: Vector2,offset: Vector2,previous: Vector2,size: Vector2,occupied: Array[Rect2]) -> float:
	var rect=Rect2(anchor+offset-size*.5,size).grow(4)
	var cost=offset.length_squared()*.1+offset.distance_squared_to(previous)*.05
	for other in occupied: cost+=overlap(rect,other)*100.0
	return cost

func positions(box: Rect2,size: Vector2) -> Array[Vector2]:
	var center=box.get_center()
	var result: Array[Vector2]=[]
	for gap in [GAP,GAP+28,GAP+64,GAP+112]:
		result.append_array([
			Vector2(center.x-size.x*.5,box.position.y-gap-size.y),
			Vector2(box.end.x+gap,box.position.y-size.y*.5),
			Vector2(box.end.x+gap,center.y-size.y*.5),
			Vector2(box.end.x+gap,box.end.y+gap),
			Vector2(center.x-size.x*.5,box.end.y+gap),
			Vector2(box.position.x-gap-size.x,box.end.y+gap),
			Vector2(box.position.x-gap-size.x,center.y-size.y*.5),
			Vector2(box.position.x-gap-size.x,box.position.y-size.y*.5)
		])
	# At an extreme camera angle, a lateral nudge can clear a neighboring prop.
	for point in result.duplicate():
		result.append(point+Vector2(40,0)); result.append(point-Vector2(40,0))
	return result

func overlap(one: Rect2,two: Rect2) -> float:
	if not one.intersects(two): return 0.0
	return one.intersection(two).get_area()

