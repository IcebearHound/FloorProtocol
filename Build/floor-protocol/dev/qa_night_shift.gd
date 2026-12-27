extends "res://dev/qa_maintenance.gd"
## Keep one corridor slot fixed while the four shift roles rotate through it.
## AI locks its own target, starts the tell and emits the spatial warning.
const Porter=preload("res://scripts/campaign/night_porter.gd")
const Cue=preload("res://scripts/pursuit_cue.gd")

func drill():
	p=game.local_player
	var s=game.state
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	game.director.automatic=false; game.monsters.automatic=false
	for item in s.monsters:
		item.mode="stun"; item.until=s.elapsed+90.
	var slot=s.monsters[0]
	var id=str(slot.home)
	var deck=game.cast.pool("threat")
	var keys={}
	for entry in deck: keys[game.monsters.kind_for(entry.key)]=entry.key
	floor_test.pose(Vector3(0,.01,-14.25),Vector3(0,1.39,-16.8))
	await floor_test.wait(.5)
	var borrowed=s.monsters[3]
	var actual=game.monsters.views[str(borrowed.home)]
	check(not actual is Porter and actual.appearance==borrowed.key,"borrowed identity is still a teammate")
	check(Porter.Uniform.patterns.size()==4,"warm before patrol")
	print("WARD equip=",p.inventory.equipped," owned=",p.inventory.amount("flashlight",p)," hand=",p.held_item.current," quick=",c.handbook.quickbar.text)
	if not check(p.pocket_for_torch() and "取出" in c.handbook.quickbar.text,"F available with the lowered phone"): return
	await floor_test.shot("pocket")
	await tap(KEY_F)
	check(not p.effective_flashlight(),"drawing a light does not skip the actual raise")
	await floor_test.wait(.54)
	if not check(p.inventory.equipped=="flashlight" and p.effective_flashlight() and p.lamp.visible,"F stows the phone and lights the corridor"): return
	await floor_test.shot("beam")
	check(p.held_arms.visible and p.arm_motion.hand.visible() and p.arm_motion.grip_error<.003,"local sleeve holds the real lamp with avatar hidden")
	check(p.held_light.get_node("Power").visible and p.equipment.items.flashlight.get_node("Power").visible,"tail indicators light on both props")
	var hand=p.arm_motion.hand
	var tip=hand.rig.find_bone("ThumbTip")
	var lit_thumb=p.held_light.to_local(hand.bone_pose(tip).origin)
	var index=hand.rig.find_bone("IndexTip")
	var brace=p.held_light.to_local(hand.bone_pose(index).origin)
	var slider=p.held_light.get_node("Slider")
	var lit_z=slider.position.z
	for role in ["watcher","brute","listener","stalker"]:
		slot.kind=role
		slot.key=keys[role]
		slot.mode="idle"; slot.target=0; slot.yaw=0.
		if role=="watcher":
			slot.pos=Vector3(0,0,-20.5)
			await floor_test.wait(.6)
			game.monsters.automatic=true
			await floor_test.wait(.26)
			var lamp=Cue.mark(game,p)
			var lens=game.monsters.views[id]
			check(slot.mode=="run" and lamp.get("text","")=="F  关手电" and lens.aperture>.86,"the eye locks onto a lit torch at range")
			print("WARD approach ",slot.pos," yaw=",lens.rotation.y," dist=",p.position.distance_to(slot.pos)," steps=",game.monsters.paths.get(0,[]).slice(0,5))
			check(lens.global_basis.z.dot((p.position-lens.position).normalized())>.75,"faces the light instead of following a stale patrol route")
			await floor_test.shot("spotted")
			await tap(KEY_F)
			await floor_test.wait(.3)
			check(not p.effective_flashlight() and slot.target==0 and lens.aperture<.08,"switch off before contact to break tracking")
			await floor_test.shot("lost")
			check(not p.held_light.get_node("Power").visible and not p.equipment.items.flashlight.get_node("Power").visible,"tail indicators follow switch off")
			var released=p.held_light.to_local(hand.bone_pose(tip).origin)
			check(is_equal_approx(slider.position.z-lit_z,.006) and released.z-lit_thumb.z>.003,"thumb follows the moving slide switch")
			check(p.held_light.to_local(hand.bone_pose(index).origin).distance_to(brace)<.001,"index keeps holding the barrel")
			game.monsters.automatic=false
			await tap(KEY_F)
			slot.mode="idle"; slot.target=0; slot.yaw=0.
		if role=="listener":
			slot.pos=Vector3(0,0,-20.5)
			await floor_test.wait(.45)
			game.monsters.automatic=true
			Input.action_press("right")
			await floor_test.wait(.23)
			var ear=Cue.mark(game,p)
			check(slot.target==p.peer_id and ear.get("text","")=="Ctrl  蹲下","footfalls wake listener")
			await floor_test.shot("heard")
			Input.action_press("crouch")
			await floor_test.wait(.21)
			check(p.crouching and slot.target==0 and Cue.mark(game,p).get("text","")!="Ctrl  蹲下","low steps break tracking")
			await floor_test.shot("quiet")
			game.monsters.automatic=false
			Input.action_release("right"); Input.action_release("crouch")
			await floor_test.wait(.34)
			floor_test.pose(Vector3(0,.01,-14.25),Vector3(0,1.39,-16.8))
			slot.mode="idle"; slot.target=0; slot.yaw=0.
		slot.serial+=15
		slot.pos=Vector3(0,0,-17.62 if role=="brute" else -15.76)
		await floor_test.wait(.51)
		var v=game.monsters.views[id]
		if not check(v is Porter and v.kind==role and v.appearance==slot.key,"slot wears "+role): return
		check(v.animated_bones>=15 and v.chest.mesh==Porter.Uniform.pattern(role).Jacket,"articulated shared costume")
		await floor_test.shot(role+"-wait")
		var height=v.head.global_position.y
		game.monsters.automatic=true
		var until=s.elapsed+.21
		while s.elapsed<until and slot.mode!="windup": await physics_frame
		if not check(slot.mode=="windup","actual lock "+role): return
		await process_frame
		var voice=null
		for source in game.sound.spatial_pool:
			if source.get_meta("sfx_key","")=="porter_"+role: voice=source
		if not check(voice!=null and voice.bus=="SFX" and voice.get_meta("sfx_priority")==2,"protected tell "+role): return
		var duration=game.monsters.windup(slot)
		check(voice.global_position.distance_to(slot.pos+Vector3.UP*1.4)<.02 and absf(voice.stream.get_length()-duration)<.016,"direction and duration agree "+role)
		while s.elapsed<slot.until-duration*.24 and slot.mode=="windup": await physics_frame
		await floor_test.shot(role+"-lock")
		print("WARD ",role," mode=",slot.mode," light=",p.effective_flashlight()," drop=",height-v.head.global_position.y," signal=",Cue.mark(game,p).get("text","")," voice=",voice.get_meta("sfx_key",""))
		if role=="brute":
			check(height-v.head.global_position.y>.21,"drops shoulder before charge")
		else: check(v.lean>.78,"wound up before contact")
		game.monsters.automatic=false
		slot.mode="stun"; slot.until=s.elapsed+1.4
		await floor_test.wait(.34)
		check(v.stagger>.8,"visible stagger")
	c.campaign_inventory.equip("none")
	await floor_test.wait(.63)
	await tap(KEY_TAB); await floor_test.wait(.38)
	await tap(KEY_TAB); await floor_test.wait(.35)
	check(not game.ui_block and p.pocket_for_torch(),"phone remains drawable after opening and closing the real UI")
	await tap(KEY_F); await floor_test.wait(.52)
	check(p.effective_flashlight(),"torch works again after closing phone")
	s.campaign_mode=false
	await floor_test.wait(.28)
	var old=game.monsters.views[id]
	check(not old is Porter and old.appearance==slot.key and old.animated_bones>0,"ordinary shift still uses source actor")
	s.campaign_mode=true
	await floor_test.wait(.18)
	check(game.monsters.views[id] is Porter,"reentering campaign restores correct view")
