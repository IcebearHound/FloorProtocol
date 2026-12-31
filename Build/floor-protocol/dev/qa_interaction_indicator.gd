extends "res://dev/qa_five_day_hatch_care.gd"
const Feedback=preload("res://scripts/interaction_feedback.gd")
class ReviewPointer extends "res://scripts/pointer_policy.gd":
	func gameplay(): return true
	func owns_focus(): return true
	func _desktop_capture_allowed(): return false
var indicator
func key_event(code: int,pressed: bool):
	var event=InputEventKey.new(); event.physical_keycode=code; event.keycode=code; event.pressed=pressed; Input.parse_input_event(event); Input.flush_buffered_events()

func run():
	root.unfocusable=true
	game=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await frames(); c=game.campaign
	c.model.save_path="user://qa-interaction-indicator.json"; await game.campaign_loading.begin(false); await frames()
	game.set_process(false); game.set_physics_process(false); game.hud.set_process(false); c.set_process(false); game.local_player.set_physics_process(false)
	game.set_process_input(false); game.set_process_unhandled_input(false); game.local_player.set_process_unhandled_input(false)
	c.model.begin_five_day(204); c.public=c.model.public_view(); c.Layout.assign(c); c.update_stage(); await frames()
	indicator=c.interaction_indicator; var p=game.local_player; var w=c.five_day; var f=c.model.data.five_day
	check(is_instance_valid(indicator) and is_instance_valid(game.hud.interaction_indicator),"both gameplay HUDs own the shared indicator")
	check(indicator.mouse_filter==Control.MOUSE_FILTER_IGNORE and indicator.find_children("*","Control",true,false).all(func(control): return control.mouse_filter==Control.MOUSE_FILTER_IGNORE and control.focus_mode==Control.FOCUS_NONE),"indicator never consumes mouse capture or QTE input")
	# Pliers are now a hand-to-hand exchange. Check a real three-second
	# physical hold, with a distinct attempt acknowledgement and progress.
	game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	var original=w.Rules.find_task(c.public,"pliers")
	check(original.mode=="interact" and Feedback.campaign(c,"repairer").is_empty(),"handing over pliers is no longer a long press")
	w.Rules.enter(c.model,"D3-06")
	var task=w.Rules.find_task(c.model.data,"dispose")
	for need in task.needs: f.done[need]=true
	f.items.contaminated_parcel=true
	c.public=c.model.public_view(); var target=w.physical_key(task.station)
	var data=Feedback.campaign(c,target)
	check(data.get("id","")=="dispose" and data.seconds==3 and data.status=="idle","long-press cue is visible before pressing E")
	check(Feedback.campaign(c,"phone").is_empty(),"ordinary tap interactions do not show a hold")
	f.holds.dispose={"actor":1,"station":task.station,"progress":1.2}; c.public=c.model.public_view()
	data=Feedback.campaign(c,target); check(is_equal_approx(data.get("progress",0),.4) and data.status=="paused","server progress is retained and pause is explicit")
	key_event(KEY_E,true); w.local_hold="dispose"; w.hold_event="D3-06"
	data=Feedback.campaign(c,target)
	check(data.get("status","")=="pending" and is_equal_approx(data.progress,.4),"pressing alone cannot advance a pending hold")
	w.hold_attempt.state="accepted"
	data=Feedback.campaign(c,target); check(data.get("status","")=="active" and is_equal_approx(data.progress,.4),"confirmed hold highlights E without inventing progress")
	indicator.present(data); await frames()
	check(indicator.visible and indicator.amount_label.text.contains("1.8 秒") and is_equal_approx(indicator.bar.value,.4),"hold ring uses real remaining work and percentage")
	f.holds.dispose.actor=2; c.public=c.model.public_view(); data=Feedback.campaign(c,target)
	check(data.get("status","")=="waiting","another player's hold is identified as teammate work")
	key_event(KEY_E,false)
	var release=InputEventKey.new(); release.physical_keycode=KEY_E
	c.input(release) # Input dispatch is disabled above; do not wait for a physics tick.
	check(w.local_hold.is_empty() and w.hold_attempt.is_empty(),"release immediately retires the local attempt")
	f.holds.dispose.actor=1; f.done.dispose=true; c.public=c.model.public_view()
	check(Feedback.outcome(game,indicator.current)=="complete","task completion is confirmed by the authoritative done flag")
	indicator.present({},"complete"); check(indicator.status_label.text=="✓ 已完成" and indicator.bar.value==1,"successful work leaves a short completion receipt")
	indicator.reset(); c.paused=true; c.update_interaction_indicator(target); check(not indicator.visible,"pause hides and clears the indicator"); c.paused=false
	# Trapped players get a timing dial even without a valid aim target.
	c.State.FiveDay.enter(c.model,"D5-06")
	# A new model does not yet have a campaign scene. Construct the same
	# initial world as FiveDay.setup before entering the hatch sequence.
	f.world={"actors":{},"cargo":{},"serial":0}
	w.initialize_event(); c.public=c.model.public_view()
	p.position=w.approach("hatch_pin"); w.hatch_struggle.state().grabbed=true; w.hatch_struggle.escape.start(1)
	f.injury={"actor":1,"token":c.member_tokens[1]}; f.pressure=42; c.public=c.model.public_view()
	var escape=w.hatch_struggle.escape.state()
	var dial=preload("res://scripts/campaign/hatch_dial.gd")
	escape.clock=escape.target*dial.period(escape); c.public=c.model.public_view()
	data=Feedback.campaign(c,"")
	check(data.kind=="qte" and data.key=="空格" and data.step==0 and data.pressure==42 and is_equal_approx(data.needle,data.target),"timing cue projects the host needle and pressure without aiming")
	indicator.present(Feedback.hold("pin","插入最终固定销",3,2.9,true,"five_day")); indicator.present(data,"complete")
	check(indicator.current.source=="escape" and indicator.result_until==0,"urgent QTE interrupts the preceding hold completion receipt")
	await frames()
	check(indicator.escape_cue.is_visible_in_tree() and not indicator.inset.visible,"the needle replaces the old rectangular hold bar")
	var base=data.width
	escape.support="tool"; c.public=c.model.public_view()
	check(Feedback.campaign(c,"").width>base,"seated tool widens the drawn arc")
	escape.support=""; escape.clock=.1
	dial.press(escape,escape.round,0.); c.public=c.model.public_view(); data=Feedback.campaign(c,"")
	check(data.beat=="miss" and data.misses==1 and data.step==0,"first miss leaves a persistent lethal warning")
	dial.advance(escape,dial.FLINCH,0.); escape.clock=escape.target*dial.period(escape)
	dial.press(escape,escape.round,0.); dial.advance(escape,dial.DRAW,0.); c.public=c.model.public_view()
	data=Feedback.campaign(c,""); indicator.reset(); indicator.present(data)
	check(data.step==1 and data.misses==1 and data.width<base,"second sweep narrows without erasing the first miss")
	check(w.hatch_struggle.usable(1,"five_final_pin"),"trapped-player fixture remains at the physical pin")
	var before=c.public.duplicate(true); Feedback.campaign(c,""); check(c.public==before,"UI adapter does not mutate gameplay truth")
	indicator.reset(); indicator.present(data); f.failed=true; c.public=c.model.public_view()
	check(Feedback.outcome(game,indicator.current)=="failed","real pressure failure produces failure feedback")
	f.failed=false; c.public=c.model.public_view(); p.hidden=true; c.update_interaction_indicator(""); check(not indicator.visible,"hiding clears the QTE card"); p.hidden=false
	var rail={"key":"qa_rail","phase":"climbing","distance":2.0,"points":PackedVector3Array([p.position,p.position+Vector3.UP*4]),"lengths":PackedFloat32Array([0,4])}
	data=Feedback.ladder(c,p,rail); check(data.source=="ladder" and data.key=="S" and is_equal_approx(data.progress,.5),"ladder long hold shows actual travelled rail distance")
	key_event(KEY_W,true); data=Feedback.ladder(c,p,rail); check(data.key=="W" and data.status=="active","ladder cue follows upward input"); key_event(KEY_W,false)
	var original_position=p.position; p.position=rail.points[0]+Vector3.UP*2; game.authority=false
	data=Feedback.ladder(c,p,rail); check(is_equal_approx(data.progress,.5),"remote ladder progress projects the replicated position onto the real rail")
	game.authority=true; p.position=original_position
	rail.phase="closing"; data=Feedback.ladder(c,p,rail); check(data.status_text.contains("合盖") and data.seconds==0,"ladder closing phase reports the real cover animation")
	# The shared facility meter uses each system's real duration, fixing the
	# old generic 3-second assumption for subway checks and engineer valves.
	game.state.facility_done={}; game.state.power_done=true; p.hold_key="facility_office"; p.hold_progress=2.5; p.task_hold=true; p.task_target="facility_office"
	data=Feedback.facility(game,"facility_office"); check(data.seconds==5 and is_equal_approx(data.progress,.5),"facility work reads the catalog duration")
	game.state.power_done=false
	var locked=Feedback.facility(game,"facility_office")
	check(locked.status=="blocked","locked facility shows its prerequisite")
	indicator.reset(); indicator.present(locked)
	check(not indicator.key_label.visible and indicator.dial.accessibility_name==locked.status_text,"locked plate replaces the input with its prerequisite")
	game.state.power_done=true
	indicator.present(Feedback.hold("facility_office","提取通信授权",5,2.5,true,"facility"))
	var legend=preload("res://scripts/pad_caps.gd").label("E")
	check(indicator.key_label.text==legend and (indicator.key_label.visible or indicator.dial.accessibility_name==legend),"hold restores the control after a lock")
	indicator.present({},"complete")
	check(not indicator.key_label.visible and indicator.dial.accessibility_name=="已完成","confirmed work does not offer a second hold")
	indicator.reset()
	game.state.overheat=false
	check(Feedback.facility(game,"valve").is_empty(),"normal cooling does not offer a repair")
	game.state.overheat=true
	p.role=2; p.hold_key="valve"; p.hold_progress=.8; data=Feedback.facility(game,"valve"); check(data.seconds==1.6 and is_equal_approx(data.progress,.5),"engineer valve duration matches gameplay")
	game.state.overheat=false
	game.world.targets.supply_campaign={"title":"B-07 保管箱 · 按住 E 取回原物"}
	p.hold_key="supply_campaign"; p.hold_progress=1; data=Feedback.facility(game,"supply_campaign"); check(data.get("seconds",0)==2 and is_equal_approx(data.get("progress",0),.5),"campaign storage uses expedition's real 2-second search")
	game.subway.set_process(false); game.subway.set_enabled(true)
	game.state.campaign_mode=true
	game.state.metro={"stage":"docked","escort":-1,"at":game.state.elapsed,"verified":{},"inspected":{},"facts":{}}
	game.state.floor_stage="metro"; p.hold_key="metro_register"; p.hold_progress=.65
	data=Feedback.facility(game,"metro_register"); check(data.is_empty(),"pulse ticket owns the registration meter")
	indicator.reset(); indicator.present(Feedback.hold("preview","放进家门口任一垃圾桶",3,1.2,true,"preview")); await frames()
	print("HOLD_AREA ",indicator.get_global_rect()," end=",indicator.get_global_rect().end," title=",indicator.title_label.size," status=",indicator.status_label.size," first prompt=",c.prompt.position.y)
	check(indicator.get_global_rect().end.y<=minf(690.,c.prompt.get_global_rect().position.y),"hold card leaves room for world action prompts")
	indicator.present(Feedback.hold("wide","把店里最后一支手电筒放回去",3,1.2,true,"preview")); await frames()
	check(indicator.card_layout=="short" and indicator.title_label.get_line_count()>1 and indicator.get_global_rect().end.y<=c.prompt.get_global_rect().position.y-6,"two-line key dial still clears the first prompt and shadow")
	var long_title="安装车库外部紧急释放锁罩并检查所有固定螺栓与门框连接处"
	var view=Feedback.hold("preview",long_title,3,1.2,true,"preview"); view.kind="qte"; view.step=1; view.pressure=42
	indicator.present(view); await frames(); check(indicator.title_label.get_rect().size.x>300 and indicator.get_global_rect().end.y<748,"wrapped titles do not collide with campaign notices")
	print("INTERACTION_INDICATOR ",checks," checks ",failures.size()," failures")
	game.return_menu(); game.queue_free(); await frames(6); quit(0 if failures.is_empty() else 1)
