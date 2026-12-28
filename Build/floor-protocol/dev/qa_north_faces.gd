extends "res://dev/qa_five_day_continuous.gd"
## Resume before inspecting the pavement. Use the real F/Q path, UI,
## optical rays, body rigs, player identity and host ledger.
const Near=preload("res://scripts/campaign/near_callers.gd")
const Clothes=preload("res://scripts/campaign/visiting_clothes.gd")
var member=""
var gap
var cut
var rack
var baseline=0.

func press_button(code: int):
	key(code); key(code,false)

func marks() -> int:
	return Near.mark(gap.state(),member)

func detail(index: int,slug: String):
	var key_name=Near.ACTORS[index]
	var actor=c.five_day.actors[key_name]
	var mesh=actor.avatar.detailed_face.get_node_or_null("Trade")
	var model=[Clothes.VEST,Clothes.LISTENER,Clothes.RETURN][index]
	check(mesh and mesh.mesh.resource_path==model and mesh.is_visible_in_tree(),slug+" on the actual rig")
	var origin=actor.global_transform
	var now=float(c.public.five_day.world.broadcast.elapsed)
	var old=marks()
	for frame in 225:
		await step()
		if marks()!=old: break
	print("CLOSE ",slug," selection=",rack.selection," eyes=",rack.takes," marks=",marks()," fov=",cut.camera.fov)
	check(rack.selection==index and cut.camera.fov<21 and cut.camera.global_position.distance_to(gap.view_pose().origin)<.002,slug+" fixed origin, tight lens")
	check(float(c.public.five_day.world.broadcast.elapsed)>now and cut.finder.inset.visible and cut.finder.inset.texture==c.five_day.tv.viewport.get_texture(),"no cut to the live feed")
	check(marks()==(old|(1<<index)) and rack.pose and rack.pose.seconds>1.,slug+" holds long enough to recognise the look")
	check(actor.global_transform.is_equal_approx(origin),slug+" only turns the head")
	await step(16)
	check(rack.position.y==baseline,"steady controls across caption cuts: "+slug)
	await capture_endpoint(slug)

func route():
	gap=c.five_day.siege
	cut=c.five_day.tv.cinema
	member=c.member_tokens[1]
	if not check(cut.active and c.five_day.tv.cinematic_viewer(1) and c.public.five_day.event=="D5-01","live programme"): return
	if not check(marks()==0,"new page for this member"): return
	c.request("five_siege","portrait/bell","")
	check(marks()==0,"the television is not the aperture")
	press_button(KEY_F); await step(2)
	press_button(KEY_Q); await step(20)
	if not check(cut.at_window and cut.focused and is_equal_approx(cut.camera.fov,35.),"ordinary focus is still 35 degrees"): return
	rack=cut.finder.closeups
	if not check(is_instance_valid(rack),"focus controls mounted"): return
	if not gap.guard(1).is_empty(): check(not rack.visible,"no shortcut around real observation")
	for frame in 3200:
		if gap.last_time>3.2 and rack.visible: break
		await step()
	print("ROW visible=",rack.visible," available=",rack.neighbours," age=",gap.last_time," body=",p.global_position-c.ORIGIN," verified=",gap.guard(1).is_empty())
	if not check(rack.visible and rack.neighbours==7 and gap.guard(1).is_empty(),"all three clear the original timber rays"): return
	check(gap.browsing_faces(),"optics can take horizontal pad inputs")
	baseline=rack.position.y
	await capture_endpoint("choices")
	press_button(KEY_A); await step(16)
	check(rack.selection==0 and marks()==0,"short look does not write")
	press_button(KEY_Q); await step(10)
	check(not gap.browsing_faces() and not rack.visible and not is_instance_valid(rack.pose) and marks()==0 and cut.camera.fov==58.,"release restores glass and untouched poses")
	press_button(KEY_Q); await step(6)
	press_button(KEY_A); await detail(0,"wire")
	press_button(KEY_RIGHT); await detail(1,"bell")
	var processing=game.is_processing_input()
	game.set_process_input(true)
	var clicked=await opening_click(rack.tabs[3],"flower cardigan on the right")
	game.set_process_input(processing)
	if not clicked:return
	await detail(2,"flower")
	check(not rack.get_global_rect().intersects(cut.finder.subtitle_backing.get_global_rect()),"clear of live subtitles")
	press_button(KEY_F); await step(8)
	check(not cut.at_window and not rack.visible and not is_instance_valid(rack.pose) and not cut.camera.attributes,"F puts everything back")
	check(marks()==7 and gap.valid(JSON.parse_string(JSON.stringify(gap.state()))),"all three marks survive JSON")
	check(not c.public.five_day.done.has("broadcast") and not c.public.five_day.done.has("siege"),"looking does not claim either task")
	press_button(KEY_ESCAPE)
	await step(12)
	press_button(KEY_J)
	await step(15)
	var sheet=c.five_day.carbon.page
	if not check(c.panel.visible and is_instance_valid(sheet) and sheet.has_sketch() and sheet.show_sketch,"J opens the personal record"): return
	check(sheet.sheet().portraits==Near.FULL and not sheet.sheet().again,"sketch only covers the morning")
	await capture_endpoint("sketch")
	var light=p.flashlight
	press_button(KEY_F)
	await step(6)
	check(not sheet.show_sketch and light==p.flashlight,"water slip is one key away; F does not operate a torch")
	press_button(KEY_J)
	await step(6)
