extends "res://dev/qa_nearby_sounds.gd"
## D1 in the live campaign. Use a real renderer for the settings preview,
## --audio-driver Dummy and isolated QA/profile dirs. User flags:
## --development --five-day-dev --audio-qa
func drill():
	await super.drill()
	var audio=game.sound
	var ui=audio.ui_audio
	var accepted=[]
	ui.cue_accepted.connect(func(key,group): accepted.append([key,group]))
	var at=p.global_position+Vector3(.4,1,-.75)
	for key in ["door_knock","door_pound","lift_chime","locker_tap","locker_rattle"]:
		audio.spatial(key,at,-18)
		check(audio.voices.back().stream==audio.samples[key] and audio.voices.back().global_position.distance_to(at)<.01,"live spatial contact: "+key)
	if c.panel.visible: c.close_panel()
	await create_timer(.24).timeout
	accepted.clear()
	c.handbook.open("inventory")
	check(c.panel.visible and c.handbook.page=="inventory","backpack opens via the handbook")
	check(accepted==[["open",&"inventory"]] and ui.pool[ui.cursor-1].stream==audio.samples.bag_open,"one physical zipper through the UI bus")
	await create_timer(.14).timeout
	accepted.clear()
	c.handbook.open("inventory")
	check(accepted.is_empty(),"refreshing inventory does not unzip it again")
	c.close_panel()
	check(accepted==[["close",&"inventory"]] and ui.pool[ui.cursor-1].stream==audio.samples.bag_close,"one closing zipper")
	c.close_panel()
	check(accepted.size()==1,"closing a hidden panel is silent")
	await create_timer(.2).timeout
	accepted.clear()
	c.open_panel("pause")
	check(accepted==[["open",&""]] and ui.pool[ui.cursor-1].stream==ui.samples.open,"the next panel does not borrow the bag sound")
	c.close_panel()
	await create_timer(.21).timeout
	var before=p.soles.contacts
	p.soles.local(p,c,0.,-4.2,false)
	var key="step_"+p.soles.recent+"_"+str(p.soles.last_variant)
	check(p.soles.contacts==before+1 and audio.voices.back().stream==audio.samples.get(key) and key in audio.samples,"the landing sample follows the actual floor")
	print("SOUND_ROOM surface=",p.soles.recent," checks=",floor_test.checks.size()," failures=",floor_test.failed)
