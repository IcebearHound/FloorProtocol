extends RefCounted
var c
var key=""
var angle=0.0
var preview: Camera3D
var hint: Label
func calibrated_entry() -> bool: return c.five_day.enabled() and (key=="camera_entry" or key.trim_prefix("camera_") in c.five_day.preparation.surveillance.SITES)
func begin(station: String):
	if not c.targets.has(station) or c.game.local_player.downed: return
	if not preload("res://scripts/campaign/physical_items.gd").held(c,c.game.local_player.peer_id,"camera"):
		c.message("先从背包选中摄像头，拿出后对准安装处按 E。"); return
	if int(c.public.supplies.get("camera",0))<1: c.message("没有备用摄像头，请先在团队购物车订购。"); return
	key=station; angle=0; c.game.ui_block=true; c.game.pointer.suspend()
	preview=Camera3D.new(); preview.fov=78; preview.near=.03; preview.environment=c.environment; c.add_child(preview); preview.current=true
	if c.five_day.enabled() and key=="camera_yard": preview.fov=95
	hint=Label.new(); hint.position=Vector2(400,690); hint.size=Vector2(640,90); hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; hint.add_theme_font_size_override("font_size",23); c.ui.add_child(hint)
	refresh()
func refresh():
	var view=c.Layout.camera_views(c).get(key.trim_prefix("camera_"),[])
	if view.is_empty(): cancel(); return
	preview.global_position=view[0]; preview.look_at(view[0]+(view[1]-view[0]).rotated(Vector3.UP,deg_to_rad(angle)))
	hint.text="安装角度 %s°\nQ / E 旋转 · Enter 确认安装 · Esc 取消"%roundi(angle)
	if calibrated_entry(): hint.text="门前广角位 · 已校准共同来路与门廊\nEnter 确认安装 · Esc 取消"
	if calibrated_entry() and key!="camera_entry": hint.text="已校准门前与通道 · 检查实际画面\nEnter 安装 · Esc 取消"
func input(event: InputEvent) -> bool:
	if key.is_empty(): return false
	if not c.active or c.failure or c.game.local_player.downed: cancel(); return true
	if event is InputEventKey and event.pressed:
		var code=event.physical_keycode if event.physical_keycode else event.keycode
		if code in [KEY_Q,KEY_E] and not calibrated_entry(): angle=wrapf(angle+(-5 if code==KEY_Q else 5),-180,180); refresh()
		elif code==KEY_ENTER and not event.echo:
			var station=key; var yaw=str(angle); cancel(); c.request("install_angle",yaw,station)
		elif code==KEY_ESCAPE: cancel()
	return true
func cancel():
	if key.is_empty(): return
	key=""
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
	if not physical.held(c,id,"camera") or not physical.aimed(actor,c.targets[station],4.6): return
	if not c.Reach.accessible(c.game.players[id],c.targets[station]): return
	var camera_key=station.trim_prefix("camera_")
	if c.model.data.cameras.has(camera_key): c.send_message(id,"队友已在这里安装摄像头。"); return
	if c.five_day.enabled():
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
