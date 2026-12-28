extends "res://dev/qa_return_lane.gd"
## A hand-sized target used to capture the entire picture above the TV.
## Check the HUD broad phase, live input and the resulting inventory.
var eye_line=Vector3(4.927,.56,.675)

func observe(at: Vector3):
	var d=at-p.camera.global_position
	var yaw=atan2(-d.x,-d.z)
	var pitch=atan2(d.y,Vector2(d.x,d.z).length())
	p.apply_mouse_look(Vector2(wrapf(p.yaw-yaw,-PI,PI),p.pitch-pitch)/game.sensitivity)
	await create_timer(.21).timeout

func from_here(body: Vector3):
	p.global_position=home.to_global(body)
	p.velocity=Vector3.ZERO
	await create_timer(.35).timeout

func reading(tag: String,expected: String):
	var key=c.aim()
	var hint=c.presentation_aim()
	print("READ ",tag," ",key,"/",hint," ",c.prompt.text)
	check(key==expected and hint==key,"input and HUD agree on "+tag)

func sweep():
	var keep=p.camera.global_transform
	var catches=0; var high=0; var distinct=0
	for x in range(-6,7):
		for y in range(-9,10):
			var probe=Vector3(5.605,2.15+.145*y,4.711+x*.18)
			p.camera.look_at(home.to_global(probe))
			var key=c.presentation_aim()
			if key=="portable_radio":
				catches+=1
				if probe.y>=1.86: high+=1
			if key!=c.query_aim(): distinct+=1
	p.camera.global_transform=keep
	print("FASCIA 247 points; radio=",catches," above=",high," mismatches=",distinct)
	check(not high and catches<36,"no radio in the woodcut or sky")
	check(not distinct,"same key for a HUD glance and an input ray")

func inspect():
	var area=c.targets.fridge
	for key in ["television","fridge"]:
		var target=c.targets[key]
		var frame=c.Reach.first_box(target)
		print("SIGHT ",key," ",home.to_local(frame.global_position)," size=",frame.shape.size)
	await from_here(Vector3(3.595,.55,-2.235))
	await observe(area.global_position)
	reading("fridge","fridge")
	await observe(home.to_global(Vector3(5.018,2.243,-2.51)))
	reading("top door panel","fridge")
	await from_here(Vector3(3.311,.56,3.88))
	await observe(home.to_global(Vector3(5.564,1.905,5.093)))
	reading("edge of screen","television")
	await observe(home.to_global(Vector3(5.564,1.905,4.26)))
	reading("screen above the set","television")
	await observe(c.targets.journal.global_position)
	reading("archive case","journal")

func drill():
	await create_timer(.42).timeout
	home=c.map.get_node("Buildings/HouseA")
	c.campaign_inventory.equip("none")
	var radio=c.targets.portable_radio
	var cabinet=home.get_node("Gameplay/PortableRadio")
	if not check(c.Domestic.radio_location(c.public)=="living" and cabinet.visible,"real receiver present"): return
	await inspect()
	await from_here(eye_line)
	sweep()
	await observe(home.to_global(Vector3(5.824,2.786,4.764)))
	reading("the woodcut","")
	if DisplayServer.get_name()!="headless": await capture("woodcut")
	await tap(KEY_E)
	await create_timer(.27).timeout
	check(not c.panel.visible and cabinet.visible and c.Domestic.radio_location(c.public)=="living","no blind pickup or opened panel")
	await from_here(Vector3(3.359,.56,3.94))
	await observe(radio.global_position)
	reading("radio","portable_radio")
	if DisplayServer.get_name()!="headless": await capture("receiver")
	await tap(KEY_E)
	await create_timer(.28).timeout
	check(c.Domestic.radio_location(c.public)=="packed" and not cabinet.visible,"E picks the object under the dot")
	check(c.campaign_inventory.contents().get("radio")==1 and not radio.collision_layer,"receiver transfers once; old prompt disappears")
