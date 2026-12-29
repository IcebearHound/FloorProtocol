extends SceneTree
## Camera-space projection using the engine's actual yaw, pitch and -Z
## forward conventions. No map fixture, network, save or window required.
const Bearing=preload("res://scripts/travel_bearing.gd")
const Markers=preload("res://scripts/campaign/world_markers.gd")
const Trail=preload("res://scripts/campaign/field_trail.gd")
const Instrument=preload("res://scripts/campaign/field_instrument.gd")

class Street:
	var local_player
	var hud
	var barrier=INF
	func clear_line(eye: Vector3,at: Vector3) -> bool:
		return eye.distance_to(at)<barrier
var failures=0
var checks=0

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func _initialize(): call_deferred("run")

func run():
	var view=SubViewport.new()
	view.size=Vector2i(1280,800)
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var camera=Camera3D.new()
	view.add_child(camera)
	var marks=Markers.new()
	var dial=Instrument.new()
	dial.add_child(dial.via); dial.add_child(dial.scale_bar)
	marks.size=Vector2(view.size)
	var theme=Theme.new()
	theme.default_font=ThemeDB.fallback_font
	var here=Vector3(20,3,-10)
	var player={"global_position":here,"yaw":0.}
	var street=Street.new()
	street.hud={"theme":theme}
	street.local_player=player
	marks.chapter={"game":street}
	camera.global_position=here+Vector3.UP*1.64
	for yaw in [0.,PI*.5,-PI*.5,PI,.63,-2.41]:
		player.yaw=yaw
		var body=Basis(Vector3.UP,yaw)
		var front=body*Vector3.FORWARD
		var right=body*Vector3.RIGHT
		for test in [[front,"直行",Vector2.UP],[right,"右转",Vector2.RIGHT],[-right,"左转",Vector2.LEFT],[-front,"回头",Vector2.DOWN]]:
			var direction=Bearing.planar(test[0],yaw)
			check(direction.is_equal_approx(test[2]),"body to HUD: "+test[1])
			dial.lead(player,"door",here+test[0]*8,9.7,"")
			check(dial.mode=="walk" and dial.turn==test[1] and dial.readout.visible and dial.needle.visible==(test[1]!="直行"),"dial: "+test[1])
		for pitch in [-1.22,0.,1.22]:
			camera.global_basis=body*Basis(Vector3.RIGHT,pitch)
			for high in [-2.,.6,5.]:
				marks.marker_labels.clear()
				marks.marker(here-front*8+Vector3.UP*high,"同伴",Color.WHITE,camera,Vector2.ZERO,"pin")
				var ring=marks.marker_shapes[0]
				var arrow=ring.get_child(0)
				check(arrow.visible and Vector2.from_angle(arrow.rotation).is_equal_approx(Vector2.DOWN) and ring.position.y>400,"behind never swings to the top")
			marks.marker_labels.clear()
			marks.marker(here+front*7+Vector3.UP*.6,"楼门",Color.WHITE,camera)
			var ahead=marks.marker_shapes[0]
			check(not ahead.get_child(0).visible and ahead.position.y>400,"level forward never requires looking up")
			check(("前方" in marks.marker_labels[0].text)==(pitch!=0.),"only clipped forward target needs a caption")
			for side in [-1,1]:
				marks.marker_labels.clear()
				marks.marker(here+right*side*7+Vector3.UP*.55,"远处",Color.WHITE,camera)
				var ring=marks.marker_shapes[0]
				var arrow=ring.get_child(0)
				check(arrow.visible and Vector2.from_angle(arrow.rotation).is_equal_approx(Vector2.RIGHT*side),"pitch cannot flip a lateral pin")
		camera.global_basis=body
		var corner=here+front*2.6
		for sign_x in [-1,1]:
			var way=PackedVector3Array([here,here+front*1.3,corner,corner+right*sign_x*3.])
			var instruction=Trail.next_turn(way)
			check(instruction==("2.6 m 后左转" if sign_x<0 else "2.6 m 后右转"),"walking distance and turn do not depend on the compass")
			check(Trail.next_turn(way.slice(2)).is_empty(),"no old turn after passing a corner")
		var straight={"path":PackedVector3Array([here,here+front*5,here+front*10]),"title":"后巷"}
		var trail=marks.trail
		trail.clear()
		trail.trace(marks,camera,straight,here,1)
		trail.place(marks,Instrument.FACE)
		check(trail.strokes.size()>=3 and trail.anchor.is_finite() and trail.badge.y<trail.anchor.y and trail.shows_total and trail.instruction=="剩余 10 m","steps follow a straight route under the footprint sign")
		var near=trail.strokes.front()
		var far=trail.strokes.back()
		check(near[1].y>far[1].y and near[0].distance_to(near[2])>far[0].distance_to(far[2]),"floor projection recedes in perspective")
		street.barrier=2.
		trail.clear()
		trail.trace(marks,camera,straight,here,1)
		check(trail.strokes.is_empty() and not trail.anchor.is_finite() and trail.badge.is_finite(),"a closed door blocks the floor trail but not the instruction")
		street.barrier=INF
		trail.clear()
		var bend=here+front*4
		var behind=here-front*4
		marks.marker_labels.clear()
		marks.guide_turn(camera,here,behind,PackedVector3Array([here,behind,behind+right*3]))
		check(marks.bend.y>400 and marks.bend_direction.is_equal_approx(Vector2.DOWN),"offscreen corner means turn around, not walk along the exit leg")
		marks.marker(behind,"后巷",Markers.AMBER,camera,Vector2.ZERO,"flag",false,Markers.Guide.BEYOND_TURN)
		check(marks.marker_labels.is_empty(),"no second edge arrow to an unseen endpoint")
		var prop=bend+Vector3.UP*1.5
		marks.marker(prop,"配电箱",Markers.AMBER,camera,Vector2.ZERO,"power",false,Markers.Guide.BEYOND_TURN)
		var badge=marks.marker_labels[0]
		check(badge.anchor.distance_to(camera.unproject_position(prop))<.01 and badge.badge.y<badge.anchor.y-30. and badge.text=="配电箱","final point has an exact tip and no false shortcut metres")
		var shallow=marks.steering_edge(Vector2.UP.rotated(.28))
		check(shallow.x>640 and shallow.x<900 and shallow.y>500,"slight right stays in the forward lane")
		for next in [front,right,-right]:
			var path=PackedVector3Array([here,bend,bend+next*3])
			var tangent=Markers.leg_tangent(path,here,bend)
			var ink=Markers.project_leg(camera,bend+Vector3.UP*.18,tangent)
			check(ink.dot(Bearing.planar(next,yaw))>.98,"painted chevrons follow the outgoing leg")
	# Genuine height guidance and deliberate overhead mounting retain
	# their own semantics rather than becoming false walking directions.
	dial.lead(player,"door",Vector3.INF,0,"楼上")
	check(dial.mode=="level" and not dial.readout.visible and dial.via.text=="楼上","other floor without a walkable leg")
	camera.global_basis=Basis.IDENTITY
	marks.marker_labels.clear()
	marks.marker(here+Vector3(0,3.4,-.7),"机位",Color.WHITE,camera)
	var high_arrow=marks.marker_shapes[0].get_child(0)
	check(high_arrow.visible and Vector2.from_angle(high_arrow.rotation).y<-.9,"nearby overhead target stays above")
	# Reproduce a pin at the train doorway as the completed-task receipt
	# expands beneath the compass, then closes. Neither the camera nor
	# the player's bearing has changed.
	var hud=Control.new()
	view.add_child(hud)
	hud.position=Vector2(36,32); hud.size=Vector2(358,85)
	var fixed=Markers.new()
	fixed.set_process(false)
	fixed.hide()
	fixed.size=marks.size; fixed.chapter=marks.chapter
	view.add_child(fixed)
	var point=camera.project_position(Vector2(67,159),1.25)
	for lines in [0,1,3,0]:
		hud.size.y=85+lines*58
		fixed.marker_labels.clear()
		fixed.reserve_panel(hud)
		for i in 4:
			fixed.marker(point,"同伴 "+str(i),Color.SKY_BLUE,camera,Vector2.ZERO,"pin")
			var badge=fixed.marker_labels[i]
			var icon=fixed.marker_shapes[i]
			check(not badge.bounds.intersects(hud.get_global_rect()),"pin clears dial, route and receipt")
			check(badge.bounds.encloses(Rect2(icon.position-Vector2.ONE*14,Vector2.ONE*28)) and badge.bounds.end.y<fixed.size.y-110,"plate includes glyph and stays on screen")
			for j in i: check(not badge.bounds.intersects(fixed.marker_labels[j].bounds),"independent pins at the same location")
			if i==0 and lines==0: check(icon.position.distance_to(Vector2(67,159))<.01,"receipt clears without permanent empty space")
	hud.hide(); fixed.reserve_panel(hud)
	check(not fixed.reserved.has_area(),"hidden dial gives screen back")
	hud.show(); fixed.reserve_panel(hud)
	fixed.marker_labels.clear()
	fixed.marker(point,"家门",Markers.AMBER,camera)
	var shifted=fixed.marker_labels[0]
	check(not shifted.bounds.intersects(fixed.reserved) and shifted.anchor.distance_to(Vector2(67,159))<.01,"moving the caption around the panel never moves the physical tip")
	fixed.free()
	dial.free(); marks.free(); view.free()
	print("ROUTE_BEARING ",checks," checks; failures=",failures)
	quit(1 if failures>0 else 0)
