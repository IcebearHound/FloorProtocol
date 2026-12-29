extends "res://dev/qa_field_waypoints.gd"
## Isolated campaign map. Stage the chase, then let the normal host outcomes
## decide whether the player has escaped, without pressing a second time.

func drill():
	await create_timer(.45).timeout
	game.set_physics_process(false)
	p.set_physics_process(false)
	c.set_physics_process(false)
	home_escape(false)
	home_escape(true)
	road_escape()
	print("CHASE_EXITS ",floor_test.checks.size()," checks; ",floor_test.failed," failures")

func home_escape(intrusion: bool):
	var w=c.five_day
	var event="D1-03" if intrusion else "D1-02"
	stage(event,["ask","open"] if intrusion else ["sms","parcel","question","accuse"])
	var f=c.model.data.five_day
	f.branches.invitation="accuse"
	f.branches.aunt_exposed=true
	f.items.parcel=true
	if intrusion: f.branches.door="open"
	var row=f.world.actors.aunt
	row.chasing=true
	row.target=p.peer_id
	var actor=w.actor_node("aunt",row)
	var outside=c.Layout.home_point(c,"Visitor")
	p.global_position=w.approach("pantry")
	actor.global_position=outside
	w.set_door("home_door",true,p.peer_id)
	if intrusion:
		var before=p.health
		w.Hunt.tick(w,0.)
		check(row.get("door_hunt","")=="home_door" and p.health==before and not p.restrained(),"a legacy active pursuit resumes without a second admission")
	w.interaction.tick(.12)
	check(row.chasing,event+" open door does not protect the house")
	w.set_door("home_door",false)
	actor.global_position=c.Layout.home_point(c,"EntryInside")
	w.interaction.tick(.12)
	check(row.chasing and not w.isolated(),event+" closing the door on the same side does not work")
	actor.global_position=outside
	check(w.interaction.closed("home_door") and not game.clear_line(actor.global_position+Vector3.UP,p.global_position+Vector3.UP),event+" actual front leaf separates the pursuer from the kitchen")
	check(w.isolated()!=intrusion,event+" only the earlier street pursuit accepts instant isolation")
	check(w.request_context(p.peer_id,"home_door").is_empty(),event+" player is out of handle range")
	p.global_position=outside
	w.interaction.tick(.12)
	check(row.chasing,event+" the closed door alone cannot rescue someone outside")
	p.global_position=w.approach("pantry")
	if intrusion:
		w.Hunt.tick(w,9.99)
		check(row.chasing and f.event==event,"D1-03 still active just before ten seconds")
		w.Hunt.tick(w,.02)
	w.interaction.tick(.12)
	check(not row.chasing and (f.event=="D1-04" if intrusion else f.done.has("escape")),event+" finishes from inside without returning to the door")

func road_escape():
	var w=c.five_day
	var a=w.alley
	stage("D2-04",["call","isolate","module","cover","light"])
	var f=c.model.data.five_day
	a.effect("D2-04","light",{"id":p.peer_id})
	var row=f.world.actors.alley_figure
	var actor=w.actor_node("alley_figure",row)
	p.global_position=w.approach("shop_safe")
	check(not a.safe_team(),"the lamp reveal must play before the outcome")
	row.phase="pursuit"
	f.world.alley.loose=true
	f.world.alley.glare_at=c.model.data.total_time-2.
	p.global_position=c.ORIGIN+a.GATE+Vector3(-3.,0.,11.)
	actor.global_position=p.global_position+Vector3.FORWARD*8.
	check(not a.safe_team(),"a close pursuer still threatens the approach")
	actor.global_position=c.ORIGIN+a.START
	a.tick(.5)
	check(f.world.alley.clear_seconds>0.,"an early lead at the forecourt still counts")
	p.global_position=c.ORIGIN+a.GATE
	a.tick(.1)
	check(f.world.alley.clear_seconds==0.,"returning to the lane resets progress")
	# Cross the kerb during a real windup, still within contact distance.
	p.global_position=c.ORIGIN+a.GATE+Vector3(-3.,0.,16.3)
	actor.global_position=p.global_position+Vector3.FORWARD*.95
	a.move("alley_figure",actor,row,.016)
	actor.pursuit.resolve(w,"alley_figure",actor,row)
	check(row.get("tell",{}).get("phase")=="windup","the last stretch before the road is dangerous")
	var health=p.health
	p.global_position+=Vector3.BACK*.35
	c.model.data.total_time+=.6
	a.move("alley_figure",actor,row,.016)
	actor.pursuit.resolve(w,"alley_figure",actor,row)
	check(p.health==health and row.get("tell",{}).get("phase")=="miss","a pending swing misses on the street")
	p.global_position=w.approach("shop_safe")
	actor.global_position=p.global_position+Vector3.FORWARD*1.2
	check(a.safe_team(),"the marked goal is safe at close range")
	var other=p.get_script().new()
	other.peer_id=2
	game.add_child(other)
	game.players[2]=other
	other.global_position=c.ORIGIN+a.GATE
	check(not a.safe_team() and a.chaseable(actor,other) and not a.chaseable(actor,p),"wait for a teammate still in the lane; only that player is exposed")
	game.players.erase(2)
	other.free()
	p.global_position+=Vector3.LEFT*7.
	actor.global_position=p.global_position+Vector3.FORWARD*1.2
	check(w.request_context(p.peer_id,"shop_safe").is_empty(),"road extends beyond the marker")
	check(a.safe_team(),"the street is safe even with the figure on the runner's heels")
	a.move("alley_figure",actor,row,.016)
	check(actor.pursuit.offer.is_empty(),"no new attack on the road")
	for i in 16: a.tick(.1)
	check(f.done.has("escape") and f.world.alley.escaped and row.phase=="leaving" and not f.done.has("wedge"),"the runner escapes without a wedge or a distance check on the street")
	check(c.handbook.destination()=="five_seventh_door","guidance advances to the landing")
