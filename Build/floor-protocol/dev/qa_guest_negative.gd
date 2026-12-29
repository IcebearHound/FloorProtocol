extends "res://dev/qa_guest_street.gd"
## Discover both negatives in the 3D world, then exercise the normal Q, A,
## D and F bindings on the phone. Never write the intruder into an image.

func run():
	episode=",".join(Places.STOPS.keys()) if "--extra-tour" in OS.get_cmdline_user_args() else "Carton,Extension"
	await super.run()

func tap(code: int):
	for down in [true,false]:
		var input=InputEventKey.new()
		input.pressed=down
		input.physical_keycode=code
		input.keycode=code
		root.push_input(input,true)
	await step(4)
	await process_frame

func desk():
	return c.panel_body.find_child("RecordDesk",true,false)

func extension():
	await super.extension()
	if not c.model.has_fact("five_extension") or not c.model.has_fact("five_box_guest"): return
	await step(48)
	var phone=c.handbook.phone
	phone.apps.record_target="fact:five_extension"
	phone.open("evidence")
	await step(18)
	var page=desk()
	if not check(is_instance_valid(page) and page.selected=="fact:five_extension","the existing phone can open a real print"): return
	var before=c.services.photos.duplicate(true)
	var note=c.public.evidence.duplicate(true)
	var k=page.find_child("PinRecord",true,false)
	if not check(k!=null and k.text.contains("对照夹影"),"two discovered records offer the seam"): return
	await take("single")
	await tap(KEY_Q)
	if not check(page.fixed=="fact:five_extension" and page.selected=="fact:five_box_guest","Q skips unrelated evidence, not the original records"): return
	var sides=page.find_children("NegativeSeam","ColorRect",true,false)
	if not check(sides.size()==2 and sides[0].left and not sides[1].left,"left and right share a fold"): return
	var seam=sides[0]
	for t in [1.42,2.21,2.78,3.27,3.96]:
		for i in 490:
			if not is_instance_valid(seam) or seam.age>=minf(t,3.83): break
			await process_frame
		if not check(is_instance_valid(seam) and seam.age>=minf(t,3.83),"the seam develops at %.2f"%t): return
		await take("print"+str(roundi(t*100)))
	await step(26)
	check(seam.get_node("Reply").text=="头两声是我敲的。" and sides[1].get_node("Reply").text=="最后一下，是你回的。","only the two filed records complete the new sentence")
	if visual:
		if not check(page.picture(page.selected)!=null and page.picture(page.fixed)!=null,"both full-size discovery photos are still there"): return
		await tap(KEY_F)
		check(page.zoom==page.selected and not page.find_child("NegativeSeam",true,false),"F always returns the true photograph")
		await take("original")
		await tap(KEY_F)
		check(page.developed and page.find_child("NegativeSeam",true,false).age>=5.,"zoom out without replaying the scare")
	await tap(KEY_Q)
	check(page.fixed=="" and not page.find_child("NegativeSeam",true,false),"unpinning removes both halves")
	await tap(KEY_Q)
	await tap(KEY_D)
	await tap(KEY_A)
	await tap(KEY_Q)
	check(c.public.evidence==note and c.services.photos==before,"no changes to phone evidence or player files")
	c.close_panel()
	await step(6)
	check(not game.ui_block and not c.paused,"close the phone and resume")
	if "--extra-tour" in OS.get_cmdline_user_args():
		var other=Places.studio(c)
		await retake(other)
		if c.modal_key=="handbook": c.close_panel()
		Places.release(c)
		await step(12)
		check(not game.ui_block and not c.social.views.has(2) and game.players.size()==1,"put both handsets back")
		check(c.public.evidence==note and c.services.photos==before,"the third print was not saved as real evidence")
	if failed.is_empty(): print("PLUS_NEGATIVE_OK")

func retake(other):
	var phone=c.handbook.phone
	phone.apps.record_target="fact:five_extension"
	phone.open("evidence")
	await step(24)
	await tap(KEY_Q)
	var page=desk()
	var film=page.find_child("ThirdPrint",true,false) if page else null
	if not check(is_instance_valid(film),"two phones, one printing tray"): return
	for i in 900:
		if not is_instance_valid(film) or film.ready_for>.72: break
		await physics_frame
	if not check(is_instance_valid(film) and film.facing==other and film.photos.size()==2 and film.shutter<0.,"the other person actually holds up the phone"): return
	await take("both")
	Places.handset(c,other,false)
	for i in 310:
		if not is_instance_valid(film) or film.shutter>=2.99: break
		await physics_frame
	if not check(is_instance_valid(film) and film.shutter>=2.99 and film.photos[0].t<0. and film.photos[1].t>=2.9,"only the second print admits a third sitter"): return
	await take("third")
	if visual:
		await tap(KEY_F)
		check(page.zoom==page.selected and not page.find_child("ThirdPrint",true,false),"no traces of the photographer on the original")
		await tap(KEY_F)
		check(page.developed and not page.find_child("ThirdPrint",true,false),"zooming out does not rearm the shutter")
	await tap(KEY_Q)
	check(page.fixed=="" and not page.find_child("ThirdPrint",true,false),"clearing the comparison clears the film")
