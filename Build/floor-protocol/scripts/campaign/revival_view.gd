extends RefCounted
var devices={}
func build(p):
	# Keep the actor action, but do not fabricate a device from primitive meshes.
	# The indexed medical pack contains no confirmed AED model (ASSET_AUDIT_V090).
	var n=Node3D.new(); n.name="RevivalAction"; n.set_meta("missing_asset","defibrillator"); p.add_child(n)
	devices[p.peer_id]={"root":n,"action":0.0}; return devices[p.peer_id]
func tick(c,delta: float):
	for id in devices.keys():
		if not c.game.players.has(id) or not is_instance_valid(devices[id].root): devices.erase(id)
	for p in c.game.players.values():
		var patient=c.game.players.get(p.revive_target)
		if not devices.has(p.peer_id) and not patient: continue
		var d=devices.get(p.peer_id,{})
		if d.is_empty(): d=build(p)
		d.root.visible=is_instance_valid(patient) and p.held_item.shows("revival")
		if not d.root.visible: continue
		d.root.global_position=p.position+Vector3(.25,.12,-.55).rotated(Vector3.UP,p.yaw if p.local else p.target_yaw)
		d.action-=delta
		if d.action<=0: p.avatar.play_action("aid",1); d.action=1
func reset():
	for d in devices.values():
		if is_instance_valid(d.root): d.root.queue_free()
	devices.clear()
