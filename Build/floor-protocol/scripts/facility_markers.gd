extends "res://scripts/campaign/world_markers.gd"
## The campaign screen is retired at the lift. Both 07 shifts keep their
## own dial and task selection; only the projected ink comes from Huaiyin.
const Fault=preload("res://scripts/campaign/safe07_fault.gd")

func available() -> bool:
	if not is_instance_valid(chapter) or chapter.active: return false
	var g=chapter.game
	var guide=g.guidance
	if not guide.campaign_facility() and not guide.ShiftLog.standalone(g): return false
	if not g.hud.canvas.visible or g.pointer.blocked() or g.field_devices.pulling(): return false
	var p=g.local_player
	if not is_instance_valid(p) or p.downed or p.hidden or p.task_hold or p.lift_riding or p.traversing: return false
	var s=g.state
	if s.get("grip",{}).get(p.peer_id,0.)>0. or g.director.Car.aboard(s,p): return false
	if guide.Passage.lane(s,p)>=0 or guide.Levels.private_floor(p.position): return false
	if g.world.depth and g.world.depth.caught(s,p): return false
	if Fault.quiet(s) and guide.manual_target.is_empty() and guide.selected not in ["rescue","medical_station"]: return false
	return not guide.selected.is_empty()

func update_guides(camera: Camera3D):
	var g=chapter.game
	var p=g.local_player
	if not camera or camera!=p.camera: return
	var guide=g.guidance
	var job=guide.current()
	if job.is_empty(): return
	var turns=guide.turns
	var gate=turns.threshold if guide.routed else ""
	var key=gate if not gate.is_empty() else job.key
	var mark=guide.destination(key)
	if mark.is_empty() or p.hold_key==key: return
	var dispatch=key=="exit" and g.director.Car.called(g.state)
	var station: Vector3=g.director.Car.DEST if dispatch else mark.position
	if guide.Levels.private_floor(station): return
	var here: Vector3=p.global_position
	if not dispatch and here.distance_squared_to(station)<21.16:
		if mark.has("pickup"):
			if g.ground.target(p)==mark.pickup: return
		elif p.aim_target()==key: return

	# The dial and clock are docked to the real viewport corners. The
	# prompt, on the other hand, lives in the centred 1440 x 900 frame.
	var ratio: Vector2=g.hud.canvas.scale
	reserved=Rect2(Vector2.ZERO,Vector2(530,202)*ratio)
	overlays.append(Rect2(Vector2(size.x-320.*ratio.x,0),Vector2(320,160)*ratio))
	var prompt=Lanes.bounds(self,g.hud.interaction_indicator)
	if prompt.has_area(): overlays.append(prompt.grow(10.))
	overlays.append(Rect2(size*.5-Vector2(28,28),Vector2(56,56)))
	var title=str(job.label).trim_prefix("可选 · ").trim_prefix("紧急 · ")
	if not gate.is_empty(): title=turns.passage
	elif dispatch: title="进入轿厢" if g.state.elapsed>=g.state.elevator_ready_at else "等候电梯"
	var path: PackedVector3Array=turns.walk if guide.routed else PackedVector3Array()
	var staged=not path.is_empty() and not turns.steps.is_empty() and path[-1]!=turns.steps[-1]
	var route={"path":path,"title":title,"caption":title,"staged":staged}
	trail.trace(self,camera,route,here,next_leg(path,here))
	if turns.turning and not path.is_empty() and not trail.badge.is_finite():
		guide_turn(camera,here,path[-1],path)
	# A stair is a leg, never a task pin through the floor. At a closed
	# shutter point to its actual control until the compass releases it.
	var same_floor=guide.Levels.number(here)==guide.Levels.number(station)
	if same_floor and (dispatch or guide.can_aim(p.position,key)):
		var ink=Color("ff8063") if key=="rescue" else AMBER
		var kind="door" if not gate.is_empty() else Signs.symbol(key)
		var mode=Guide.BEYOND_TURN if trail.badge.is_finite() or bend.is_finite() else Guide.DIRECT
		marker(station,title,ink,camera,Vector2.ZERO,kind,not guide.routed,mode)
	trail.place(self)
