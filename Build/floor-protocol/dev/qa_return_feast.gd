extends "res://dev/qa_home_apertures.gd"
## Optical regression in the actual house. Stand where the player would
## stand, including the narrow half-landing, not in a separate demo scene.
## --script res://dev/qa_return_feast.gd -- --development --five-day-dev --photos
const TABLE=Vector3(3.76,1.87,.05)
const END=Vector3(-2.3,3.32,.58)
const HALL=Vector3(1.67,2.12,3.51)
const FOOT=Vector3(1.68,2.12,.15)

func observe(frames: int):
	for i in frames: c.Domestic.update(c,1./60.)

func arrangement():
	return c.home_lighting.memory.get_node_or_null("ReturnFeast")

func stand(eye: Vector3,at: Vector3):
	p.global_position=home.to_global(eye-Vector3.UP*1.64)
	p.target_pos=p.position
	p.camera.global_position=home.to_global(eye)
	p.camera.look_at(home.to_global(at))
	p.camera.current=true

func photo(tag: String):
	if not "--photos" in OS.get_cmdline_user_args(): return
	for i in 3: await process_frame
	RenderingServer.force_draw(false)
	var img=root.get_texture().get_image()
	check(img.save_png(output.path_join(tag+".png"))==OK,"save "+tag)

func review():
	event("D1-05")
	await first_return()
	await second_return()
	print("RETURN_FEAST checks=",checks," failures=",failures.size())

func first_return():
	var plates=home.get_node("PlaceSettings")
	var pad=c.targets.charger_3
	var housing=pad.global_transform
	c.public.five_day.world.cargo={"position":[0.,0.,0.],"holder":0,"stored":true}
	c.five_day.update_visuals(.016)
	game.ui_block=false
	stand(HALL,TABLE)
	observe(2)
	check(not arrangement() and plates.visible,"ordinary dining room before the map")
	stand(Vector3(1.,2.12,15.),TABLE)
	c.public.five_day.done.paper_map=true
	observe(2)
	check(arrangement() and not arrangement().visible and plates.visible,"no partial scene during the walk home")
	c.public.five_day.done.erase("paper_map")
	observe(1)
	check(not arrangement() and plates.visible,"interrupted load leaves the original setting")
	c.public.five_day.done.paper_map=true
	observe(14)
	stand(HALL,TABLE)
	observe(24)
	var setpiece=arrangement()
	if not setpiece:
		check(false,"banquet fitted")
		return
	check(not plates.visible and not setpiece.called and not setpiece.changed,"red banquet before front door")
	await photo("red")
	c.public.five_day.done.store=true
	var before=c.public.five_day.duplicate(true)
	stand(FOOT,END)
	observe(25)
	check(not setpiece.changed,"turning away before seeing the banquet does nothing")
	stand(HALL,TABLE)
	observe(24)
	stand(FOOT,TABLE)
	observe(34)
	print("FEAST watched ",setpiece.noticed, " phase ",game.phase," blocked ",game.ui_block)
	check(setpiece.called and setpiece.noticed>=.23 and not setpiece.changed,"looking at the feast does not change it")
	await photo("red-front")
	stand(FOOT,END)
	c.paused=true
	observe(20)
	c.paused=false
	game.ui_block=true
	observe(20)
	game.ui_block=false
	observe(7)
	check(not setpiece.changed,"pause, phone and brief glance leave the wedding intact")
	stand(FOOT,TABLE)
	observe(5)
	stand(FOOT,END)
	observe(39)
	check(setpiece.changed and setpiece.funeral.visible and not setpiece.wedding.visible,"look back to see the white altar")
	stand(FOOT,TABLE)
	observe(45)
	await photo("white-front")
	stand(HALL,TABLE)
	await photo("white")
	stand(Vector3(2.524,2.273,-1.12),Vector3(4.15,1.82,.101))
	await photo("white-side")
	check(c.targets.charger_3==pad and housing==pad.global_transform and c.five_day.parcel.visible,"parcel and pad not replaced")
	check(setpiece.find_children("*","CollisionObject3D",true,false).is_empty(),"no new dining collisions")
	check(before==c.public.five_day,"banquet leaves story progress untouched")
	event("D2-01")
	observe(1)
	check(plates.visible and not arrangement(),"breakfast restored")

func second_return():
	event("D2-04")
	stand(FOOT,END)
	game.ui_block=false
	observe(2)
	check(not arrangement(),"undisturbed until escape")
	stand(FOOT,TABLE)
	c.public.five_day.done.escape=true
	observe(2)
	var setpiece=arrangement()
	if not setpiece:
		check(false,"door fitted")
		return
	var sight=setpiece.passage
	var before=c.public.five_day.duplicate(true)
	observe(60)
	check(is_zero_approx(sight.progress),"no procession behind the player's back")
	for shot in [["start",FOOT,3],["first",Vector3(.565,2.541,.161),15],["step",Vector3(-.262,2.971,.09),26],["near",Vector3(-.858,3.41,.173),20],["close",Vector3(-1.21,3.58,.125),28],["seal",Vector3(-1.46,3.793,.166),280]]:
		stand(shot[1],END)
		observe(shot[2])
		print("FEAST ",shot[0]," progress ",sight.progress," eye ",sight.hall.to_local(p.camera.global_position))
		await photo(shot[0])
	check(sight.knocks==3 and sight.sealed and sight.hall.visible,"three advances stop at the frame")
	check(setpiece.find_children("*","CollisionObject3D",true,false).is_empty(),"no change to stair collision")
	stand(Vector3(-1.7,3.78,1.38),Vector3(1.,4.8,1.38))
	observe(3)
	check(sight.hall.visible,"turning uphill cannot erase a debt")
	stand(FOOT,END)
	observe(100)
	check(sight.hall.visible and sight.sealed,"the closed leaves wait on the return")
	await photo("waiting")
	check(before==c.public.five_day,"passage leaves story progress untouched")
	c.public.five_day.done.erase("escape")
	observe(1)
	stand(FOOT,TABLE)
	c.public.five_day.done.escape=true
	observe(1)
	stand(Vector3(-1.7,3.78,1.38),Vector3(1.,4.8,1.38))
	observe(1)
	check(arrangement().passage.hall.visible,"running past the stair leaves the door in place")
	event("D3-01")
	observe(1)
	check(not arrangement(),"gone at dawn")
