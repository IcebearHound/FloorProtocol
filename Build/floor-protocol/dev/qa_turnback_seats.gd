extends "res://dev/qa_field_controls.gd"
## Isolated display cases. Use the actual panel, offline roster and inputs,
## but vary which public votes have arrived, not the players' save files.
const Notice=preload("res://scripts/campaign/no_departure.gd")

func run():
	root.unfocusable=true
	game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game); await frames()
	game.pointer=TestPointer.new(); game.pointer.setup(game)
	c=game.campaign; c.model.save_path="user://qa-platform-tally.json"
	await game.campaign_loading.begin(false); await frames()
	game.set_process(false); game.set_physics_process(false)
	c.set_process(false); c.set_physics_process(false)
	p=game.local_player; p.set_physics_process(false)
	game.pointer.focused=true; game.pointer.engaged=true
	game.roster[2]=game.roster[1].duplicate(true); game._spawn_player(2)
	game.players[2].set_physics_process(false)
	c.member_tokens[2]="visitor"
	var world=c.public.five_day.world
	var f=c.public.five_day
	f.event="D5-05"
	world.false_platform={"danger":{"visitor":{"phase":"caught","peer":2}},"votes":{}}
	var a=c.five_day.false_platform
	c.open_panel("five_false_retry")
	await frames()
	var face=a.retry_status
	check(face.total==2 and face.confirmed==0 and not face.mine and not a.retry_confirm.disabled,"the two ballot lamps start dark")
	await press(KEY_1); await press(KEY_J,true)
	check(c.field_panel.keys.is_empty() and c.modal_key=="five_false_retry" and world.false_platform.votes.is_empty(),"no number key or key repeat votes")
	await capture_view("undecided")
	world.false_platform.votes[c.member_tokens[1]]=true
	a.refresh_retry_panel(); await frames()
	check(face.total==2 and face.confirmed==1 and face.mine and a.retry_confirm.disabled,"my vote lights one lamp and latches the lever")
	await capture_view("waiting")
	world.false_platform.votes.clear()
	world.false_platform.votes["visitor"]=true
	a.refresh_retry_panel()
	check(face.confirmed==1 and not face.mine and not a.retry_confirm.disabled,"another vote does not disable mine")
	await press(KEY_ESCAPE)
	check(not c.panel.visible and world.false_platform.votes.keys()==["visitor"],"Escape never consents")
	var earlier=Notice.new({"codes":{}},true)
	check(earlier.clock=="23:48" and not earlier.is_processing(),"legacy clock and still flaps")
	earlier.free()
	f.failure="false_platform"
	c.failure=true; c.open_panel("failure")
	await frames(80)
	var plate=c.panel_body.find_child("NoDeparture",true,false)
	check(is_instance_valid(plate) and plate.clock==Notice.Reel.wire_time(f.codes),"real wire timestamp on the blank departure board")
	await capture_view("signal")
	c.failure=false; c.close_panel()
	print("STATION_TALLY ",checks.size()," checks ",failures.size()," failures")
	game.return_menu(); game.queue_free(); await frames()
	quit(0 if failures.is_empty() else 1)
