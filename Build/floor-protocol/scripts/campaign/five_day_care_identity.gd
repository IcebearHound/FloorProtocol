extends RefCounted
## Read-only visual identity. Host requests still use private member_tokens.
static func token(c,id: int,view: Dictionary={}) -> String:
	if not c.game.players.has(id): return ""
	var own=str(c.member_tokens.get(id,""))
	if own.length()==64: return own
	if c.game.get("authority")!=false: return ""
	var local=c.game.get("local_player")
	if is_instance_valid(local) and local.peer_id==id: return str(c.game.reconnect_token).sha256_text()
	var f=(c.public if view.is_empty() else view).get("five_day",{})
	var live=f.get("world",{}).get("medical_care",{}).get("rotation",{}).get("live",{})
	for stable in live:
		if int(live[stable])==id and str(stable).length()==64: return str(stable)
	return ""
