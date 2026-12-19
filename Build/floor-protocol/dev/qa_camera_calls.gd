extends "res://dev/qa_five_day_continuous.gd"
## D2-01 with the real courier, actual grey box and original pair of cameras.
## The hand-off runs normally. No inventory writes or scene overrides.
var quiet=["living","south","west","elevator"]
var verified=false

func sockets_off(names: Array) -> bool:
	for site in names:
		var tag="camera_"+site
		var target=c.targets.get(tag)
		if not check(target is Area3D and target.collision_layer==0 and c.actions.hints(tag).is_empty() and c.five_day.preparation.surveillance.hint(tag).is_empty(),"nothing to use at "+tag): return false
	return true

func route():
	if not check(c.public.five_day.event=="D2-01" and not c.public.five_day.done.has("receive") and c.public.cameras.is_empty() and int(c.public.supplies.camera)==0,"no parcel in hand at dawn"): return
	if not sockets_off(quiet+["entry","backyard"]): return
	await super.route()
	check(verified and c.public.five_day.event=="D2-02","both lenses live on departure for laundry")

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if not await super.physical(task_id,move_to_station): return false
	if task_id=="receive":
		await step(5)
		if not check(c.targets.camera_entry.collision_layer!=0 and c.targets.camera_backyard.collision_layer!=0 and int(c.public.supplies.camera)==2,"grey box gives exactly two work positions"): return false
		if not sockets_off(quiet): return false
	if task_id not in ["entry_camera","side_camera"]: return true
	var front=task_id=="entry_camera"
	var site="entry" if front else "backyard"
	var tag="camera_"+site
	var socket=c.targets[tag]
	await aim(socket); await step(12)
	var frame=c.prompt.text
	print("FITTED ",tag," aim=",c.aim()," ",frame)
	if not check(c.aim()==tag and "查看监控" in frame and ("拆回" in frame)!=front and "安装摄像头" not in frame,"controls match that lens: "+tag): return false
	await capture_endpoint(site+"-controls")
	if front:
		dispatched_key(KEY_E); dispatched_key(KEY_E,false); await step(10)
		return check(c.public.cameras.has("entry") and int(c.public.supplies.camera)==1 and not game.ui_block,"fixed front lens cannot be removed by a second E")
	var stamp=c.public.five_day.done.duplicate(true)
	var before=c.public.cameras.entry.duplicate(true)
	dispatched_key(KEY_E); dispatched_key(KEY_E,false); await step(12)
	if not check(not c.public.cameras.has(site) and c.public.cameras.has("entry") and int(c.public.supplies.camera)==1 and "拆回" not in c.prompt.text,"detachable unit back in the bag"): return false
	for i in 2:
		if c.camera_install.key==tag: break
		dispatched_key(KEY_E); dispatched_key(KEY_E,false); await step(34)
	if not check(c.camera_install.key==tag,"put the same unit back in the original preview"): return false
	dispatched_key(KEY_ENTER); dispatched_key(KEY_ENTER,false); await step(25)
	if not check(int(c.public.supplies.camera)==0 and c.public.cameras.has("backyard") and c.public.cameras.entry.installed_at==before.installed_at and c.public.five_day.done==stamp,"two units, no duplication and no repeated task"): return false
	dispatched_key(KEY_R); dispatched_key(KEY_R,false); await step(29)
	if not check(c.handbook.page=="monitor" and c.channel==site and is_instance_valid(c.camera_view) and c.camera_view==c.optical_views[site],"R goes directly to the selected feed"): return false
	await capture_endpoint("backyard-live")
	key(KEY_TAB); key(KEY_TAB,false); await step(18)
	verified=not game.ui_block
	return verified
