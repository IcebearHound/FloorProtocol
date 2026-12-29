extends RefCounted
## A live, per-person detour and a durable answer. The campaign saves
## only the answer. Paused, late and reconnected peers cannot replay a hit.
const Stage=preload("res://scripts/campaign/drum_descent.gd")
const Glance=preload("res://scripts/campaign/drum_glance.gd")
const Facade=preload("res://scripts/campaign/living_frontage.gd")
const House=preload("res://scripts/campaign/pulsing_room.gd")
var facade: Facade
var circuit: House
var storm=preload("res://scripts/campaign/updraft.gd").new()
var wake=preload("res://scripts/campaign/walking_wake.gd").new()
var stalker=preload("res://scripts/campaign/rain_stalker.gd").new()
var delivery=preload("res://scripts/campaign/return_receipt.gd").new()
var other=preload("res://scripts/campaign/other_resident.gd").new()
var lost=preload("res://scripts/campaign/lost_steps.gd").new()
var dip={}
var occupant
var stage: Stage
var glance: Glance
var desired=1
var mouse=0.
var lever=false
var pad=false
var age=0.

func snapshot() -> Dictionary:
	var live={}
	if not lost.row.is_empty(): live.lost=lost.row
	if not dip.is_empty(): live.dip=dip
	if not storm.front.is_empty(): live.front=storm.front
	if not wake.wave.is_empty(): live.wave=wake.wave
	if not stalker.row.is_empty(): live.trail=stalker.row
	if not delivery.line.is_empty(): live.receipt=delivery.line
	var guest=other.snapshot()
	if not guest.is_empty(): live.guest=guest
	return live

func weather(c) -> Dictionary:
	return storm.front if c.game.authority else c.public.get("inbreath",{}).get("front",{})

func procession(c) -> Dictionary:
	return wake.wave if c.game.authority else c.public.get("inbreath",{}).get("wave",{})

func trail(c) -> Dictionary:
	return stalker.row if c.game.authority else c.public.get("inbreath",{}).get("trail",{})

func guide(c) -> Array:
	var steps=trail(c)
	if steps.get("phase")=="draw" and is_instance_valid(c.game.local_player) and c.game.local_player.peer_id==steps.peer:
		return ["湿脚印","两只脚并拢了。","往旁边闪开！"]
	if not lost.row.is_empty(): return lost.guide(c)
	var hint=other.guide(c)
	if not hint.is_empty(): return hint
	if c.public.five_day.event=="D2-01": return delivery.guide(c.public.five_day)
	if c.public.five_day.event=="D4-02": return wake.guide(procession(c),c.game.local_player)
	return storm.guide(weather(c),c.game.local_player)

func end_dip():
	if is_instance_valid(occupant): occupant.submerged=false
	occupant=null
	dip={}
	desired=1
	mouse=0.
	age=0.
	lever=false
	pad=false
	if is_instance_valid(stage):
		stage.hide()
		stage.queue_free()
	stage=null

func reset():
	lost.reset()
	other.reset()
	storm.reset()
	wake.reset()
	stalker.reset()
	delivery.reset()
	clear_frontage()
	clear_circuit()
	end_dip()
	if is_instance_valid(glance): glance.retire()
	glance=null

func hold(p):
	if p==occupant: return
	occupant=p
	p.submerged=true
	p.impact.pin(p)

func start(w,id: int):
	var c=w.c
	var f=c.model.data.five_day
	var p=c.game.players.get(id)
	if not c.game.authority or not dip.is_empty() or f.event!="D2-02" or f.world.has("backwash") or not f.done.has("cloth"): return
	if not is_instance_valid(p) or p.downed or p.traversing or p.restrained(): return
	dip={"id":id,"dry":posmod(int(c.model.data.get("seed",0))+int(c.model.data.total_time),3),"t":0.,"choice":-1,"at":-1.}
	c.vitals.cancel(id)
	w.inputs.erase(id)
	if p.local: w.clear_hold_attempt()
	hold(p)

func receive(w):
	var c=w.c
	if c.game.authority: return
	lost.receive(w)
	var row=c.public.get("inbreath",{}).get("dip",{})
	var p=c.game.local_player
	if not is_instance_valid(p) or int(row.get("id",-1))!=p.peer_id or c.failure or p.downed or c.public.get("five_day",{}).get("event","")!="D2-02":
		if not dip.is_empty(): end_dip()
		return
	if dip.is_empty(): w.clear_hold_attempt()
	dip=row
	hold(p)

func choose(w,id: int,value: String):
	var c=w.c
	if not c.game.authority or not c.active or c.paused or c.failure or not c.game.players.has(id): return
	if dip.get("id")!=id or dip.choice!=-1 or dip.t<Stage.FALL or dip.t>=Stage.LIMIT: return
	if c.model.data.five_day.event!="D2-02" or c.game.players[id]!=occupant or value not in ["0","1","2"]: return
	dip.choice=int(value)
	dip.at=dip.t
	c.sync_state(true)

func input(c,event: InputEvent):
	if dip.is_empty() or dip.choice!=-1 or dip.t<Stage.FALL or c.game.ui_block: return
	var direction=0
	var push=false
	if event is InputEventKey and event.pressed and not event.echo:
		pad=false
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if key in [KEY_A,KEY_LEFT]: direction=-1
		if key in [KEY_D,KEY_RIGHT]: direction=1
		push=key in [KEY_E,KEY_ENTER]
	elif event is InputEventMouseMotion:
		mouse+=event.screen_relative.x
		if absf(mouse)>106.:
			direction=signi(int(mouse))
			mouse=0.
			pad=false
	elif event is InputEventMouseButton and event.pressed:
		pad=false
		push=event.button_index==MOUSE_BUTTON_LEFT
	elif event is InputEventJoypadMotion and event.axis==JOY_AXIS_LEFT_X:
		if absf(event.axis_value)<.22: lever=false
		elif absf(event.axis_value)>.57 and not lever:
			direction=1 if event.axis_value>0. else -1
			lever=true
			pad=true
	elif event is InputEventJoypadButton and event.pressed:
		pad=true
		if event.button_index==JOY_BUTTON_DPAD_LEFT: direction=-1
		if event.button_index==JOY_BUTTON_DPAD_RIGHT: direction=1
		push=event.button_index==JOY_BUTTON_A
	if direction:
		var last=desired
		desired=clampi(desired+direction,0,2)
		if last!=desired: c.game.sound.effect("lung_drip",-25.,1.23+desired*.14)
	if push: c.request("five_return",str(desired))

func tick(w,delta: float):
	lost.tick(w,minf(delta,.1))
	other.tick(w,delta)
	if not delivery.line.is_empty() and not delivery.active(w.c.model.data.five_day): delivery.reset()
	storm.tick(w,minf(delta,.1))
	wake.tick(w,minf(delta,.1))
	stalker.tick(w,minf(delta,.1))
	if dip.is_empty(): return
	var c=w.c
	var f=c.model.data.five_day
	if not is_instance_valid(occupant) or c.game.players.get(dip.id)!=occupant or occupant.downed or f.event!="D2-02" or f.failed:
		end_dip()
		return
	dip.t+=delta
	if dip.choice<0 and dip.t>=Stage.LIMIT:
		dip.choice=(int(dip.dry)+1)%3
		dip.at=dip.t
	if dip.choice<0 or dip.t-dip.at<Stage.THROUGH: return
	var p=occupant
	var dry=dip.choice==dip.dry
	end_dip()
	f.world["backwash"]="dry" if dry else "wet"
	var note="三扇门都钉着 04。只有挂白布的那扇没敲。我出来以后，白布还在门里。" if dry else "我听见敲门声，推开门。里面的人用我的脸擦干了手。"
	w.Rules.evidence(c.model,"fourth_drum","洗衣房 · 未登记的负一层",note)
	w.Rules.publish_story_sms(c.model,"D2-02/stub","04 号 · 取件回执","取件成功。您有一件影子留在本机。" if dry else "取件成功。您带走的不是自己的影子。")
	if not dry: c.vitals.damage(p,minf(9.,maxf(0.,p.health-1.)),"",{"kind":"drain"})
	w.commit()

func veil(c):
	lost.veil(c)
	if is_instance_valid(stage): stage.visible=not (c.paused or c.failure or c.panel.visible)

func clear_frontage():
	if is_instance_valid(facade):
		facade.lower_blinds()
		facade.hide()
		facade.queue_free()
	facade=null

func clear_circuit():
	if is_instance_valid(circuit):
		circuit.hide()
		circuit.queue_free()
	circuit=null

func after_blinds(w,delta: float):
	if DisplayServer.get_name()=="headless": return
	var c=w.c
	if House.active(c.public.five_day) and is_instance_valid(c.game.local_player) and not c.home_lighting.fixtures.is_empty():
		if not is_instance_valid(circuit):
			circuit=House.new()
			w.root.add_child(circuit)
			circuit.mount(w)
		circuit.present(w,delta)
	elif is_instance_valid(circuit): clear_circuit()
	if not Facade.active(c.public.five_day) or not is_instance_valid(c.game.local_player) or w.preparation.boarding.boards.is_empty():
		if is_instance_valid(facade): clear_frontage()
		return
	if not is_instance_valid(facade):
		facade=Facade.new()
		w.root.add_child(facade)
		facade.mount(w)
	facade.present(c,delta)

func present(w,delta: float):
	if DisplayServer.get_name()=="headless": return
	var c=w.c
	var p=c.game.local_player
	if not is_instance_valid(p): return
	var f=c.public.five_day
	storm.present(w,weather(c),delta)
	wake.present(w,procession(c),delta)
	stalker.present(w,trail(c),delta)
	delivery.present(w,delivery.line if c.game.authority else c.public.get("inbreath",{}).get("receipt",{}),delta)
	other.present(w,delta)
	lost.present(w,delta)
	var state=f.world.get("laundry",{})
	var here=f.event=="D2-02" and float(state.get("loaded_at",-1))>=0. and not state.latched and is_instance_valid(w.laundry.machines) and is_instance_valid(p.camera) and is_instance_valid(w.laundry.fittings)
	if here:
		if not is_instance_valid(glance):
			glance=Glance.new()
			glance.attach(w.laundry.machines)
		var now=float(c.public.total_time)
		glance.watch(c.game.sound,p.camera.global_position,now,now-float(state.loaded_at),state.collected,delta)
	elif is_instance_valid(glance):
		glance.retire()
		glance=null
	if dip.is_empty() or occupant!=p: return
	if not is_instance_valid(stage):
		stage=Stage.new()
		p.add_child(stage)
		stage.install(dip.dry)
		pad=is_instance_valid(c.game.field_pad) and Input.get_connected_joypads().size()>0
		age=dip.t
	veil(c)
	# A guest sees continuous motion between authoritative snapshots, but
	# never gets to advance the answer deadline or guess the hit outcome.
	age=dip.t if c.game.authority else clampf(age+delta,dip.t,dip.t+.14)
	var progress=age-dip.at if dip.choice>=0 else 0.
	stage.sample(age,desired,dip.choice,progress,delta,c.game.head_bob,pad)
	stage.sound_cues(c.game.sound,age,progress,dip.choice)
