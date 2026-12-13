extends "res://scripts/campaign/field_face.gd"
## An optical insert into the same world. The camera follows the door;
## no duplicate document rows or echo of the player's choice.
var reader
var station: String
var camera: Camera3D
var answer_button
var register_button
var line_label: Label
var connected=false
var clock=0.

func open(owner,source: String):
	station=source; reader=owner.transfer
	mount(owner.c,408)
	var frame=SubViewportContainer.new()
	add_child(frame); frame.stretch=true; frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	frame.mouse_filter=MOUSE_FILTER_IGNORE
	var feed=SubViewport.new()
	feed.size=Vector2i(806,408); frame.add_child(feed)
	feed.world_3d=c.game.get_world_3d(); feed.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	camera=Camera3D.new(); feed.add_child(camera)
	camera.near=.031; camera.far=30.
	camera.current=true
	frame_camera()
	var task=owner.w.interaction.primary(station)
	if station=="five_evac_phone":
		reader.line.play()
		line_label=c.label("正在回拨社区…",23)
		line_label.autowrap_mode=TextServer.AUTOWRAP_OFF
		line_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		line_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var strip=ColorRect.new(); add_child(strip)
		strip.color=Color("031411df")
		strip.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE); strip.offset_top=-74
		strip.add_child(line_label); line_label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		if not task.is_empty():
			answer_button=action(KEY_E,"核对口令",submit.bind(task))
			answer_button.disabled=true
			c.field_panel.keys[KEY_1]=answer_button
		var callback=c.public.five_day.world.evacuation.sources.callback
		var token=owner.identity(c.public,c.game.local_player.peer_id)
		if not callback.registry.has(token):
			register_button=action(KEY_Q,"补登记",operate.bind("five_evac_register","",""))
			register_button.disabled=true
	elif not task.is_empty():
		var b=action(KEY_E,reader.verb(task.id),submit.bind(task))
		c.field_panel.keys[KEY_1]=b
	set_process(station in ["five_evac_train","five_evac_phone"])

func frame_camera():
	if not reader.shots.has(station): return
	var pose=reader.shots[station]
	var root=reader.train_tag if station=="five_evac_train" else reader
	camera.global_position=root.to_global(pose[0])
	camera.look_at(root.to_global(pose[1]))
	camera.fov=pose[2]

func submit(task: Dictionary):
	c.close_panel()
	if not is_instance_valid(reader) or not reader.on_site(): return
	if reader.e.w.interaction.primary(station).get("id","")==task.id: reader.use(task)

func _process(delta: float):
	if not is_instance_valid(reader) or not is_visible_in_tree(): return
	if station=="five_evac_train":
		frame_camera()
		if not c.paused and clock<=0.:
			c.request("five_evac_observe","plate",""); clock=.22
		clock-=delta
	elif station=="five_evac_phone" and not connected and not c.paused:
		clock+=delta
		if clock<.89: return
		connected=true
		reader.line.stop()
		var reply=c.public.five_day.world.evacuation.sources.callback
		line_label.text="社区值守    「%s」      登记 %d 人"%[reply.answer,reply.registry.size()]
		if is_instance_valid(register_button): register_button.disabled=false
		if is_instance_valid(answer_button): answer_button.disabled=false

func _exit_tree():
	if station=="five_evac_phone" and is_instance_valid(reader): reader.line.stop()
