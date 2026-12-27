extends "res://dev/qa_five_day_continuous.gd"
## Render-only checks from an actual D1-02 checkpoint. Freeze authority,
## keep the real house/lamps, lens, rotary sets and street body queries.
## No fixture state is written to a save or transmitted to a peer.
const Desk=preload("res://scripts/campaign/desk_exchange.gd")
const Score=preload("res://scripts/campaign/rain_score.gd")
const Ground=preload("res://scripts/campaign/rain_ground.gd")
var rain
var room
var shots=[]

func frame_at(feet: Vector3,at: Vector3):
	p.global_position=feet
	var eye=feet+Vector3.UP*1.64
	var line=at-eye
	p.yaw=atan2(-line.x,-line.z)
	p.pitch=atan2(line.y,Vector2(line.x,line.z).length())
	p.camera.global_transform=Transform3D(Basis.looking_at(line),eye)

func photograph(label: String):
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	check(image!=null and image.save_webp(folder.path_join(label+".webp"),false,.94)==OK,"render "+label)
	shots.append(label)

func play_for(seconds: float):
	for i in roundi(seconds*60.): rain._process(DT)

func cast_card(card: String,inside: bool) -> bool:
	rain.cancel()
	var ok=rain.try_card(card,p,inside,Score.Rules.random_stream(4703,card.length()))
	if ok:
		print("CARD ",card," feet=",p.global_position-c.ORIGIN," inside=",inside," event=",c.public.five_day.event)
	return ok

func hall():
	var leaf=c.door_pivot("home_door")
	var door=leaf.get_node("Door")
	var box=door.transform*door.get_aabb()
	var at=leaf.to_global(Vector3(box.get_center().x,1.2,-.11))
	var feet=at-leaf.global_basis.z.normalized()*1.94
	feet.y=room.to_global(Vector3(0,.47,0)).y
	frame_at(feet,at)
	var focus=leaf.to_global(Vector3(box.get_center().x,1.582,-box.size.z*.5-.136))
	var blocked=game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p.camera.global_position,focus,9))
	print("CARD leaf eye=",room.to_local(p.camera.global_position)," bounds=",box," angle=",leaf.rotation.y," latch=",leaf.has_node("Latch")," hit=",blocked.get("collider")," point=",blocked.get("position"))
	if check(cast_card("climb",true),"found the inside face of the closed door"):
		var card=rain.active
		check(card.marks.all(func(mark): return not mark.visible),"no advance glimpse of unplaced hands")
		play_for(2.2)
		await photograph("climb-first")
		check(card.marks[2].visible and not card.marks[3].visible,"three low marks pause before climbing")
		c.paused=true
		var frozen=card.age
		play_for(.67)
		c.paused=false
		check(frozen==card.age,"a real pause freezes the marks")
		play_for(2.65)
		await photograph("climb")
		check(card.marks[5].visible and card.marks[5].global_position.y>p.camera.global_position.y,"the high pair is above eye level")
		play_for(5.21)
		check(not rain.active and absf(leaf.rotation.y)<.026,"nothing can turn the real bolt or move the door")
	var exchange=c.five_day.exchange
	var phone=exchange.sets[Desk.HALL].set
	frame_at(room.to_global(Vector3(2.19,.48,1.78)),phone.to_global(Vector3(0,.113,.032)))
	if check(cast_card("dial",true),"a clear line to an unused rotary telephone"):
		var ghost=rain.active
		var handset=phone.get_node("Receiver")
		var wheel=phone.get_node("Wheel")
		var wheel_at=wheel.transform
		check(ghost.telephone.set==phone and ghost.digits==str(c.public.five_day.codes.repair),"only the real nearest set repeats the ticket digits")
		play_for(1.+Desk.wind_time((int(ghost.digits[0])+9)%10))
		await photograph("dial")
		check(not wheel.transform.is_equal_approx(wheel_at),"the finger plate turns before returning")
		play_for(.22)
		check(handset.position.y>Desk.ORIGIN.origin.y+.028,"the handset rises above its fork")
		for i in 410:
			if ghost.free_at>0.: break
			rain._process(DT)
		check(ghost.dialling==ghost.digits.length() and exchange.line().is_empty(),"one private dial, no shared call")
		play_for(3.1)
		check(not rain.active and wheel.transform.is_equal_approx(wheel_at) and handset.transform.is_equal_approx(Desk.ORIGIN),"the off-hook model settles on its cradle")
		if cast_card("dial",true):
			play_for(1.34)
			game.ui_block=true
			play_for(.03)
			game.ui_block=false
			check(not rain.active and wheel.transform.is_equal_approx(wheel_at) and handset.transform.is_equal_approx(Desk.ORIGIN),"interruption by a menu releases the set immediately")

func street():
	c.public.five_day.event="D1-05"
	c.public.five_day.done={}
	c.home_lighting.tick()
	rain.episode="D1-05"
	var found=false
	for origin in [Vector3(24,.16,-60),Vector3(23,.16,-75),Vector3(15,.16,-58),Vector3(5,.12,-58),Vector3(-20,.16,-60),Vector3(-32,.16,-57),Vector3(-31,.16,-40)]:
		var start=Ground.road(c,c.ORIGIN+origin)
		if not start.is_finite(): continue
		for direction in [Vector3.FORWARD,Vector3.LEFT,Vector3.RIGHT,Vector3.BACK]:
			frame_at(start,start+direction*8.+Vector3.UP*.72)
			if not cast_card("crossing",false): continue
			found=true
			var pos=rain.active.coat.global_position
			play_for(1.39)
			check(rain.active.coat.visible and game.clear_line(p.camera.global_position,pos+Vector3.UP),"a visible visitor on far, supported pavement")
			await photograph("crossing")
			frame_at(start,pos+Vector3.UP*1.62)
			play_for(1.29)
			await photograph("turning")
			play_for(3.4)
			check(not rain.active,"the distant onlooker retreats after eye contact")
			break
		if found: break
	check(found,"a real lane gives the watchman headroom and sight of the runner")
	for card in ["soles","borrow"]:
		found=false
		for origin in [Vector3(24,.16,-60),Vector3(24,.16,-74.4),Vector3(-32,.16,-59),Vector3(-30,.16,-37),Vector3(-27,.16,-13)]:
			var start=Ground.road(c,c.ORIGIN+origin)
			if not start.is_finite(): continue
			for direction in [Vector3.FORWARD,Vector3.BACK,Vector3.RIGHT,Vector3.LEFT]:
				frame_at(start,start+direction*4.72)
				if not cast_card(card,false): continue
				found=true
				if card=="soles":
					play_for(4.24)
					check(rain.active.stamped.size()>=5 and rain.active.quick,"when the listener stops moving a second gait quickens")
					check(rain.active.steps[-1].global_position.distance_to(start)<1.75,"the final impression is next to the listener")
					frame_at(start,start+direction*2.45)
					await photograph(card)
				else:
					play_for(1.58)
					var shadow=rain.active
					var before=shadow.ahead
					check(shadow.sheet.is_visible_in_tree() and shadow.sheet.depth>=4.,"false reflection on real ground")
					await photograph(card)
					play_for(.72)
					check(shadow.passed and shadow.ahead.distance_to(before)>1.4,"the false shadow keeps walking without its owner")
					await photograph("passed")
				play_for(7.3)
				check(not rain.active,"the street is clear again: "+card)
				break
			if found: break
		check(found,"a supported stretch of actual road: "+card)

func dealer():
	# Run the real scheduler on one lane with a fixed position and a fresh
	# copy of the public view for each investigation. Keep simulation paused.
	var f=c.public.five_day
	f.event="D1-02"; f.done={}
	var start=Ground.road(c,c.ORIGIN+Vector3(24,.16,-60))
	frame_at(start,start+Vector3.FORWARD*7.+Vector3.UP)
	p.velocity=Vector3.FORWARD*2.
	var dealt={}
	for roll in 12:
		var seed_value=62467+roll
		c.public.seed=seed_value
		rain.episode=f.event; rain.slot=-1; rain.last=""; rain.scan=0.; rain.wait=0.; rain.still=0.
		f.elapsed=2.*Score.PERIOD+Score.window(seed_value,2).x-.14
		play_for(.32)
		check(not rain.active,"the saved time precedes the opening")
		f.elapsed+=.34
		play_for(.42)
		if not check(is_instance_valid(rain.active),"the free period really selects an eligible event"): return
		dealt[rain.scene]=true
		var dealt_at=rain.deal_count
		rain.cancel()
		play_for(Score.RECOVERY+1.)
		check(rain.deal_count==dealt_at and not rain.active,"the same opening cannot be dealt twice")
	print("CARD variations ",dealt)
	check(dealt.size()>=2,"identical streets do not imply identical investigations")

func keeper():
	var f=c.public.five_day
	var walk=c.five_day.rain
	var start=Ground.road(c,c.ORIGIN+Vector3(24,.16,-60))
	var at=Ground.road(c,start+Vector3.FORWARD*5.4)
	if not check(at.is_finite(),"real kerbside for close response poses"): return
	frame_at(start,at+Vector3.UP*1.3)
	for tag in ["D1-05","D2-03"]:
		var s=Score.Rules.route(tag,26141001)
		f.event=tag; f.done={"paper_map":true,"power":true}
		s.peer=p.peer_id; s.at=Ground.save(walk.to_local(at)); s.yaw=0.
		s.mode="held" if tag=="D1-05" else "call"
		f.world.rain=s
		for i in 39:
			s.time+=DT; walk.present(f,DT)
		check(walk.scene.coat.is_visible_in_tree(),"the street actor is visible during its warning")
		await photograph("at-rest-"+tag)
		s.mode="snatch"; s.time=0.
		for i in 37:
			s.time+=DT; walk.present(f,DT)
		await photograph("reach-"+tag)
		# A normal eye-height approach, without zoom, flash or injected lights.
		# Include a real stride change, then inspect the wrapped face at the
		# closest safe distance before the camera exclusion sphere.
		s.mode="closing"; s.time=0.
		var actor=walk.scene.coat
		for i in 40:
			var t=(i+1.)/40.
			s.time+=DT
			s.at=Ground.save(walk.to_local(at.lerp(start,t*.705)))
			walk.present(f,DT)
		frame_at(start,actor.head.to_global(Vector3(.0,-.157,.0)))
		await photograph("close-"+tag)
		s.mode="retreat"; s.time=0.
		for i in 74:
			s.time+=DT; walk.present(f,DT)
		check(not actor.seep.is_empty() and actor.visible,"the departing keeper loses its shape without removing the body early")
		await photograph("fade-"+tag)
		frame_at(start,at+Vector3.UP*1.3)
		f.world.erase("rain")
		walk.present(f,DT)
		check(not is_instance_valid(walk.scene),"no actor or lamp leaks into the next scene")

func route():
	if not check(current_endpoint()=="D1-02" and is_instance_valid(c.five_day.rain.weather),"rendered checkpoint with local weather"): return
	rain=c.five_day.rain.weather
	room=c.Layout.house_node(c,"HouseA")
	paused=true
	var original=c.public
	var saved=p.global_transform
	var cam=p.camera.transform
	var yaw=p.yaw
	var pitch=p.pitch
	var visible=c.ui.visible
	var blocked=game.ui_block
	var moving=p.velocity
	var leaf=c.door_pivot("home_door")
	var entry=leaf.rotation.y
	c.public=original.duplicate(true)
	c.ui.hide(); game.ui_block=false
	p.arm_motion.conceal()
	p.velocity=Vector3.ZERO
	rain.cancel()
	rain.episode=current_endpoint()
	if absf(entry)>.026: leaf.rotation.y=0.
	check(rain.stable(p) and Score.eligible(c.public.five_day),"the director can run at a playable checkpoint")
	await hall()
	leaf.rotation.y=entry
	await street()
	rain.cancel()
	dealer()
	rain.cancel()
	p.velocity=Vector3.ZERO
	await keeper()
	c.public=original
	c.home_lighting.tick()
	p.global_transform=saved
	p.camera.transform=cam
	p.yaw=yaw; p.pitch=pitch; p.velocity=moving
	game.ui_block=blocked; c.ui.visible=visible
	paused=false
	await step(4)
	print("CARD tested ",shots)
