extends "res://scripts/campaign/field_face.gd"
## An optical insert into the same world. The camera follows the door;
## no duplicate document rows or echo of the player's choice.
var reader
var station: String
var camera: Camera3D
var clock=0.
var inspect=0.
var excerpt: Control

func open(owner,source: String):
	optics(owner,source)
	var task=owner.w.interaction.primary(station)
	if not task.is_empty():
		var b=action(KEY_E,reader.verb(task.id),submit.bind(task))
		c.field_panel.keys[KEY_1]=b
	if station in ["five_evac_receiver","five_evac_terminal","five_evac_train"]: show_copy()
	set_process(station in ["five_evac_train","five_evac_receiver"])

func show_copy():
	if not c.public.evidence.has("five_dawn_broadcast"): return
	var record=c.public.five_day.world.evacuation.sources.radio
	excerpt=preload("res://scripts/campaign/dispatch_copy.gd").new()
	excerpt.setup(record,station)
	dock.add_child(excerpt)
	dock.move_child(excerpt,-2)

func optics(owner,source: String,split: bool=false):
	station=source; reader=owner.transfer
	mount(owner.c,408)
	var frame=SubViewportContainer.new()
	add_child(frame); frame.stretch=true; frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	frame.mouse_filter=MOUSE_FILTER_IGNORE
	var feed=SubViewport.new()
	frame.add_child(feed)
	feed.world_3d=c.game.get_world_3d(); feed.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	camera=Camera3D.new(); feed.add_child(camera)
	camera.near=.031; camera.far=30.
	camera.current=true
	if split: frame.anchor_right=.45
	frame_camera()

func frame_camera():
	if not reader.shots.has(station): return
	var pose=reader.shots[station]
	var root=reader.train_tag if station=="five_evac_train" else reader.e.counter
	camera.global_position=root.to_global(pose[0])
	camera.look_at(root.to_global(pose[1]))
	camera.fov=pose[2]
	# Keep the blue register beside the physical pass, easing forward
	# only after the attendant has lifted his hand.
	if station=="five_evac_receiver" and inspect>0.:
		var pass_id=reader.e.receiver.credential
		if not is_instance_valid(pass_id): return
		var aim=pass_id.global_position
		var ledger=reader.badge.global_position
		var t=smoothstep(0.,1.,inspect)
		var middle=aim.lerp(ledger,.47)+Vector3(.0,-.031,.0)
		var where=root.to_local(middle)+Vector3(.03,.038,0)
		where.z=maxf(root.to_local(aim).z,root.to_local(ledger).z)+.81
		where=root.to_global(where)
		camera.global_position=camera.global_position.lerp(where,t)
		camera.look_at(root.to_global(pose[1]).lerp(middle,t))
		camera.fov=lerpf(pose[2],30.,t)

func submit(task: Dictionary):
	c.close_panel()
	if not is_instance_valid(reader) or not reader.on_site(): return
	if reader.e.w.interaction.primary(station).get("id","")==task.id: reader.use(task)

func _process(delta: float):
	if not is_instance_valid(reader) or not is_visible_in_tree(): return
	if station=="five_evac_receiver":
		var card=reader.e.receiver.card
		if not is_instance_valid(card): return
		inspect=move_toward(inspect,1. if card.is_visible_in_tree() else 0.,delta*2.6)
		frame_camera()
	elif station=="five_evac_train":
		frame_camera()
		if not c.paused and clock<=0.:
			c.request("five_evac_observe","plate",""); clock=.22
		clock-=delta
