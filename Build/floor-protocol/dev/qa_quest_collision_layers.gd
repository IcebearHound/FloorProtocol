extends SceneTree
## Native physics fixture only; no authored game models/scenes are replaced.
class Context extends RefCounted:
	const State=preload("res://scripts/campaign/campaign_state.gd")
	const Rules=preload("res://scripts/campaign/five_day_rules.gd")
	var paused=false
	var failure=false
	var public={"stage":"home","day":1,"total_time":0.0,"neighbor_jobs":{},"five_day":{"event":"D1-02","world":{"preparation":{}},"holds":{},"done":{}}}
	var map: Node3D
	var targets={}
var fixture: Node3D
var checks=0
var failures=[]
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks+=1
	if not ok: failures.append(label); print("FAIL ",label)
func shape(parent: Node3D):
	var collision=CollisionShape3D.new(); collision.shape=BoxShape3D.new(); parent.add_child(collision)
func solid(parent: Node3D) -> StaticBody3D:
	var body=StaticBody3D.new(); parent.add_child(body); shape(body); return body
func area(parent: Node3D) -> Area3D:
	var target=Area3D.new(); target.name="Action"; target.collision_layer=4; target.collision_mask=0; parent.add_child(target); target.position.z=3; shape(target); return target
func hit(object: CollisionObject3D,areas: bool=false) -> bool:
	await physics_frame; await physics_frame
	var query=PhysicsRayQueryParameters3D.create(object.global_position+Vector3(0,0,-1.5),object.global_position+Vector3(0,0,1.5),4 if areas else 1)
	query.collide_with_areas=areas; query.collide_with_bodies=not areas
	var result=object.get_world_3d().direct_space_state.intersect_ray(query)
	return not result.is_empty() and result.collider==object
func job(parent: Node3D,key: String,step: int,x: float,mode: String="hide") -> Dictionary:
	var node=Node3D.new(); parent.add_child(node); node.position.x=x
	node.set_meta("job",key); node.set_meta("step",step); node.set_meta("completion",mode); node.set_meta("shelved",Vector3(0,2,0))
	var prop=Node3D.new(); prop.name="Prop"; node.add_child(prop); var body=solid(prop)
	var action=area(node); var complete=Label3D.new(); complete.name="Complete"; node.add_child(complete)
	return {"node":node,"prop":prop,"body":body,"action":action,"complete":complete}
func run():
	var tag=""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--report-tag="): tag=argument.trim_prefix("--report-tag=")
	if tag.is_empty(): push_error("Use a unique report tag"); quit(1); return
	var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if dir.is_empty(): dir="user://"
	var output=dir.path_join("quest-layer-"+tag+".json")
	if FileAccess.file_exists(output): push_error("Preserve quest-layer evidence"); quit(1); return
	fixture=Node3D.new(); root.add_child(fixture)
	var c=Context.new(); c.map=fixture
	var jobs=Node3D.new(); jobs.name="NeighborhoodJobs"; fixture.add_child(jobs)
	var cleaning=job(jobs,"cleaning",0,0); var stock=job(jobs,"stock",0,8,"shelve")
	var washing=[]
	for index in 3: washing.append(job(jobs,"laundry",index,16+index*8))
	var household=preload("res://scripts/campaign/household_view.gd").new(); household.chapter=c
	household.update_jobs()
	check(not await hit(cleaning.body) and not await hit(cleaning.action,true),"unaccepted job has no body or interaction ray")
	c.public.neighbor_jobs.cleaning={"accepted":true,"completed":[]}; household.update_jobs()
	check(await hit(cleaning.body) and await hit(cleaning.action,true),"accepting job immediately activates original body and action")
	check(cleaning.body.get_meta("quest_layer")==1 and cleaning.action.get_meta("quest_layer")==4,"original quest layers retained as metadata")
	c.public.neighbor_jobs.cleaning.completed=[0]; household.update_jobs()
	check(not cleaning.prop.visible and await hit(cleaning.body) and not await hit(cleaning.action,true),"completed hide job preserves legacy body and removes interaction")
	for repeat in 64: household.update_jobs()
	check(cleaning.body.collision_layer==1 and cleaning.action.collision_layer==0,"completed job remains settled on repeated updates")
	c.public.neighbor_jobs.cleaning.accepted=false; household.update_jobs()
	check(not await hit(cleaning.body) and not await hit(cleaning.action,true),"withdrawn job releases both physical and interaction layers")
	c.public.neighbor_jobs.stock={"accepted":true,"completed":[]}; household.update_jobs()
	check(stock.prop.position==Vector3.ZERO and await hit(stock.body) and await hit(stock.action,true),"shelved job starts at original pose and remains usable")
	c.public.neighbor_jobs.stock.completed=[0]; household.update_jobs()
	check(stock.prop.position==Vector3(0,2,0) and await hit(stock.body) and not await hit(stock.action,true),"completion moves original shelved prop and removes action")
	c.public.neighbor_jobs.laundry={"accepted":true,"completed":[],"ready_at":20.0}; household.update_jobs()
	for index in 3: check(await hit(washing[index].action,true)==(index==0),"laundry initial action step "+str(index))
	c.public.neighbor_jobs.laundry.completed=[0]; household.update_jobs()
	for index in 3: check(await hit(washing[index].action,true)==(index==1),"laundry next action step "+str(index))
	c.public.neighbor_jobs.laundry.completed=[0,1]; household.update_jobs()
	for index in 3: check(await hit(washing[index].action,true)==(index==2),"laundry return action step "+str(index))
	check(washing[1].complete.visible and washing[1].complete.text=="清洗 20 秒","laundry countdown remains current")
	c.public.total_time=1.1; household.update_jobs()
	check(washing[1].complete.text=="清洗 19 秒","laundry visibly counts down without a job revision")
	c.public.total_time=21.0; household.update_jobs()
	check(washing[1].complete.text=="清洗完成 · E 取回","laundry ready text updates without changing physics rules")
	c.public.day=3; household.update_jobs()
	for row in washing: check(not await hit(row.action,true) and await hit(row.body),"closed service retains original physical prop but no action")
	c.public.day=1; household.update_jobs()
	check(await hit(washing[2].action,true),"service reactivation restores the same next interaction")
	c.public.neighbor_jobs.laundry.completed.pop_back(); household.update_jobs()
	check(await hit(washing[1].action,true) and not await hit(washing[2].action,true),"in-place job edits update the active step")
	cleaning.node.free()
	cleaning=job(jobs,"cleaning",0,0)
	household.update_jobs()
	check(not await hit(cleaning.body) and not await hit(cleaning.action,true),"replacement props on the same map get their initial inactive layers")
	var boarding=preload("res://scripts/campaign/five_day_boarding.gd").new(); boarding.c=c
	boarding.props=Node3D.new(); fixture.add_child(boarding.props)
	for index in boarding.TASKS.size():
		var target=area(boarding.props); target.position.x=64+index*8; c.targets["five_board_"+boarding.TASKS[index]]=target
	boarding.w=c
	var boards=preload("res://scripts/campaign/folding_screen.gd").new()
	boarding.props.add_child(boards)
	boards.setup(AABB(Vector3(63.,0.,-8.),Vector3(2.,1.20,.01)),Vector3.BACK,0)
	var board_bodies=boards.rows.map(func(row): return row.get_child(1))
	boarding.boards.west_front=boards
	var label=boarding.Release.new()
	boarding.props.add_child(label)
	label.fit(boards,"west_front",1)
	boarding.labels.west_front=label
	boarding.visuals()
	check(board_bodies.all(func(body): return body.collision_layer==0 and not body.get_parent().visible),"unstarted boards are hidden and nonblocking")
	check(not await hit(board_bodies[0]) and not await hit(c.targets.five_board_west_front,true),"unstarted boarding has no physical or interaction ray")
	c.public.five_day.event="D4-02"; c.public.five_day.world.preparation.boarding={}; boarding.visuals()
	check(await hit(c.targets.five_board_west_front,true) and label.visible,"boarding work points activate at the original event")
	c.public.five_day.holds.board_west_front={"progress":.38*c.Rules.boarding_seconds(c.public.five_day)}; boarding.visuals()
	check(boards.rows.filter(func(node): return node.visible).size()==2 and not await hit(board_bodies[0]),"partial work shows original plank count without premature blocking")
	c.public.five_day.world.preparation.boarding.west_front=true; boarding.visuals()
	check(board_bodies.all(func(body): return body.collision_layer==1 and body.get_parent().visible) and await hit(board_bodies[0]),"completed original boards activate physical protection")
	c.public.five_day.event="D4-03"; boarding.visuals()
	check(await hit(board_bodies[0]) and not await hit(c.targets.five_board_west_front,true) and not label.visible,"later event preserves boards but disables work points")
	for repeat in 64: boarding.visuals()
	check(board_bodies.all(func(body): return body.collision_layer==1),"board protection stays settled across repeated presentation")
	c.public.five_day.world.preparation.boarding={}; c.public.five_day.holds={}; boarding.visuals()
	check(not await hit(board_bodies[0]) and board_bodies.all(func(body): return not body.get_parent().visible),"restored unboarded state leaves no hidden barrier")
	var report={"checks":checks,"failures":failures,"scope":"Native body/Area ray queries using actual household update_jobs and boarding visuals. Fixture collision boxes test masks only and do not replace authored game assets. Covers acceptance/completion/withdrawal, shelving, laundry step/timer, service suspension/reactivation, boarding partial/full/later-event/reset."}
	FileAccess.open(output,FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("QUEST_COLLISION_LAYERS ",checks," checks; failures=",JSON.stringify(failures))
	household.chapter=null; household.free(); boarding.c=null; c.targets.clear(); c.map=null; fixture.free()
	quit(0 if failures.is_empty() else 1)
