extends "res://dev/qa_late_care_supplies_guards.gd"
## Tiny client-shaped native nodes. No main map, render, save, or transport claim.
const Base=preload("res://dev/qa_late_care_supplies_guards.gd")
const Speech=preload("res://scripts/campaign/five_day_care_speech.gd")
const Identity=preload("res://scripts/campaign/five_day_care_identity.gd")
class ClientGame extends Base.Game:
	var reconnect_token="care-local-client"
	func _init(): authority=false
class ClientContext extends Base.Context:
	var Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
	var aimed=""
	var requests=[]
	var paused=false
	var failure=false
	func _init(): game=ClientGame.new()
	func aim(): return aimed
	func request(action,value,_station=""): requests.append([action,value])
class ClientWorld extends Base.World:
	func _init(): c=ClientContext.new()

func check_bedside_turns(w,care,p,remote,local_token,remote_token):
	var f=w.c.public.five_day
	var s=f.world.medical_care
	var saved=s.supplies
	s.clean=false; s.dirty_separated=false
	s.supplies={}
	for item in Supplies.KEYS: s.supplies[item]={"mode":"stock","holder":""}
	check(care.next_step().key==Care.BENCH and care.bench_action().value=="move:five_care_canvas","the washer is the single cloth pickup point")
	var face=preload("res://scripts/campaign/care_face.gd")
	var guide=face.read(care,Care.BENCH)
	check("右侧的储备箱盖" in guide.directions[0] and "白色急救箱" in guide.directions[1],"the card points to the lid, not the storage menu")
	s.supplies.dirty_canvas={"mode":"held","holder":remote_token}
	check(care.next_step().key=="five_care_kit" and "储备箱盖" in care.next_step().title,"patient takes the other job, partner can lift case now")
	s.supplies.medical_kit={"mode":"held","holder":local_token}
	check(care.next_step().key=="","case stays in hand while partner clears")
	s.supplies.dirty_canvas={"mode":"stock","holder":""}
	remote.downed=true
	check(care.next_step().key=="five_care_kit","without free hands, return case and clear the canvas in solo order")
	remote.downed=false
	s.clean=true; s.dirty_separated=true
	s.supplies.dirty_canvas.mode="dirty"; s.supplies.medical_kit={"mode":"clean","holder":""}
	var split=face.read(care,Care.BENCH).directions[0]
	check("密封敷料" in split and "医疗包" not in split,"only the missing packet is still marked as stock")
	s.supplies.dressing={"mode":"held","holder":remote_token}
	check("队友" in face.read(care,Care.BENCH).directions[0],"no stale stock instruction during a transfer")
	s.supplies.dressing={"mode":"clean","holder":""}
	f.done.light=true; s.lamp_fixed=true; s.light_seconds=1200.
	check(care.bench_action().value=="kit" and "拆开医疗包" in care.supplies.hint(Care.BENCH),"lit tray offers opening, never flashlight retrieval")
	w.c.aimed=Care.BENCH
	var e=InputEventKey.new(); e.physical_keycode=KEY_E; e.pressed=true
	check(care.input(e) and w.c.requests==[["five_act","D5-07/kit","medical_surface"]],"one E requests only kit opening")
	w.c.requests.clear()
	f.done.erase("light"); s.lamp_fixed=false; s.light_seconds=0.; s.supplies=saved
	f.holds.dress={"progress":1.5,"actor":p.peer_id,"token":local_token}
	check(not care.dressing_turn().handoff,"a patient is not a spare caregiver")
	var other=Player.new(); other.peer_id=37; root.add_child(other); other.position=remote.position
	w.c.game.players[37]=other
	check(care.dressing_turn().handoff,"a third, nearby player can take over")
	var previous="previous-caregiver".sha256_text()
	f.holds.dress.token=previous
	var turn=care.dressing_turn()
	check(turn.offered and not turn.mine and not turn.handoff and care.dress_hint()=="[ 按住 E ] 接手包扎","a reused local slot gets a takeover prompt, never the former helper's controls")
	f.holds.dress.token=local_token
	other.position.x=3.1
	check(not care.dressing_turn().handoff,"no unreachable handoff")
	f.holds.dress.actor=37; f.holds.dress.token=previous
	s.rotation.live[previous]=37
	check(care.dressing_turn().waiting,"another caregiver owns the ongoing treatment")
	s.rotation.live.erase(previous)
	var replacement="replacement-caregiver".sha256_text()
	s.rotation.live[replacement]=37
	check(care.dressing_turn().offered and not care.dressing_turn().waiting,"a replacement on the former helper's remote slot does not block other helpers")
	s.rotation.live.erase(replacement)
	w.c.game.players.erase(37); other.queue_free()
	f.holds.dress.actor=remote.peer_id; f.holds.dress.token=remote_token
	check(care.dressing_turn().offered,"an old solo hold becomes available to the new helper")
	w.c.game.local_player=remote
	f.done.kit=true; w.c.aimed="five_patient"
	check(care.dressing_turn().needs_helper and care.input(e) and w.c.requests.is_empty(),"patient cannot send a new self-wrap through the normal E path")
	w.c.game.local_player=p; f.done.erase("kit")
	w.c.game.players.erase(remote.peer_id)
	check(care.dressing_turn().offered and not care.dressing_turn().near,"offline patient cannot be replaced")
	w.c.game.players[remote.peer_id]=remote
	f.holds.dress.actor=37
	check(care.dressing_turn().offered and not care.dressing_turn().waiting,"disconnect frees existing progress")
	f.holds.erase("dress")

func run():
	var w=ClientWorld.new(); var care=Care.new(); w.care=care; care.c=w.c; care._world=weakref(w); care.supplies._care=weakref(care); care.speech._care=weakref(care); care.rest._care=weakref(care)
	var local_token=w.c.game.reconnect_token.sha256_text(); var remote_token="care-remote-client".sha256_text()
	var s={"clean":true,"dirty_separated":true,"lamp_fixed":false,"light_seconds":0.0,"opened":false,"consumed":false,"record":{},"comfort":false,"guidance":"nurse","rotation":{"members":{},"live":{local_token:17,remote_token:29},"active":false}}
	w.c.public={"five_day":{"event":"D5-07","event_seconds":3.0,"failed":false,"branches":{"power_priority":"power_light"},"done":{},"holds":{},"injury":{"token":remote_token,"actor":29},"world":{"medical_care":s,"reserve":{"goods":{}}}},"supplies":{"water":1}}
	w.c.model.data=w.c.public.duplicate(true)
	care.supplies.ensure(); s.supplies=care.state().supplies.duplicate(true)
	var p=Player.new(); p.peer_id=17; p.game=w.c.game; root.add_child(p); p.position=Vector3(0,0,1.2)
	var remote=Player.new(); remote.peer_id=29; remote.local=false; remote.game=w.c.game; root.add_child(remote); remote.position=Vector3(1,0,1.2)
	w.c.game.players={17:p,29:remote}; w.c.game.local_player=p; w.c.game.campaign=w.c
	for key in Supplies.KEYS.values()+["five_care_dirty"]:
		var area=Area3D.new(); root.add_child(area); w.c.targets[key]=area
	for item in Supplies.KEYS:
		var object=MeshInstance3D.new(); object.mesh=BoxMesh.new(); root.add_child(object); care.models[item]=object; care.supplies.resting_bases[item]=object.basis; care.supplies.homes[item]=Vector3(-1,1,0); care.supplies.clean_points[item]=Vector3(1,1,0)
	check(w.c.member_tokens.is_empty(),"fixture matches real client's private token table")
	check_bedside_turns(w,care,p,remote,local_token,remote_token)
	s.supplies.medical_kit={"mode":"held","holder":local_token}
	p.inventory.equipped="care_kit"; w.c.aimed="five_medical_surface"; var press=InputEventKey.new(); press.physical_keycode=KEY_E; press.pressed=true
	check(care.supplies.hint(w.c.aimed)=="[ E ] 放下密封医疗包","client sees ordinary clean shelf placement hint")
	check(care.supplies.input(press) and w.c.requests==[["five_medical","move:five_medical_surface"]],"actual client E routes placement to unchanged host request")
	check(care.supplies.hint("five_care_kit")=="[ E ] 放回密封医疗包","client sees ordinary stock return hint")
	care.supplies.visuals()
	check(care.models.medical_kit.global_position.distance_to(care.supplies.hand(p))<.001,"original held kit follows client's actual hand")
	check(preload("res://scripts/held_item_state.gd").new().desired(p)=="none","client cannot display torch and care kit in one hand")
	p.inventory.equipped="flashlight"; remote.inventory.equipped="care_kit"
	s.supplies.medical_kit={"mode":"held","holder":remote_token}; care.supplies.visuals()
	remote.inventory.equipped="flashlight"
	check(care.models.medical_kit.global_position.distance_to(care.supplies.hand(remote))<.001,"client sees teammate holding original kit at teammate's hand")
	var patient=care.speech.source({"key":"patient_reply","token":remote_token})
	check(patient.get("player")==remote,"client patient voice source resolves original remote patient")
	var helper=care.speech.source({"key":"helper_hold","token":local_token})
	check(helper.get("player")==p,"client caregiver voice resolves actual local caregiver")
	s.rotation.live.erase(remote_token); check(care.speech.source({"key":"patient_reply","token":remote_token}).is_empty(),"missing roster mapping never attaches speech to wrong person")
	s.rotation.live[remote_token]=29; w.c.game.players.erase(29)
	check(care.speech.source({"key":"patient_reply","token":remote_token}).is_empty(),"disconnected peer's stale public mapping cannot bind voice")
	w.c.game.players[29]=remote
	check(Identity.token(w.c,17)==local_token and Identity.token(w.c,29)==remote_token,"read-only helper resolves local reconnect hash and published teammate identity")
	var saved_live=s.rotation.live.duplicate(true); s.rotation.live={}
	check(Identity.token(w.c,17)==local_token and Identity.token(w.c,29).is_empty(),"first client snapshot without live still resolves self, never guesses teammate")
	s.rotation.live=saved_live
	var f=w.c.public.five_day
	var face=preload("res://scripts/campaign/care_face.gd")
	var tag=face.read(care,"five_patient")
	check(tag.controls.size()==1 and tag.controls[0][1]=="settle" and not str(tag).contains("污染帆布"),"patient tag offers real posture support without an unequipped bottle or repeated shelf instructions")
	w.c.aimed="five_patient"; w.c.requests=[]
	var click=InputEventMouseButton.new(); click.button_index=MOUSE_BUTTON_LEFT; click.pressed=true
	check(care.input(click) and w.c.requests==[["five_medical","settle"]],"client click requests one direct support action with water still in stock")
	var input=InputEventKey.new(); input.keycode=KEY_E; input.pressed=true; input.echo=true
	check(not care.input(input) and w.c.requests.size()==1,"repeated key cannot submit another support request")
	input.echo=false; input.keycode=KEY_E
	w.c.public.supplies.water=0
	check(care.hint("five_patient").begins_with("[ E ]") and care.input(input) and w.c.requests.back()[1]=="settle","no-water player can sit without a menu")
	w.c.public.supplies.water=1
	w.c.public.physical_items={"members":{"17":local_token},"bags":{}}
	s.supplies.water={"mode":"held","holder":local_token}
	p.inventory.equipped="care_water"
	check(care.input(input) and w.c.requests.back()[1]=="give_water","the original bottle in hand changes E to giving water")
	p.inventory.equipped="flashlight"; s.supplies.water={"mode":"stock","holder":""}
	input.keycode=KEY_SPACE; w.c.requests=[]
	s.rotation.members={remote_token:{"ready":true},local_token:{"ready":false}}
	check(not care.rest.input(input) and w.c.requests.is_empty(),"unready local player cannot revoke teammate consent with Space")
	var ready_state=s.duplicate(true)
	ready_state.consumed=true; ready_state.record={"time":45}; ready_state.comfort=true
	ready_state.lamp_fixed=true; ready_state.light_seconds=20.
	w.c.public.five_day.world.medical_care=ready_state
	check(face.read(care,"bath").controls[0][1]=="rest_ready" and care.rest.hint()=="[ E ] 准备轮班" and "1 / 2" in care.rest.watch_goal(ready_state.rotation).title,"one watch entry appears when the bedside is ready")
	for field in ["consumed","record","lamp_fixed","light_seconds","comfort"]:
		var value=ready_state[field]
		ready_state[field]={} if field=="record" else 0. if field=="light_seconds" else false
		var watch=face.read(care,"bath")
		check(watch.controls.is_empty() and not watch.blocker.is_empty() and watch.blocker==care.rest.hint(),"no unusable watch shortcut without "+field)
		ready_state[field]=value
	w.c.public.five_day.world.medical_care=s
	s.rotation.members[local_token].ready=true
	tag=face.read(care,"bath")
	check(tag.controls.size()==1 and tag.controls[0][1]=="rest_cancel" and care.rest.input(input) and p.jump_consumed and w.c.requests==[["five_medical","rest_cancel"]],"ready identity has only the withdrawal action")
	s.rotation.members={}
	var lamp=face.read(care,"five_medical_lamp")
	check(not lamp.fixed and lamp.controls.is_empty(),"lamp shows actual lamp state without offering a battery for a missing lamp")
	s.record={"time":45,"part":"前臂","used":["密封敷料"]}; tag=face.read(care,"five_medical_card")
	check(tag.title=="伤情记录" and tag.rows[0][1]=="00:45" and tag.rows[2][1]=="密封敷料" and tag.controls.is_empty(),"written tag retains the real time and consumed supplies")
	s.record={}; tag=face.read(care,"five_medical_card")
	check(str(tag.rows).contains("污染帆布") and tag.controls.size()==1 and tag.controls[0][1]=="guidance_card","unwritten guide retains useful supply instructions and original nurse fallback")
	tag=face.read(care,"five_medical_surface")
	check(str(tag.rows).contains("密封敷料") and tag.controls.all(func(row):return row[1]!="dirty"),"shelf retains instructions but removes purely instructional dirty option")
	care.request(17,"dirty")
	check(str(w.c.messages).contains("污染帆布属于另一侧"),"production wrong-material request keeps specific nonlethal feedback")
	check(Care.new().hint("five_medical_lamp").is_empty(),"unbound medical controller safely emits no prompt")
	f.done.light=true; w.c.aimed="five_medical_lamp"; w.c.requests=[]
	check(care.hint(w.c.aimed)=="[ E ] 固定手电","completed cooperative handheld light exposes original fixation key")
	check(care.input(press) and w.c.requests==[["five_medical","fix_light"]],"same actual E input uses unchanged battery-guarded fixation request")
	s.lamp_fixed=true
	check(care.hint(w.c.aimed).is_empty(),"fixed lamp no longer offers fixation hint")
	s.light_seconds=540.; s.mounted_flashlight={"mounted":true,"token":local_token}; w.c.requests=[]
	check(face.read(care,w.c.aimed).controls[0][1]=="take_light" and care.input(press) and w.c.requests==[["five_medical","take_light"]],"the lamp panel and aimed retrieval use a separate request from fixation")
	s.mounted_flashlight.token=remote_token
	check(face.read(care,w.c.aimed).controls.is_empty(),"a helper cannot see the other owner's retrieval control")
	s.erase("mounted_flashlight"); s.light_seconds=0.
	s.lamp_fixed=false; f.event="E-01"
	check(care.hint(w.c.aimed).is_empty(),"fixation hint is absent outside medical event")
	f.event="D5-07"; f.done.erase("light")
	check(care.hint(w.c.aimed).is_empty(),"unfinished light task retains its original task prompt")
	care.speech.pending=[{"key":"patient_reply","token":remote_token,"at":3.0,"_epoch":Speech.epoch(f),"_received":Time.get_ticks_msec()}]
	s.rotation.live.erase(remote_token)
	check(care.speech.next_cue(s,f).is_empty() and care.speech.pending.size()==1,"missing identity retains pending patient cue instead of consuming it")
	s.rotation.live[remote_token]=29
	var ready=care.speech.next_cue(s,f)
	check(ready.get("origin",{}).get("player")==remote and care.speech.pending.is_empty(),"mapping arrival releases pending cue once at real patient")
	check(care.speech.next_cue(s,f).is_empty(),"resolved cue cannot replay on next visual frame")
	care.speech.pending=[{"key":"patient_reply","token":remote_token,"at":0.0,"_epoch":Speech.epoch(f),"_received":Time.get_ticks_msec()}]; f.event_seconds=6.0; s.rotation.live.erase(remote_token)
	check(care.speech.next_cue(s,f).is_empty() and care.speech.pending.is_empty(),"source event age expires missing identity cue after five seconds")
	f.event_seconds=3.0
	care.speech.pending=[{"key":"patient_reply","token":remote_token,"at":3.0,"_epoch":Speech.epoch(f),"_received":Time.get_ticks_msec()-6000}]
	check(care.speech.next_cue(s,f).is_empty() and care.speech.pending.is_empty(),"real-time expiry bounds wait even when story clock is stalled")
	s.rotation.live[remote_token]=29
	care.speech.pending=[{"key":"patient_reply","token":remote_token,"at":3.0,"_epoch":"D5-07:other-injury:90","_received":Time.get_ticks_msec()}]
	check(care.speech.next_cue(s,f).is_empty() and care.speech.pending.is_empty(),"different injury epoch cancels delayed cue")
	care.speech.pending=[{"key":"patient_reply","token":remote_token,"at":3.0}]; f.injury.treated=true
	check(care.speech.next_cue(s,f).is_empty() and care.speech.pending.is_empty(),"treated wound cancels expired patient instruction")
	f.injury.treated=false; care.speech.pending=[{"key":"helper_hold","token":local_token,"at":3.0}]; f.holds.dress={"token":remote_token}
	check(care.speech.next_cue(s,f).is_empty() and care.speech.pending.is_empty(),"handoff cancels old helper speech before binding source")
	care.speech.pending=[{"key":"patient_reply","token":remote_token,"at":3.0}]; f.event="E-01"; care.speech.visuals()
	check(care.speech.pending.is_empty(),"leaving medical event clears delayed cue")
	f.event="D5-07"
	check(Speech.valid([{"key":"patient_reply","token":remote_token}]) and Speech.valid([{"key":"patient_reply","token":remote_token,"at":3.0}]) and not Speech.valid([{"key":"patient_reply","token":remote_token,"at":INF}]),"old cue saves remain valid and optional source time rejects nonfinite values")
	care.surface=Vector3(0,1,0); remote.position=Vector3(.15,0,1.2); s.supplies.medical_kit={"mode":"held","holder":remote_token}
	check(care.lamp_holder(17,w.c.public)==0,"client lighting view excludes actual teammate whose hand holds supply")
	s.supplies.medical_kit={"mode":"stock","holder":""}
	check(care.lamp_holder(17,w.c.public)==29,"client lighting view recognizes free actual teammate beam")
	w.c.game.authority=true; w.c.member_tokens={17:local_token,29:remote_token}
	w.c.model.data.five_day.world.medical_care.rotation.erase("live"); care.rest.initialize()
	check(care.rest.state().live=={local_token:17,remote_token:29},"host initialize publishes identities before first visual or speech cue")
	w.c.game.players.erase(29); care.rest.initialize()
	check(not care.rest.state().live.has(remote_token),"initialization filters disconnected peer from current roster")
	w.c.game.players[31]=remote; remote.peer_id=31; w.c.member_tokens.erase(29); w.c.member_tokens[31]=remote_token; care.rest.initialize()
	check(care.rest.state().live[remote_token]==31,"old save initialization maps same injury identity to reconnected peer")
	w.c.member_tokens.erase(17); s.rotation.live[local_token]=17
	check(Identity.token(w.c,17).is_empty(),"host cannot authorize missing private token from client-style local fallback or public live")
	w.c.game.authority=false
	s.supplies.medical_kit={"mode":"stock","holder":""}
	check(preload("res://scripts/held_item_state.gd").new().desired(p)=="flashlight","placing supply restores client's original equipment")
	for object in care.models.values(): object.queue_free()
	for node in w.c.targets.values(): node.queue_free()
	w.c.game.campaign=null; p.game=null; remote.game=null; p.queue_free(); remote.queue_free()
	print("CARE_CLIENT_IDENTITY ",checks," checks ",failures," failures")
	quit(0 if failures==0 else 1)
