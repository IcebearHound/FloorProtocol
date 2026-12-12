extends "res://scripts/campaign/home_upgrade_qa.gd"
const Stats=preload("res://scripts/campaign/progression.gd")
func refresh(): c.public=c.model.public_view()
func capture(label: String):
	if DisplayServer.get_name()=="headless": return
	await get_tree().create_timer(.2).timeout; await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output.path_join(label+".png"))
func run():
	output="res://qa/v088-progression"; DirAccess.make_dir_recursive_absolute(output)
	game.campaign.model.save_path="user://qa-progression-v088.json"; game.start_campaign(); c=game.campaign; p=game.local_player; p.set_physics_process(false); p.camera.cull_mask=1048571
	await settle(); game.monsters.automatic=false; game.director.automatic=false
	check(is_equal_approx(p.speed_multiplier(),1) and p.max_stamina()==140 and p.max_health()==100,"old save defaults preserve base attributes")
	c.model.data.funds=200; refresh()
	for offer in ["unknown:0","speed:-1","speed:3","health:00","attack:0:1","sense:banana"]: c.perform(1,"upgrade",offer,"")
	check(c.model.data.funds==200 and c.model.data.get("upgrades",{}).is_empty(),"invalid and stale offers never debit")
	c.perform(999,"upgrade","speed:0",""); check(c.model.data.funds==200,"unregistered peer cannot buy")
	c.paused=true; c.perform(1,"upgrade","speed:0",""); check(c.model.data.funds==200,"paused world rejects purchase"); c.paused=false
	c.model.data.funds=5; refresh(); c.perform(1,"upgrade","speed:0",""); check(c.model.data.funds==5,"insufficient funds rejected")
	c.model.data.funds=200; refresh(); var spent=0
	for key in Stats.NAMES:
		for tier in range(3):
			c.perform(1,"upgrade",key+":"+str(tier),""); spent+=Stats.PRICES[tier]
			check(Stats.level(c.public,key)==tier+1 and c.public.funds==200-spent,key+" exact purchase tier "+str(tier+1))
			c.perform(1,"upgrade",key+":"+str(tier),"")
			check(c.public.funds==200-spent,key+" stale simultaneous/repeated offer cannot buy next tier")
		c.perform(1,"upgrade",key+":3",""); check(c.public.funds==200-spent,key+" cap does not debit")
	check(c.public.wallet_log.size()==15 and c.public.funds==40,"fifteen exact wallet entries")
	check(is_equal_approx(p.speed_multiplier(),1.15) and p.max_stamina()==215 and p.max_health()==160,"all actual player attribute accessors upgraded")
	var start=p.position; game.pointer.focused=true; game.pointer.engaged=true; game.hud.rules_visible=false; p.dev_noclip=true; p.velocity=Vector3.ZERO; p.yaw=0
	Input.action_press("forward")
	for i in range(30): p.position=start; p.velocity.y=0; p._physics_process(1.0/60)
	check(is_equal_approx(Vector2(p.velocity.x,p.velocity.z).length(),2.85*1.15),"actual movement loop reaches upgraded walk speed")
	Input.action_press("sprint")
	for i in range(30): p.position=start; p.velocity.y=0; p._physics_process(1.0/60)
	check(is_equal_approx(Vector2(p.velocity.x,p.velocity.z).length(),5.0*1.15),"actual movement loop reaches upgraded sprint speed")
	c.public.cargo={"item":"parcel","holder":1,"position":[0,0,0]}
	for i in range(30): p.position=start; p.velocity.y=0; p._physics_process(1.0/60)
	check(is_equal_approx(Vector2(p.velocity.x,p.velocity.z).length(),2.85*1.15),"parcel carry is upgraded normal walking even with sprint held")
	Input.action_release("forward"); Input.action_release("sprint"); p.position=start; p.velocity=Vector3.ZERO; p.dev_noclip=false; refresh()
	p.stamina=140; p.update_stamina(100,false); check(p.stamina==215,"stamina regenerates beyond old cap")
	p.update_stamina(1,true); check(p.stamina==199,"sprinting spends upgraded stamina")
	c.model.data.health=145; var aids=c.model.data.supplies.aid; c.campaign_inventory.use_item(c.model,"aid")
	check(c.model.data.health==160 and c.model.data.supplies.aid==aids-1,"home healing uses upgraded cap")
	c.campaign_inventory.use_item(c.model,"aid"); check(c.model.data.supplies.aid==aids-1,"full health does not consume healing")
	check(c.model.save_game(),"upgraded save written")
	var loaded=c.State.new(); check(loaded.load_game(c.model.save_path) and Stats.health(loaded.data)==160 and loaded.data.funds==40,"money and all upgrades round trip")
	for malformed in [{"speed":4},{"health":-1},{"sense":.5},{"attack":"1"},{"invented":1},[]]:
		var bad=c.model.data.duplicate(true); bad.upgrades=malformed; check(not c.model.valid(bad),"malformed upgraded save rejected "+str(malformed))
	refresh(); c.handbook.open("upgrades",false); await capture("phone-upgrades-max"); c.close_panel()
	var purchased=c.model.data.duplicate(true)
	c.model.data.upgrades={"health":1,"speed":1}; c.model.data.funds=28; refresh(); c.handbook.open("upgrades",false); await capture("phone-upgrades"); c.close_panel()
	c.model.data=purchased.duplicate(true); c.model.data.stage="breach"; c.model.data.door=0; refresh(); c.update_stage(); c.paused=true; await settle()
	p.position=c.ORIGIN+Vector3(-3,0,3.5); p.yaw=0; p.rotation.y=0; p.convoy_slot=-1; p.inventory.action_until=0; p.monitor=false
	c.tick_pursuer(0); c.pursuer.position=p.position-c.ORIGIN+Vector3(0,0,-1.2)
	c.model.data.health=160; c.model.data.threat_hit_until=0; c.model.data.threat_stun_until=0; c.model.data.total_time+=10; refresh()
	c.tick_pursuer(0); check(c.model.data.health==125 and not c.failure,"first home contact wounds rather than instantly failing")
	c.tick_pursuer(0); check(c.model.data.health==125,"home damage has team contact cooldown")
	c.paused=false; c.survival.cooldowns.clear()
	check(c.survival.melee(p) and c.model.data.threat_poise==24,"upgraded home strike deals 36 actual poise damage")
	check(not c.survival.melee(p) and c.model.data.threat_poise==24,"strike cooldown rejects spam")
	c.model.data.total_time+=1; check(c.survival.melee(p) and c.model.data.threat_stun_until>=c.survival.clock()+3.9,"second upgraded strike produces four second stagger")
	var before=c.model.data.health; c.tick_pursuer(.1); check(c.model.data.health==before,"staggered pursuer cannot damage player")
	c.paused=true; refresh(); check(c.survival.dangers(p).size()==1,"visible real home pursuer produces warning")
	var wall=StaticBody3D.new(); var collision=CollisionShape3D.new(); var box=BoxShape3D.new(); box.size=Vector3(2,3,.18); collision.shape=box; wall.add_child(collision); game.add_child(wall); wall.position=p.position+Vector3(0,1,-.6); await settle()
	check(c.survival.dangers(p).is_empty() and not c.survival.reachable(p,c.pursuer.global_position),"wall hides warning and blocks counterstrike")
	wall.queue_free(); await settle(); p.yaw=PI
	check(not c.survival.reachable(p,c.pursuer.global_position),"cannot strike behind player"); p.yaw=0
	refresh(); p.camera.look_at(c.pursuer.global_position+Vector3.UP); c.survival.tick(.01); await capture("home-danger-health")
	c.model.data.upgrades.sense=0; refresh(); check(c.survival.dangers(p).is_empty(),"untrained sense does not reveal threats")
	c.model.data.upgrades.sense=3; c.model.data.health=160; c.model.data.stage="facility"; refresh(); c.enter_facility(); p.set_physics_process(false); await settle()
	check(not c.active and p.max_health()==160 and p.health==160 and p.max_stamina()==215,"all purchased attributes continue into facility")
	c.perform(1,"upgrade","health:3",""); check(c.public.funds==40,"facility capped purchase rejected")
	c.model.data.upgrades.speed=2; refresh(); c.perform(1,"upgrade","speed:2","")
	check(c.public.funds==24 and Stats.level(c.public,"speed")==3,"facility phone purchases reachable through host handler")
	var m=game.state.monsters[0]; m.pos=p.position+Vector3(0,0,-1.2); m.kind="stalker"; m.mode="attack"; p.safe_until=0; p.hurt_until=0; p.health=160
	c.survival.contact(p,m); check(p.health==130 and p.death_until==0,"facility contact damages upgraded actual health")
	c.survival.contact(p,m); check(p.health==130,"facility invulnerability window blocks repeat hits")
	p.supplies.aid=2; p.exposure=0; p.inventory.action_until=0; game.expedition.action(p,"use_supply","aid")
	check(p.health==160 and p.supplies.aid==1,"facility aid heals injury even at zero exposure")
	p.inventory.action_until=0; p.yaw=0; p.rotation.y=0; m.poise=60; c.survival.cooldowns.clear()
	check(c.survival.melee(p) and m.poise==24,"facility melee damages actual enemy poise")
	game.state.elapsed+=1; check(c.survival.melee(p) and m.poise==60 and m.until>=game.state.elapsed+3.9,"facility stagger after two upgraded strikes")
	c.model.data.upgrades.attack=0; refresh(); m.poise=60; game.state.elapsed+=1
	check(c.survival.melee(p) and m.poise==42,"untrained strike does less actual impact")
	c.model.data.upgrades.attack=3; refresh()
	p.inventory.bag_open=true; game.state.elapsed+=1; check(not c.survival.melee(p),"bag blocks melee"); p.inventory.bag_open=false
	p.health=73; p.hurt_until=0; c.facility_story.checkpoint(); var token=c.member_tokens[1]; p.health=160; c.facility_story.restore_member(1,token)
	check(p.health==73 and Stats.level(c.model.data,"speed")==3,"facility per-player health and shared upgrade checkpoint restored")
	check(game._player_snapshots()[1].health==73,"actual health included in network snapshot")
	c.ui.show(); c.close_panel(); p.safe_until=game.state.elapsed+60; p.camera.position=Vector3(0,1.64,0); p.camera.rotation=Vector3.ZERO; m.pos=p.position+Vector3(0,0,-3); c.survival.tick(.016); await capture("facility-health-hud"); p.safe_until=0
	for i in range(3): p.hurt_until=0; c.survival.contact(p,m)
	check(p.health==0 and p.death_until>game.state.elapsed,"zero health enters existing execution timeline")
	p.death_until=0; game.capture_player(p); game.release_player(p); check(p.health==160 and p.safe_until>game.state.elapsed,"rescue restores upgraded health")
	var report={"checks":checks.size(),"failures":failures,"details":checks}; FileAccess.open(output.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t")); print("PROGRESSION_QA ",JSON.stringify({"checks":checks.size(),"failures":failures}))
	game.return_menu(); await settle(); get_tree().quit(0 if failures.is_empty() else 1)
