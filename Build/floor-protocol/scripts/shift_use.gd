extends RefCounted
## Standalone 07 shift only. A missing primary verb says nothing about
## equipping, dropping or passing the physical item to someone else.

static func count(p,key: String) -> int:
	if key=="tool": return p.tool_charges
	if key=="detector": return 1 if p.detector else 0
	return int(p.supplies.get(key,0))

static func verb(p,key: String) -> String:
	if key not in ["battery","aid","lure","tool","detector","terminal","badge","flashlight"]: return ""
	if count(p,key)<=0 or p.get("hidden") or p.get("captured") or p.get("downed") or p.get("revive_target") or p.get("monitor"): return ""
	var s: Dictionary=p.game.state if p.get("game")!=null else {}
	if p.get("death_until") and p.death_until>s.get("elapsed",0.): return ""
	var bag=p.inventory
	# These two are local actions, not uses of a consumable.
	if key=="terminal": return "看监控" if p.battery>0 else ""
	if key=="badge": return "" if p.get("badge") else "出示"
	# The bag itself may be opening. It does not cancel an earlier action.
	var busy=s.get("elapsed",0.)<bag.get("action_until",0.) if bag is Dictionary else bag.busy(p)
	var action=bag.get("action") if busy else ""
	if key=="flashlight":
		if bag.equipped!="flashlight" or p.get("badge") or s.get("case_carrier",0)==p.peer_id: return ""
		if action in ["battery","aid","lure","tool","scan"]: return ""
		return "关灯" if p.flashlight else "开灯"
	if busy and action!="bag": return ""
	match key:
		"battery": return "换电池" if p.battery<=85. else ""
		"aid": return "急救" if p.exposure>=10. else ""
		"lure": return "" if s.get("noise_at",0.)>0. or s.get("noise_active",false) else "放诱饵"
		"detector": return "扫描" if p.emf_until<=0. and p.battery>=5. else ""
		"tool":
			# Do not turn the security flash into a free monster detector.
			# The host resolves actual hits and only spends a charge on a hit.
			if p.role==1: return "驱散"
			return "补电" if p.battery<100. else ""
	return ""
