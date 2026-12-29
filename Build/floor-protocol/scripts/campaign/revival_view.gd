extends RefCounted
## Gameplay remains host driven. Both sets of hands use HeldPropFactory.
## This layer owns only the actors' aid gesture and the shared pulse display.
var strip
var motion={}

func tick(c,delta: float):
	for id in motion.keys():
		if not c.game.players.has(id): motion.erase(id)
	for p in c.game.players.values():
		if not p.revive_target:
			motion.erase(p.peer_id)
			continue
		motion[p.peer_id]=motion.get(p.peer_id,0.)-delta
		if motion[p.peer_id]<=0:
			p.avatar.play_action("offer",1)
			motion[p.peer_id]=1.

func present(c,p,show: bool):
	if not show or (not p.downed and not c.game.pointer.gameplay()):
		if is_instance_valid(strip): strip.clear()
		return
	if not is_instance_valid(strip):
		if not p.downed and c.game.players.size()<2: return
		var layer=CanvasLayer.new(); layer.name="EchoLine"; layer.layer=9
		c.add_child(layer)
		strip=preload("res://scripts/campaign/echo_strip.gd").new()
		layer.add_child(strip)
		strip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strip.present(c,p)

func busy() -> bool:
	return is_instance_valid(strip) and strip.visible and strip.mode in ["choice","active","down","wipe","watch","tune","recall"]

func reset():
	motion.clear()
	if is_instance_valid(strip): strip.clear()
