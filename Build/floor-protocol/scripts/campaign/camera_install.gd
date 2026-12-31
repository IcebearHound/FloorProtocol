extends RefCounted
var c
var key=""
var angle=0.0
var preview: Camera3D
var hint: Control
var fitting: Node3D
func calibrated_entry() -> bool: return c.five_day.enabled() and (key=="camera_entry" or key.trim_prefix("camera_") in c.five_day.preparation.surveillance.SITES)
func offer() -> String:
	var p=c.game.local_player
	if not is_instance_valid(p): return "需要备用摄像头"
	if not p.inventory.available("camera",p):
		if c.public.get("five_day",{}).get("event","")=="D2-01":
			var reason=preload("res://scripts/campaign/physical_items.gd").custody_hint(c.public,p.peer_id,"camera","摄像头")
			if not reason.is_empty(): return reason
		return "需要备用摄像头"
	return "[ E ] 拿出摄像头" if p.inventory.equipped!="camera" else "[ E ] 取景"

func begin(station: String):
	if not c.targets.has(station) or c.game.local_player.downed: return
	var p=c.game.local_player
	# Local preview uses the replicated bag, not a guest's empty host ledger.
	# perform() still checks the actual owner, aim, station and final stock.
	if not p.inventory.available("camera",p):
		c.message(offer()); return
	if p.inventory.equipped!="camera":
		c.campaign_inventory.equip("camera"); return
	if p.inventory.busy(p) or p.monitor or p.inventory.bag_open: return
	key=station; angle=0; c.game.ui_block=true; c.game.pointer.suspend()
	preview=Camera3D.new(); preview.fov=78; preview.near=.03; preview.environment=c.environment; c.add_child(preview); preview.current=true
	if c.five_day.enabled() and key=="camera_yard": preview.fov=95
	hint=preload("res://scripts/campaign/mount_finder.gd").new()
	c.ui.add_child(hint)
	refresh()
func refresh():
	var view=c.Layout.camera_views(c).get(key.trim_prefix("camera_"),[])
	if view.is_empty(): cancel(); return
	var target=c.targets[key]
	var normal=target.get_meta("surface_normal",Vector3.DOWN)
	var subject=view[0]+(view[1]-view[0]).rotated(Vector3.UP,deg_to_rad(angle))
	if not is_instance_valid(fitting):
		fitting=c.CameraMount.build(c.map,c.map.to_local(target.global_position),subject,normal)
		fitting.hide()
	else: c.CameraMount.aim(fitting,subject,normal)
	c.CameraMount.align_lens(preview,fitting,subject)
	hint.present(c.Layout.camera_label(key.trim_prefix("camera_")),calibrated_entry(),-angle,preview.fov)
func input(event: InputEvent) -> bool:
	if key.is_empty(): return false
	if not c.active or c.failure or c.game.local_player.downed: cancel(); return true
	var code=0
	if event is InputEventKey and event.pressed:
		code=event.physical_keycode if event.physical_keycode else event.keycode
		if event.echo and code not in [KEY_Q,KEY_E]: return true
	elif event is InputEventMouse: code=hint.pointer(event)
	if code in [KEY_Q,KEY_E] and not calibrated_entry():
		angle=wrapf(angle+(5 if code==KEY_Q else -5),-180,180); refresh()
	elif code in [KEY_ENTER,KEY_KP_ENTER]:
		var station=key; var yaw=str(angle); cancel(); c.request("install_angle",yaw,station)
	elif code==KEY_ESCAPE: cancel()
	return true
func cancel():
	if key.is_empty(): return
	key=""
	if is_instance_valid(fitting): fitting.queue_free()
	fitting=null
	if is_instance_valid(preview): preview.queue_free()
	if is_instance_valid(hint): hint.queue_free()
	preview=null; hint=null
	if is_instance_valid(c.game.local_player): c.game.local_player.camera.current=true
	c.game.ui_block=false; c.game.pointer.resume_from_ui()
func perform(id: int,value: String,station: String):
	var actor=c.game.players.get(id)
	if not is_instance_valid(actor) or actor.hidden or actor.captured or actor.traversing or actor.lift_riding: return
	if not station.begins_with("camera_") or not value.is_valid_float(): return
	var yaw=float(value)
	if not is_finite(yaw) or absf(yaw)>180 or not c.targets.has(station): return
	var physical=preload("res://scripts/campaign/physical_items.gd")
	if not physical.held(c,id,"camera") or not physical.aimed(actor,c.targets[station]): return
	if not c.Reach.accessible(c.game.players[id],c.targets[station]): return
	var camera_key=station.trim_prefix("camera_")
	if c.model.data.cameras.has(camera_key): c.send_message(id,"队友已在这里安装摄像头。"); return
	if c.five_day.enabled() and not preload("res://scripts/campaign/camera_calls.gd").refit(c.model.data,camera_key):
		if c.five_day.preparation.surveillance.install(id,camera_key): return
		var tasks=c.State.FiveDay.tasks(c.model.data,station)
		if tasks.is_empty(): return
		var who=c.five_day.request_context(id,station)
		if who.is_empty(): return
		c.five_day.finish_task(c.model.data.five_day.event,tasks[0].id,who)
		if c.model.data.cameras.has(camera_key):
			c.model.data.cameras[camera_key]["yaw"]=yaw; c.five_day.commit()
		return
	var response=c.model.act("install",camera_key,{"id":id,"station":station})
	if c.model.data.cameras.has(camera_key): c.model.data.cameras[camera_key]["yaw"]=yaw
	c.model.data.revision=int(c.model.data.get("revision",0))+1; c.public=c.model.public_view(); c.model.save_game(); c.sync_state(); c.send_message(id,response)
