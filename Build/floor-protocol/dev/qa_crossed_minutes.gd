extends "res://dev/qa_source_pair.gd"
## Both scenes use their original save. Click the actual clocks; no simulated
## notifications, RPCs, conversation inserts or time jumps.
const Minutes=preload("res://scripts/campaign/crossed_minutes.gd")
var seen=false

func route():
	if c.public.five_day.event=="D1-02":
		if not await read_aunt_sms(): return
	else:
		await super.route()
	check(seen,"the two-minute echo was reached from normal controls")

func pair():
	return c.panel.find_child("CrossedMinutes",true,false)

func current_button():
	var echo=pair()
	return echo.key if echo else null

func capture_endpoint(tag: String="endpoint"):
	await super.capture_endpoint(tag)
	if not tag in ["aunt-sms","refuge-device-correction"]: return
	var fm=tag=="refuge-device-correction"
	var stage="receiver" if fm else "handset"
	var f=c.public.five_day
	var original=f.messages.duplicate(true)
	if not check(Minutes.stamps(f).size()==3 and Minutes.stamps({"messages":original.slice(0,2)}).is_empty(),"no fourth or reconstructed SMS"): return
	var echo=pair()
	if not check(echo and echo.is_visible_in_tree() and echo.age<0 and echo.fm==fm,"quiet clock pair at "+stage): return
	if fm:
		if not check(echo.left==Minutes.Film.wire_time(f.codes) and echo.right==Minutes.Film.correction_time(f.codes),"both times sourced from the actual programmes"): return
	else:
		if not check(echo.left==original[0].time and echo.right==original[2].time,"received time differs from the last stamp"): return
	if not await opening_click(current_button(),"align the two stamps",current_button): return
	echo=pair()
	if not check(echo and echo.age>=0,"on-screen clock has responded"): return
	for i in 160:
		if not is_instance_valid(echo) or echo.age>1.58: break
		await step()
	if not check(is_instance_valid(echo) and echo.face.is_visible_in_tree() and echo.age>1.34,"visible local afterimage"): return
	var bounds=echo.get_global_rect()
	var frame=c.panel.get_global_rect() if fm else c.handbook.phone.apps.chat_scroll.get_global_rect()
	if not check(frame.grow(1.).encloses(bounds) and bounds.grow(1.).encloses(echo.face.get_global_rect()),"both the button and portrait fit"): return
	await super.capture_endpoint(stage+"-echo")
	if fm:
		if not check(not c.public.five_day.done.has("correction"),"echo did not grant a correction receipt"): return
		key(KEY_C); key(KEY_C,false); await step(3)
		if not check(not echo.visible and echo.age<0,"the transcript cancels the afterimage"): return
		key(KEY_C); key(KEY_C,false); await step(3)
	else:
		for i in 330:
			if not is_instance_valid(echo) or echo.age<0: break
			await step()
		if not check(is_instance_valid(echo) and not echo.face.visible and echo.age<0,"afterimage disappears without dismissing the original conversation"): return
		if not await opening_click(echo.key,"tap again"): return
		if not await opening_click(echo.key,"cancel the echo"): return
	if not check(echo.age<0 and echo.is_visible_in_tree() and not echo.face.visible and original==c.public.five_day.messages,"echo leaves every authored message alone"): return
	seen=true
