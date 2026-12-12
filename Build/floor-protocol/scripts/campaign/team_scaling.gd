extends RefCounted
## Revalidate current team requirements without consuming stock or rewinding chapters.
const Reserve=preload("res://scripts/campaign/five_day_reserve.gd")
static func update(data: Dictionary,ids: Array) -> bool:
	var online=ids.duplicate(); online.sort()
	var next={"players":online.size(),"online":online,"bread":online.size()*2,"water":online.size()*2}
	var changed=data.get("team_requirements",{})!=next
	data.team_requirements=next
	if not changed: return false
	var f=data.get("five_day",{}); var world=f.get("world",{})
	var preparation=world.get("preparation",{})
	if not preparation.get("sleep",{}).is_empty():
		preparation.sleep={}
		if data.has("sleep_scene"): data.sleep_scene.duration=0
	if f.get("event","") in ["D4-02","D4-04"]:
		var done=f.get("done",[])
		if Reserve.total(data,"bread")<next.bread: done.erase("food")
		if Reserve.total(data,"water")<next.water: done.erase("water")
		var stock=world.get("reserve",{}).get("goods",{})
		if int(stock.get("bread",0))<next.bread or int(stock.get("water",0))<next.water: done.erase("cache")
	# These are transient confirmations by peer, not durable task progress.
	if world.has("false_platform"): world.false_platform["votes"]={}
	for section in [data.get("flags",{}),world.get("evacuation",{})]:
		for key in ["votes","ready_peers","confirmed"]:
			var votes=section.get(key,{})
			if not votes is Dictionary: continue
			for id in votes.keys():
				if int(id) not in online: votes.erase(id)
	return true
