extends "res://dev/qa_five_day_continuous.gd"
## Resume a real D4/D5 checkpoint. No scene or inventory is injected.
func route():
	if not await phone_app("记录与核验"): return
	if not await actual_button("回拨与资料"): return
	await step(25); await process_frame
	var f=c.public.five_day
	var shelf=c.panel_body.find_child("ContactPrints",true,false)
	if not check(is_instance_valid(shelf),"photos and objects share a shelf"): return
	var tiles=shelf.get_children()
	var count=1+int(f.world.has("intrusion"))+int(f.items.get("medical_card",false))+int(f.items.get("blueprint",false))+int(f.world.has("broadcast"))
	if not check(tiles.size()==count,"all stored tape and document actions visible"): return
	for tile in tiles:
		if not check(tile.size.x>300 and tile.cover.size.y>180 and tile.size.x>tile.get_theme_font("font").get_string_size(tile.text,0,-1,18).x+52,"print title and cover fit: "+tile.name): return
	await capture_endpoint("shelf")
	if f.world.has("broadcast"):
		var find=func():return c.panel_body.find_child("StoryArchiveMedical",true,false)
		if not await opening_click(find.call(),"hospital card",find): return
		await step(25); await process_frame
		var paper=c.panel_body.find_child("StoryArchiveMedicalOriginal",true,false)
		if not check(is_instance_valid(paper) and paper.is_visible_in_tree() and paper.find_child("MedicalCardDiagrams",true,false).texture==find.call().still,"same hospital original opens from its picture"): return
		await capture_endpoint("paper")
		if not await opening_click(find.call(),"fold card",find): return
		if not check(not paper.is_visible_in_tree(),"hospital card folds back"): return
		var find_tv=func():return c.panel_body.find_child("StoryArchiveBroadcast",true,false)
		if not await opening_click(find_tv.call(),"aircheck",find_tv): return
		check(c.modal_key=="five_broadcast_record","broadcast print opens actual archived programme")
	else:
		var day=not f.world.has("intrusion")
		var saved=f.world["group_visit" if day else "intrusion"].get("scan" if day else "pair",[])
		if not check(saved.size()==2,"loaded a filed motion hit or night comparison"): return
		if not await open_record_print(day,true): return
		var deck=c.five_day.group_visit.replay_deck if day else c.five_day.intrusion.replay_deck
		if day:
			check(deck.credited and not deck.playing and deck.index==saved[0] and deck.scan==saved and deck.anomaly(),"saved anomalous exposure and selected person survived serialization")
		else:
			check(deck.comparing and deck.marks==saved,"reopened comparison survived serialization")
		await capture_endpoint("loaded")
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(5)
