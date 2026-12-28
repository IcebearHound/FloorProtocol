extends RefCounted
## A vote belongs to the current roster, never to a save slot. A late
## second click on 'support' must not wake a world that just stopped.
const Caps=preload("res://scripts/pad_caps.gd")

static func act(c,id: int,verb: String):
	if not c.game.authority or c.game.practice or not c.active or c.failure or not c.game.players.has(id): return
	if c.paused:
		if verb not in ["resume",""]: return
		c.paused=false
		c.votes.clear()
	elif verb=="withdraw":
		if not c.votes.erase(id): return
	elif verb in ["support",""]:
		if c.votes.has(id): return
		c.votes[id]=true
		if c.game.players.keys().all(func(peer): return c.votes.has(peer)):
			c.paused=true
			c.votes.clear()
	else: return
	c.sync_state()

static func count(c) -> int:
	if c.game.authority: return c.votes.size()
	return c.public.get("pause_hands",[]).size()

static func cast(c) -> bool:
	var peer=c.game.multiplayer.get_unique_id()
	if c.game.authority: return c.votes.has(peer)
	return c.public.get("pause_hands",[]).has(peer)

static func button(c) -> String:
	if c.paused: return "恢复世界"
	if cast(c): return "撤回投票"
	return "同意暂停" if count(c)>0 else "全体暂停投票"

static func stream(c) -> String:
	if c.game.practice: return "\n世界已暂停" if c.paused else ""
	var n=count(c)
	if not c.paused and n==0: return ""
	var cap="Menu" if Caps.active else "Esc"
	if c.paused: return "\n世界已暂停  ·  "+cap+" 查看"
	return "\n暂停 %d/%d  ·  %s %s"%[n,c.game.players.size(),cap,"查看" if cast(c) else "投票"]

static func submit(c,shown: String):
	# Act only on the verb visible on this player's copy of the ticket.
	if c.modal_key!="pause" or shown!=button(c): return
	c.request("pause_vote","resume" if c.paused else "withdraw" if cast(c) else "support","pause")
