extends "res://dev/qa_five_day_continuous.gd"
## Controlled actor, player and clock placements in the actual loaded map.
## Not a traversal test. Start with an isolated D1-02 save; stop at D1-02.
var w
var actor
var row
var ahead
var at
var key_name="cabinet_housea_foyer"

func place(pos: Vector3):
	p.global_position=pos; p.target_pos=p.position; p.velocity=Vector3.ZERO
	p.last_safe=p.position; p.crouching=false

func reset_actor(pos: Vector3):
	actor.pursuit.reset()
	actor.hopping=false; actor.global_position=pos; actor.velocity=Vector3.ZERO
	var look=p.global_position-pos
	actor.rotation.y=atan2(look.x,look.z)
	row.erase("tell"); row.chasing=true; row.phase="inviting"; row.hit_at=-100; row.until=0; row.target=p.peer_id
	p.hurt_until=0

# advance() owns visitor time; physics_frame just lets the cabinet and
# renderer settle. Never re-enable the campaign clock over this fixture:
# even at 60 Hz the exit wait alone would grant three extra seconds of pursuit.
func begin_route_scheduler():
	game.set_physics_process(false)
	print("CLOSE_CALL_MANUAL ",scheduler_diagnostic())

func advance(dt: float):
	c.model.data.total_time+=dt
	w.move_actors(DT)
	c.public=c.model.public_view()

func route():
	if not check(current_endpoint()=="D1-02","load the actual Day 1 parcel checkpoint"): return
	w=c.five_day; actor=w.actors.aunt; row=c.model.data.five_day.world.actors.aunt
	var f=c.model.data.five_day
	var rig=c.wardrobe.cabinets.rig(key_name)
	p.set_physics_process(false)
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false
	game.pointer.engaged=true
	Engine.time_scale=1; Engine.physics_ticks_per_second=60
	ahead=Vector3.ZERO
	for candidate in c.map.get_node("Cabinets").get_children():
		if not candidate.can_hide or ("housea" not in candidate.key and candidate.key!="wardrobe"): continue
		at=candidate.exit_position()
		var free=c.wardrobe.cabinets.clear_exit(p,at)
		var open=[]
		for side in [0,1,-1,2,-2,3,-3,4,-4]:
			var face=candidate.global_basis.z.normalized().rotated(Vector3.UP,side*PI/8)
			for dist in [1.3,1.05,.85]:
				var goal=at+face*dist
				if not game.clear_line(at+Vector3.UP,goal+Vector3.UP) or not game.clear_line(at+Vector3.UP*1.46,goal+Vector3.UP*1.46): continue
				open.append([side,dist])
				if not c.wardrobe.cabinets.clear_exit(p,goal) or not free: continue
				rig=candidate; key_name=rig.key; ahead=face*dist; break
			if ahead!=Vector3.ZERO: break
		print("CABINET ",candidate.key," at=",at-c.ORIGIN," free=",free," open=",open," ahead=",ahead)
		if ahead!=Vector3.ZERO: break
	if not check(ahead.length()>.8,"a clear sight line and open stance near an actual hiding cabinet"): return
	var distance=ahead.length()
	ahead=ahead.normalized()
	place(at); reset_actor(at+ahead*distance)
	p.yaw=atan2(-ahead.x,-ahead.z); p.rotation.y=p.yaw; p.pitch=0
	p.camera.position=Vector3(0,1.55,0); p.camera.rotation=Vector3.ZERO
	f.done.merge({"sms":true,"parcel":true,"pressure":true,"question":true,"accuse":true},true)
	f.branches.invitation="accuse"; f.items.parcel=true
	f.world.cargo={"holder":p.peer_id,"token":c.member_tokens[p.peer_id],"position":[0,0,0],"stored":false}
	c.public=c.model.public_view()
	var hp=p.health
	advance(.01)
	print("APPROACH ",row," actor=",actor.position-c.ORIGIN," p=",p.position-c.ORIGIN," exposed=",actor.pursuit.exposed(p)," seen=",actor.pursuit.sees(c,actor,p))
	if not check(row.get("tell",{}).get("phase","")=="windup" and p.health==hp,"a close visitor commits without touching health"): return
	await process_frame; await process_frame
	advance(.18)
	await capture_endpoint("brace")
	check(c.survival.close_call.visible and c.survival.close_call.caption.visible,"visible anticipatory cue before first contact")
	check(actor.avatar.action=="windup","resident rig plays the anticipatory motion")
	check(w.watched_at_closet(p),"watching visitor sees the player before hiding")
	c.wardrobe.transact(p.peer_id,"hide",key_name)
	check(not p.hidden,"no instant disappearance under direct observation")
	var old=actor.global_position; var yaw=actor.rotation.y
	# Cross the original arc while still inside the radius; no reach-only hit.
	place(old+ahead.rotated(Vector3.UP,PI*.5)*1.24)
	advance(.43)
	check(row.get("tell",{}).get("phase","")=="miss" and p.health==hp and actor.global_position==old and actor.rotation.y==yaw,"side step beats the committed angle; no turning after the tell")
	check(w.carrying(c.model.data,p.peer_id) and f.world.get("community_call",{}).get("hits",{}).is_empty(),"near miss preserves both parcel and testimony")
	advance(.8)
	check(not row.has("tell"),"miss recovery expires cleanly")
	place(at); reset_actor(old)
	advance(.01)
	var wall=StaticBody3D.new(); c.map.add_child(wall)
	wall.collision_layer=1; wall.global_position=at+ahead*distance*.5+Vector3.UP
	wall.rotation.y=atan2(ahead.x,ahead.z)
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(4,3,.05)
	wall.add_child(shape)
	await physics_frame; await physics_frame
	advance(.6)
	check(row.get("tell",{}).get("phase","")=="miss" and p.health==hp,"a solid barrier added mid-swing blocks the hit")
	advance(.75)
	# Sample sound through the barrier, then take two quiet steps.
	p.velocity=ahead*5
	advance(.1)
	var heard=actor.pursuit.trail
	check(heard.is_equal_approx(at) and actor.pursuit.heard_at==c.model.data.total_time,"a noisy step gives away a position behind cover")
	place(at-ahead*.08); p.crouching=true; p.velocity=-ahead*1.35
	advance(.5)
	check(actor.pursuit.trail==heard and actor.pursuit.trail!=p.global_position,"crouching out of sight leaves only the earlier footstep")
	place(at); p.rotation.y=rig.view_yaw()+PI; p.yaw=p.rotation.y
	print("CABINET_ENTRY ",key_name," open=",c.wardrobe.cabinets.clear_exit(p,at)," accessible=",c.Reach.accessible(p,c.targets[key_name],2.0))
	check(not w.watched_at_closet(p),"solid cover breaks the visitor's sight")
	check(c.actions.hints(key_name).contains("[ G ]"),"the cabinet explains how to free both hands")
	key(KEY_G); key(KEY_G,false)
	await process_frame; await process_frame
	check(not w.carrying(c.model.data,p.peer_id),"normal G sets down the parcel before hiding")
	key(KEY_E); key(KEY_E,false)
	check(p.hidden,"ordinary E begins the cabinet transition")
	for i in 180:
		c.wardrobe.cabinets.tick(DT); c.model.data.total_time+=DT; w.move_actors(DT)
		await physics_frame
	check(p.hidden and p.hide_cabinet.get("phase","")=="inside" and p.health==hp,"automatic closet movement reaches cover and avoids damage")
	wall.free()
	await physics_frame; await physics_frame
	advance(.1)
	check(actor.pursuit.trail==heard and not row.has("tell"),"search does not follow the hidden player into the closet")
	await capture_endpoint("hidden")
	check(not c.objective_hud.visible and not c.handbook.quickbar.visible and not c.crosshair.visible and c.prompt.text.contains("[ Esc ]"),"quiet cabinet view keeps the way out, not the route clutter")
	actor.global_position=old; key(KEY_ESCAPE); key(KEY_ESCAPE,false)
	for i in 180:
		c.wardrobe.cabinets.tick(DT)
		await physics_frame
	check(not p.hidden and p.collision_mask==9,"exit returns a live real capsule")
	check(p.health==hp,"settling the exit does not run an extra pursuit")
	place(at); reset_actor(old)
	p.camera.look_at(w.moving_parcel.global_position+Vector3(.02,0,.02))
	await process_frame; await process_frame
	key(KEY_E); key(KEY_E,false)
	check(w.carrying(c.model.data,p.peer_id),"E picks up the same package after leaving cover")
	p.camera.rotation=Vector3.ZERO
	advance(.05); advance(.52)
	check(p.health==hp and row.get("tell",{}).get("phase")=="windup","the last 10 ms still allow a step")
	advance(.02)
	print("CONTACT initial=",hp," hit=",p.health," carrying=",w.carrying(c.model.data,p.peer_id))
	check(p.health==hp-25 and not w.carrying(c.model.data,p.peer_id),"standing still permits one real hit and drops the package")
	check(f.world.get("community_call",{}).get("hits",{}).has(c.member_tokens[p.peer_id]),"a real wound, unlike a miss, changes the community call")
	var save=c.State.new()
	check(save.load_game(c.model.save_path) and save.data.five_day.world.cargo.holder==0 and save.data.five_day.world.community_call.hits.has(c.member_tokens[p.peer_id]),"hit, testimony and item drop persist together")
	advance(.1)
	check(p.health==hp-25,"no repeat damage while recovering")
	f.done.escape=true; c.public=c.model.public_view()
	await process_frame; await process_frame
	check(c.handbook.destination()=="five_cargo" and c.handbook.navigation_destination().goal.distance_to(at)<.1 and c.State.FiveDay.objective(c.public,p.peer_id).contains("找回"),"after isolation, the live map and objective find the dropped parcel first")
	f.done.erase("escape")
	place(at); reset_actor(old); advance(.01)
	row.chasing=false; row.phase="waiting"; advance(.62)
	check(p.health==hp-25 and not row.has("tell"),"withdrawal cancels an unresolved attack")
	place(at); reset_actor(old)
	p.health=25; advance(.03); advance(.6)
	for i in 110: c.vitals.tick(DT)
	check(c.failure and p.downed and c.panel.visible and c.modal_key=="failure","solo wipe reaches the recovery choice without a five-second wait")
	await capture_endpoint("interrupted")
	check(not c.actions.textbox.visible,"a transcript cannot cover checkpoint recovery")
	var expected=c.model.data.checkpoint.get("members",{}).get(c.member_tokens[1],{}).get("personal_inventory",{}).get("equipped","none")
	dispatched_key(KEY_ENTER,true); dispatched_key(KEY_ENTER,false)
	for i in 420:
		await process_frame
		if not c.failure and not game.campaign_loading.busy and is_instance_valid(game.local_player) and not game.local_player.downed: break
	await physics_frame; await physics_frame; await physics_frame
	p=game.local_player
	check(c.survival.blood.stains.is_empty() and c.survival.impact_time==0 and not p.has_meta("community_impact"),"retry clears the hit before showing the room")
	check(p.inventory.equipped==expected and p.inventory.equipped!="parcel" and not p.inventory.bag_open,"retry restores the checkpoint hand, not the dropped parcel")
	print("RETRY active=",c.active," fail=",c.failure," down=",p.downed," busy=",game.ui_block," modal=",c.modal_key)
	check(not c.failure and not p.downed and not game.ui_block and c.public.five_day.event=="D1-02" and not c.public.five_day.world.actors.aunt.has("tell"),"Enter restores the actual checkpoint without an inherited attack")
