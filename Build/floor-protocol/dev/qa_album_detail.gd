extends "res://dev/qa_registry_entry.gd"
## Run the shipping camera path unchanged with --development --camera.
## Inspect its real shots before the parent changes and deletes a frame.
var compare_finished=false

func key(code: Key):
	if code==KEY_TAB and compare_finished:
		# The parent has reopened the camera and taken a second, distinct
		# optical photo. Reuse that shot to test the click-only pairing path.
		compare_finished=false
		var s=game.campaign.handbook.phone.camera_app
		if s.live and not s.front and not s.thermal: await pair_by_touch(s)
	await super.key(code)

func pair_by_touch(s):
	var count=s.photos.size()
	var tip=s.finder.contact
	await super.key(KEY_F1)
	if not check(not game.pointer.engaged and tip.visible and tip.action_key==KEY_T,"new optical frame offers heat on the filter dial"): return
	await super.shot("pair-switch")
	if not check(press(tip) and s.thermal and s.photos.size()==count,"touching the reminder changes sensors without another shutter"): return
	for i in 5: await process_frame
	if not check(tip.visible and tip.action_key==KEY_P,"the same view invites a second exposure"): return
	await super.shot("pair-ready")
	if not check(press(tip),"take the second shot from the registration mark"): return
	for i in 6: await process_frame
	if not check(s.photos.size()==count+1 and s.photos[0].thermal and tip.action_key==KEY_G and tip.completed and tip.prior,"the pair appears above the album button"): return
	await super.shot("pair-done")
	if not check(press(tip) and not s.live and s.phone.c.handbook.page=="gallery","a successful pair leads to the real album"): return
	for i in 5: await process_frame
	var sheet=s.phone.c.panel_body.get_node_or_null("ContactSheet")
	if not check(is_instance_valid(sheet) and sheet.partner==1 and press(sheet.compare) and sheet.wipe.visible,"the pair is registered with the same neighbour"): return
	if not check(press(sheet.compare) and press(s.phone.c.panel_body.find_child("ResumeCamera",true,false)),"return from a paired view"): return
	for i in 4: await process_frame
	check(s.live and not s.finder.contact.visible,"a stale pair cannot fire after returning")

func shot(label: String):
	if label=="self":
		# Finish the real reach even on a high refresh rate display.
		var sensor=game.campaign.handbook.phone.camera_app
		var player=game.local_player
		var phone=game.campaign.social.handsets.get(player.peer_id)
		for i in 34:
			if sensor.portrait.reach>.99 and sensor.portrait.focus.is_finite(): break
			await process_frame
		await RenderingServer.frame_post_draw
		var lens=phone.front_camera_pose().origin
		check(sensor.camera.global_position.distance_to(lens)<.001,"optical glass stays on the real front aperture")
		var face=sensor.portrait.focus
		if check(is_instance_valid(sensor.portrait.face) and face.is_finite(),"resident looks toward the aperture"):
			var distance=lens.distance_to(face)
			print("PORTRAIT ",player.avatar.appearance," gap=",distance," drift=",sensor.camera.global_position.distance_to(lens))
			check(distance>.365 and distance<.59 and player.equipment.hand_error<.004,"unobstructed shot at arm's length")
			check((face-lens).normalized().dot(-sensor.camera.global_basis.z)>.998,"the framing follows the moving face")
	elif label=="heat":
		var portrait=game.campaign.handbook.phone.camera_app.portrait
		check(portrait.face==null and not portrait.focus.is_finite(),"a rear exposure gives back the normal head and eyes")
	await super.shot(label)
	if label!="album": return
	var sheet=game.campaign.panel_body.get_node_or_null("ContactSheet")
	if not check(is_instance_valid(sheet) and sheet.compare.visible,"the stationary rear pair is registered"): return
	if not check(press(sheet.enlarge) and sheet.loupe.zoom==2,"inspect the selected shot"): return
	await super.shot("album-detail")
	if not check(press(sheet.compare) and sheet.wipe.visible,"compare without losing magnification"): return
	var crop=sheet.loupe.region
	check(sheet.wipe.visible_light.region==crop and sheet.wipe.infrared.region==crop,"sensor windows still coincide")
	await super.shot("album-pair-detail")
	if not check(press(sheet.enlarge) and sheet.loupe.zoom==1,"restore both sensors"): return
	await super.shot("album-pair")
	check(press(sheet.compare) and not sheet.wipe.visible and sheet.remove.visible,"return to ordinary photo checks")
	compare_finished=true
