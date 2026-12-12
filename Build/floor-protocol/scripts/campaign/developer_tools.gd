extends RefCounted
## Local solo tools, never a client-authorized RPC or normal gameplay unlock.
var c
var teleport=preload("res://scripts/campaign/developer_teleport.gd").new()
func available() -> bool:
	return c.game.authority and c.game.practice and c.game.players.size()==1
func open():
	c.handbook.open("debug")

func travel(key: String):
	if not available(): return
	if not teleport.travel(c,key): open()

func act(key: String):
	if not available(): return
	var p=c.game.local_player
	match key:
		"fly": p.dev_flying=not p.dev_flying; p.velocity=Vector3.ZERO
		"noclip":
			p.dev_noclip=not p.dev_noclip
			if not p.dev_noclip:
				p.position=c.residential_space.restore_position(c,p.position,p.last_safe) if c.active else p.last_safe; p.velocity=Vector3.ZERO
		"speed": p.dev_speed=2.0 if p.dev_speed==1 else 4.0 if p.dev_speed==2 else 1.0
		"third": p.dev_third_person=not p.dev_third_person
		"home": travel("spawn"); return
		"jacob":
			var parent=c.map if c.active else c.game.world
			var existing=parent.get_node_or_null("DebugJacob")
			if existing: parent.remove_child(existing); existing.queue_free()
			else:
				var at=parent.to_local(p.global_position)+Vector3.FORWARD.rotated(Vector3.UP,p.yaw)*2.1
				var actor=load("res://scripts/asset_library.gd").new().place(parent,"neighborhood/jacob",at,1.82,1,p.yaw,false)
				actor.name="DebugJacob"; actor.set_meta("debug_only",true)
	open()

func reset():
	teleport.reset()
	if not is_instance_valid(c) or not is_instance_valid(c.game.local_player): return
	var p=c.game.local_player
	p.dev_flying=false; p.dev_noclip=false; p.dev_third_person=false; p.dev_speed=1.0; p.camera.position=Vector3(0,1.64,0)
