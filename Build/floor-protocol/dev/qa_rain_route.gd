extends "res://dev/qa_five_day_continuous.gd"
## Actual five-day route. Default: glance on the first walk home and listen
## on the second. FLOOR_PROTOCOL_RAIN_RESPONSE=walk deliberately ignores
## both; it must remain possible to finish, carrying the same supplies.
const Rain=preload("res://scripts/campaign/rain_rules.gd")
const Ground=preload("res://scripts/campaign/rain_ground.gd")
var watched={}
var history={}
var moods={}
var outcomes={}
var commands={}
var early={}
var manual=false
var taking=false
var cooldown=0.
var route_cards=[]
var street_lights={}
var prints={}

func photo(label: String):
	if taking or watched.has(label): return
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if folder.is_empty() or DisplayServer.get_name()=="headless": return
	taking=true; watched[label]=true
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	check(image!=null and image.save_webp(folder.path_join(label+".webp"),false,.927)==OK,"render "+label)
	taking=false

func watch():
	var walk=c.five_day.rain
	if not is_instance_valid(walk): return
	var forecast=walk.weather
	if is_instance_valid(forecast) and is_instance_valid(forecast.active):
		var card=forecast.scene
		if not card in route_cards:
			route_cards.append(card)
			print("CARD ",card," at ",p.position-c.ORIGIN," on ",c.public.five_day.event)
		if forecast.active.age>2.31: photo("road-"+card)
	var s=c.public.five_day.world.get("rain",{})
	if s.is_empty(): return
	var tag=s.event
	if not history.has(tag):
		history[tag]=[]
		print("RAIN armed ",tag," on ",p.position-c.ORIGIN," lead=",s.lead)
	if history[tag].is_empty() or history[tag][-1]!=s.mode:
		check(Rain.valid(JSON.parse_string(JSON.stringify(s))),"save accepts "+tag+"/"+str(s.mode))
		history[tag].append(s.mode)
		print("RAIN ",tag," ",s.mode," at=",p.position-c.ORIGIN," feet=",s.get("at",[])," time=",snappedf(s.age,.01)," gap=",snappedf(p.global_position.distance_to(walk.body.global_position),.01) if is_instance_valid(walk.body) else -1.," health=",p.health," result=",s.outcome)
	if not s.outcome.is_empty(): outcomes[tag]=s.outcome
	if Rain.running(s) and Rain.hint(s,p.peer_id)!="" and not game.ui_block:
		var hints=c.handbook.quickbar.text
		if "红伞" in hints or "铃在响" in hints: commands[tag]=true
	if not is_instance_valid(walk.scene): return
	var view=walk.scene
	if view.lamp.light_energy>.12 and view.coat.is_visible_in_tree(): street_lights[tag]=true
	if view.shadow.is_visible_in_tree() and view.wet>.63 and view.shadow.depth>=4.:
		prints[tag]=true
		if s.mode in ["closing","call"] and s.time>.31: photo(tag+"-forward-"+s.mode)
	if s.mode in ["rush","snatch","listen","miss","hit","retreat"] and s.time>.18: photo(tag+"-"+s.mode)
	if s.mode=="listen" and s.quiet==1 and s.time>.68: photo(tag+"-last-breath")
	if s.mode=="retreat" and s.has("veer") and s.time>1.17 and s.time<1.39: photo(tag+"-backward-glance")

func step(count: int=1):
	await super.step(count)
	if not is_instance_valid(p) or not is_instance_valid(c) or game.ui_block or manual or not Input.is_action_pressed("forward"): return
	var s=c.public.get("five_day",{}).get("world",{}).get("rain",{})
	if not Rain.running(s): return
	if s.event==Rain.INK and s.mode=="closing" and s.time>.61 and s.age>=cooldown:
		var at=c.ORIGIN+Ground.read(s.at)
		var delta=at-p.position
		if delta.length()>11.7 or not c.game.clear_line(at+Vector3.UP,p.position+Vector3.UP): return
		# As in a real turn, stop giving the nav driver a new yaw until
		# the shoulder control hands its heading back.
		Input.action_release("forward")
		p.yaw=atan2(delta.x,delta.z); p.pitch=0.; p.face_yaw(p.yaw)
		key(KEY_ALT,true,true)
		await super.step(21)
		for i in 21:
			if c.public.five_day.world.rain.mode=="held": break
			await super.step()
		if not moods.has(s.event):
			photo("D1-05-rear")
			check(p.shoulder.applied and c.public.five_day.world.rain.mode=="held","physical Alt stops the red keeper")
		var before=Ground.read(c.public.five_day.world.rain.at)
		await super.step(26)
		if not moods.has(s.event):
			moods[s.event]=true
			check(before.distance_to(Ground.read(c.public.five_day.world.rain.at))<.03,"watching keeps both boots in place")
		key(KEY_ALT,false,true)
		await super.step(14)
		cooldown=s.age+1.61
	elif s.event==Rain.ASH and s.mode=="call":
		Input.action_release("forward")
		key(KEY_CTRL,true,true)
		for i in 271:
			var live=c.public.five_day.world.rain
			if live.mode not in ["call","listen"]: break
			await super.step()
		if not moods.has(s.event):
			moods[s.event]=true
			check(p.crouching and c.public.five_day.world.rain.quiet>=1,"the actual crouch and silence deny the listener a charge")
		key(KEY_CTRL,false,true)
		await super.step(10)

func physical(task_id: String,move_to_station: bool=true) -> bool:
	var tag=str(c.public.five_day.event)
	var branch=tag+"/"+task_id
	if branch in ["D1-05/flashlight","D2-03/register"]: await save_checkpoint("before-"+tag)
	if branch in ["D1-05/store","D2-03/charge"]: early[tag]=p.health
	var ok=await super.physical(task_id,move_to_station)
	if not ok: return false
	if branch in ["D1-05/paper_map","D2-03/power"]:
		await save_checkpoint("rain-"+tag)
		check(c.public.five_day.world.get("rain",{}).get("mode","")=="track","actual pickup arms the return, not an immediate attack")
	if branch not in ["D1-05/store","D2-03/charge"]: return true
	var path=history.get(tag,[])
	check("wake" in path and "closing" in path and street_lights.has(tag),"physical keeper takes the real road on "+tag)
	check(prints.has(tag),"local street receives a visible shadow on "+tag)
	check(commands.has(tag),"a usable response appears on the live footer on "+tag)
	if not manual:
		check(moods.has(tag) and outcomes.get(tag,"") in ["gate","silence","distance","cover"],"the intended counter works on "+tag)
		check(p.health>=early[tag]-.01,"the escape avoids damage")
	else:
		check(p.health>=maxf(1.,early[tag]-12.01),"walking through the warning cannot cause a chain of hits")
	check(not p.downed and not p.captured and not c.failure,"a real return still delivers the kit")
	return true

func route():
	manual=OS.get_environment("FLOOR_PROTOCOL_RAIN_RESPONSE")=="walk"
	process_frame.connect(watch)
	var f=c.public.five_day
	if Rain.leg(f)==Rain.INK:
		if not await physical("store"): return
		if not await physical("rest"): return
	if not (current_endpoint()=="D2-01" and not wants_after("D2-01")):
		await super.route()
	process_frame.disconnect(watch)
	print("RAIN sequence ",history," choices=",moods," results=",outcomes," personal=",route_cards)
