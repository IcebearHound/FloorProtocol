extends "res://dev/qa_clinic_gallery.gd"
## Compare the same daylight, transfer and shutter views in an isolated game.
## --script res://dev/qa_clinic_finish.gd -- --development --five-day-dev
const Fit=preload("res://scripts/campaign/clinic_fit.gd")
const RX_FEET=Vector3(8.38208,.04,7.15126)
var lighting={}

func reflectors(room: Node3D,deck: int):
	var level=Fit.FLOORS[deck]
	var rows: Array=Fit.SURVEY.get_meta(level+"_lights")
	var pools=[]
	var tilted=[]
	for i in rows.size():
		var lamp=room.get_node_or_null("Ballast"+str(i)) as SpotLight3D
		var row=rows[i]
		if not (lamp and lamp.position.is_equal_approx(row[0]) and lamp.light_color.is_equal_approx(Color(row[3]))
			and is_equal_approx(lamp.spot_range,row[1]) and not lamp.shadow_enabled): continue
		var axis=-lamp.basis.z
		if axis.y>-.99: tilted.append(i)
		# The district controller scales the same ballasts by time of day.
		pools.append({"id":i,"tint":row[3],"energy":lamp.light_energy,"visible":lamp.is_visible_in_tree()})
	lighting[level]={"pools":pools,"tilted":tilted}
	check(pools.size()==rows.size() and rows.size()==[14,19,19][deck],"surveyed unshadowed lights "+level)
	check(tilted==[[11],[9],[]][deck],"counter reflectors "+level)

func landing(lobby: Node3D,key: String,feet: Vector3):
	p.velocity=Vector3.ZERO
	await aim_at(lobby.to_global(feet),key)
	check(p.camera.current and absf(p.camera.fov-game.walking_fov)<.15 and p.global_position.distance_to(lobby.to_global(feet))<.15,"walking lens "+key)
	check(c.aim()==key and c.Reach.accessible(p,c.targets[key]),"service ray "+key)
	await capture("at-"+key)

func pharmacy_light(lobby: Node3D,factor: float):
	var lamp=lobby.get_node("Ballast13") as SpotLight3D
	var event=c.public.five_day.event
	lighting[event]={"rx_energy":lamp.light_energy,"issue":lobby.get_node("RxIssue").visible}
	check(lamp.is_visible_in_tree() and is_equal_approx(lamp.light_energy,Fit.SURVEY.get_meta("outpatient_lights")[13][2]*factor),"03 district light "+event)

func shift_to(key: String):
	c.State.FiveDay.enter(c.model,key)
	if key=="D3-02": c.five_day.initialize_event()
	c.public=c.model.public_view(); c.update_stage(); c.civic_view.update(c)
	await create_timer(.61).timeout
	check(c.public.five_day.event==key and Desk.Clock.minutes(c.public)==int(c.State.FiveDay.catalog()[key].minute),"event clock "+key)

func drill():
	if not check(DisplayServer.get_name()!="headless" and Desk.outpatient(c.public),"rendered morning"): return
	var lobby=c.map.get_node(Life.LOBBY)
	var labs=c.map.get_node(Life.LABS)
	var ward=c.map.get_node(Life.WARD)
	await on_route("green-end",lobby,Vector3(-3.549,.04,7.856),Vector3(-6.94,1.,6.23))
	reflectors(lobby,0)
	await vista("open-hall",Life.LOBBY,Vector3(.42,1.58,9.79),Vector3(.84,1.59,3.17),130.)
	await landing(lobby,Desk.FRONT,Vector3(-7.410,.04,6.954))
	await near_window(Desk.FEE)
	await on_route("blue-start",lobby,Vector3(1.202,.04,7.845),Vector3(6.,.58,7.48))
	await vista("03-open",Life.LOBBY,Vector3(6.82,1.58,7.88),Vector3(10.,1.43,7.15),49.)
	await landing(lobby,Desk.RX,RX_FEET)
	pharmacy_light(lobby,.8)
	await on_route("205-door",labs,Vector3(-4.31,.04,-3.85),Vector3(-6.51,1.29,-5.84))
	reflectors(labs,1)
	await vista("04-05-open",Life.LABS,Vector3(-5.9,1.57,-3.31),Vector3(-5.93,1.26,-6.13))
	await near_window(Desk.DRAW)
	await near_window(Desk.LAB)
	await on_route("nurse-station",ward,Vector3(-.86,.04,.54),Vector3(0,1.375,3.39))
	reflectors(ward,2)
	await vista("beds-13-15",Life.WARD,Vector3(8.56,1.61,5.74),Vector3(8.68,1.,2.49))

	var saved=c.model.data.duplicate(true)
	await shift_to("D1-04")
	check(lobby.get_node("ClosedFee").visible and labs.get_node("ClosedDraw").visible
		and labs.get_node("ClosedLab").visible and not lobby.get_node("ClosedRx").visible,"late pharmacy only, 01 on duty")
	await on_route("04-05-paused",labs,Vector3(-5.9,.04,-3.31),Vector3(-5.93,1.26,-6.13))
	await on_route("02-paused",lobby,Vector3(-6.92,.04,8.22),Vector3(-6.94,1.47,5.87))
	await shift_to("D3-02")
	check(Desk.outpatient(c.public) and c.public.five_day.world.has("clinic"),"transfer during counter hours")
	await vista("transfer-hall",Life.LOBBY,Vector3(.42,1.58,9.79),Vector3(.84,1.59,3.17),130.)
	await shift_to("D5-01")
	p.velocity=Vector3.ZERO
	await aim_at(lobby.to_global(RX_FEET),Desk.RX)
	pharmacy_light(lobby,.15)
	check(lobby.get_node("ClosedRx").visible and not lobby.get_node("RxIssue").visible,"pharmacy shutter and clear tray")
	await vista("03-closed",Life.LOBBY,Vector3(6.82,1.58,7.88),Vector3(10.,1.43,7.15),49.)
	c.model.data=saved
	c.public=c.model.public_view(); c.update_stage(); c.civic_view.update(c)
	var report={"shots":shots,"lighting":lighting,"checks":floor_test.checks,"failed":floor_test.failed}
	FileAccess.open(dir.path_join("clinic-finish.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	if floor_test.failed==0: print("CLINIC_FINISH_OK shots=",shots.size())
	else: print("CLINIC_FINISH_FAILED ",floor_test.failed)
