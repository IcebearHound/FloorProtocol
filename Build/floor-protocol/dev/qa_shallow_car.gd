extends "res://dev/qa_maintenance.gd"
## Sample the actual skeleton, not the item's transform. An actor in front
## of a shutter can look convincing in a portrait but lose a foot at entry.
var lift
var sample={}

func after_hands():
	if not lift.visitor.is_empty(): sample=bones()

func bones() -> Dictionary:
	var hands=lift.visitor.hands
	var out={}
	for key in ["left_foot","right_foot","head","left_hand","right_hand"]:
		if hands.joints.has(key): out[key]=lift.to_local(hands.pose(hands.joints[key]).origin)
	return out

func at(t: float,shot: String):
	var arrival=game.state.get("intake_arrival",{})
	# Time the original handoff after the live party has left the cabin.
	game.state.elapsed=float(arrival.get("trip_at",lift.JAM))-lift.JAM+t
	for i in 4: await process_frame
	if not shot.is_empty(): await floor_test.shot(shot)

func drill():
	p=game.local_player
	lift=c.facility_story.landing
	if not check(game.guidance.campaign_facility() and is_instance_valid(p) and c.public.evidence.has("morning_return"),"morning return with a registered face"): return
	game.set_physics_process(false); p.set_physics_process(false)
	game.director.automatic=false; game.monsters.automatic=false
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	var from=p.position
	await at(.43,"arrival")
	if not check(not lift.visitor.is_empty() and lift.visitor.body.appearance==p.avatar.appearance,"local face behind both doors"): return
	floor_test.pose(Vector3(.08,0,17.),Vector3(0,1.,19.68))
	lift.visitor.hands.modification_processed.connect(after_hands)
	var feet=PackedVector3Array()
	var wrists=[]
	for t in [.52,1.4,1.79]:
		await at(t,"inspect-"+str(roundi(t*100)))
		var row=sample
		print("POSE ",t," ",row)
		if not check(row.size()==5,"two ankles, two wrists and a head"): return
		wrists.append(row.left_hand.y)
		check(absf(row.left_foot.y-row.right_foot.y)<.033,"both feet planted during the handoff")
		var depth=minf(row.left_foot.z,row.right_foot.z)
		check(not lift.backing.visible or depth>lift.backing.position.z+.14,"neither ankle cut by the retractable cover")
		check(maxf(row.left_hand.z,row.right_hand.z)<-.05 and lift.to_local(lift.visitor.item.global_position).z<-.13,"hands and meal stay clear of the closing door")
		check(lift.stop.collision_layer!=0 and not game.ui_block,"the real collision and camera are live")
		if feet.is_empty(): feet.append_array(PackedVector3Array([row.left_foot,row.right_foot]))
		else: check(row.left_foot.distance_to(feet[0])<.022 and row.right_foot.distance_to(feet[1])<.022,"no skating as the head turns")
	check(wrists[1]-wrists[0]>.14,"rendered palms actually raise the stamped object")
	floor_test.pose(Vector3(.76,0,17.),Vector3(0,1.51,19.6))
	await at(1.82,"glance")
	var left=lift.visitor.hands.head_yaw
	floor_test.pose(Vector3(-.76,0,17.),Vector3(0,1.51,19.6))
	await at(1.84,"")
	check(lift.visitor.hands.head_yaw-left>.33,"the neck tracks a sidestep without rotating the pelvis")
	floor_test.pose(from,Vector3(0,1.4,19.6))
	await at(lift.JAM+.31,"shut")
	var expected="联锁跳脱" if game.state.has("intake_arrival") else "电梯断电"
	check(lift.status==expected and lift.visitor.is_empty() and lift.backing.visible and not lift.inside.visible and lift.stop.collision_layer!=0,"a solid, sealed car after the echo")
