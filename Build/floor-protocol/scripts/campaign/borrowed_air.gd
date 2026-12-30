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
var lost=preload("res://scripts/campaign/lost_party.gd").new()
# Only the intake blocks the physical porthole. Once through the seal,
# each resident gets a separate clock, choice and private first-person view.
const Items=preload("res://scripts/campaign/physical_items.gd")
var drums={}
var captives={}
var poses={}
var dip={}
var occupant
var stage: Stage
var glance: Glance
var desired=1
var mouse=0.
var lever=false
var pad=false
var age=0.

func snapshot(event: String="") -> Dictionary:
	var live={}
	if not lost.paths.is_empty(): live.lost=lost.snapshot()
	# A timeout has no durable evidence. Late observers must still know
	# that the host won't start another road during this walk.
	if event=="D3-03" and lost.skipped.has(lost.Path.ROAD): live.road_skipped=true
	if not drums.is_empty(): live.drums=drums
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
	if not lost.paths.is_empty(): return lost.guide(c)
	var hint=other.guide(c)
	if not hint.is_empty(): return hint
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
	clear_drums()
	if is_instance_valid(glance): glance.retire()
	glance=null

func clear_drums():
	for id in captives.keys(): release(id)
	for id in poses.keys(): restore_pose(id)
	drums={}
	end_dip()

func release(id: int):
	if captives.has(id):
		var p=captives[id].player
		if is_instance_valid(p): p.submerged=false
		captives.erase(id)
	if dip.get("id")==id: end_dip()
	drums.erase(id)
	restore_pose(id)

func drawing_id() -> int:
	for row in drums.values():
		if row.t<Stage.INTAKE: return row.id
	return 0

func drawing() -> float:
	var id=drawing_id()
	return drums[id].t if id else -1.

func start(w,id: int):
	var c=w.c
	var f=c.model.data.five_day
	var p=c.game.players.get(id)
	if not c.game.authority or f.event!="D2-02" or f.done.has("coat") or not f.done.has("cloth"): return
	if not is_instance_valid(p) or p.downed or p.traversing or p.restrained() or drawing()>=0.: return
	var owner=str(c.member_tokens.get(id,""))
	if owner.length()!=64 or f.world.laundry.taken.has(owner) or drums.has(id): return
	for seat in captives.values():
		if seat.owner==owner: return
	drums[id]={"id":id,"dry":posmod(int(c.model.data.get("seed",0))+int(c.model.data.total_time)+id,3),"t":0.,"choice":-1,"at":-1.}
	captives[id]={"player":p,"owner":owner}
	c.vitals.cancel(id)
	w.inputs.erase(id)
	if p.local:
		w.clear_hold_attempt()
		dip=drums[id]
		occupant=p
	p.submerged=true
	p.impact.pin(p)
	c.sync_state(true)

func receive(w,positions: Dictionary):
	var c=w.c
	if c.game.authority: return
	storm.receive(w,weather(c),positions)
	lost.receive(w)
	if c.failure or c.public.get("five_day",{}).get("event","")!="D2-02":
		if not drums.is_empty(): clear_drums()
		return
	drums=c.public.get("inbreath",{}).get("drums",{})
	for id in poses.keys():
		if not drums.has(id): restore_pose(id)
	var p=c.game.local_player
	if not is_instance_valid(p) or p.downed or not drums.has(p.peer_id):
		if not dip.is_empty(): end_dip()
		return
	if p!=occupant or dip.is_empty():
		end_dip()
		w.clear_hold_attempt()
		occupant=p
		p.submerged=true
		p.impact.pin(p)
	dip=drums[p.peer_id]

func owns(c,id: int) -> bool:
	if not captives.has(id): return false
	var seat=captives[id]
	return is_instance_valid(seat.player) and c.game.players.get(id)==seat.player and c.member_tokens.get(id)==seat.owner and not seat.player.downed

func choose(w,id: int,value: String):
	var c=w.c
	if not c.game.authority or not c.active or c.paused or c.failure or not owns(c,id): return
	var row=drums[id]
	if row.choice!=-1 or row.t<Stage.FALL or row.t>=Stage.LIMIT: return
	if c.model.data.five_day.event!="D2-02" or value not in ["0","1","2"]: return
	row.choice=int(value)
	row.at=row.t
	c.sync_state(true)

# The capsule stays pinned in the aisle. Move only the skin through the
# gasket; late viewers see an empty aisle, never another resident's overlay.
func restore_pose(id: int):
	if not poses.has(id): return
	var pose=poses[id]
	if is_instance_valid(pose.avatar): pose.avatar.transform=pose.start
	poses.erase(id)

func pose(p,delta: float) -> bool:
	var id=p.peer_id
	if not drums.has(id) or p.downed or not is_instance_valid(p.avatar):
		restore_pose(id)
		return false
	var machine=p.game.campaign.five_day.laundry.machines
	if not is_instance_valid(machine) or not machine.stations.has("washer"): return false
	var row=drums[id]
	if not poses.has(id) or poses[id].avatar!=p.avatar:
		restore_pose(id)
		poses[id]={"avatar":p.avatar,"start":p.avatar.transform,"age":row.t}
	var shot=poses[id]
	shot.age=row.t if p.game.authority else clampf(shot.age+delta,row.t,row.t+.14)
	var bend=smoothstep(.14,.83,shot.age)
	var drag=smoothstep(.56,1.24,shot.age)
	var portal=machine.global_transform*machine.socket()
	var frame=portal.orthonormalized()
	var reach=frame*Vector3(0.,-.09,1.49-1.68*drag)
	var roll=Basis(Vector3.RIGHT,-PI*.53)*Basis(Vector3.UP,PI)
	var goal=Transform3D(frame.basis*roll,reach)
	var start=p.global_transform*shot.start
	var at=start.interpolate_with(goal,bend)
	at.basis=at.basis.scaled(Vector3.ONE*lerpf(1.,.012,drag))
	p.avatar.global_transform=at
	return true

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
	if drums.is_empty(): return
	var c=w.c
	var f=c.model.data.five_day
	if f.event!="D2-02" or f.failed:
		clear_drums()
		return
	for id in drums.keys():
		if not owns(c,id):
			release(id)
			c.sync_state(true)
			continue
		var row=drums[id]
		row.t+=delta
		if row.choice<0 and row.t>=Stage.LIMIT:
			row.choice=(int(row.dry)+1)%3
			row.at=row.t
		if row.choice<0 or row.t-row.at<Stage.THROUGH: continue
		var p=captives[id].player
		var owner=captives[id].owner
		var dry=row.choice==row.dry
		release(id)
		if f.world.laundry.taken.has(owner): continue
		f.world.laundry.taken[owner]="dry" if dry else "wet"
		var kit=Items.bag(c.model.data,owner)
		kit.returned_coat=int(kit.get("returned_coat",0))+1
		if not dry: c.vitals.damage(p,minf(9.,maxf(0.,p.health-1.)),"",{"kind":"drain"})
		# Commit the item and the claim together, even while another person
		# is still under water. Pending pulls never enter a save file.
		w.commit()
		c.introduce_items(id,[{"key":"returned_coat","count":1}])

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
		stage.install(dip.dry,p.name_tag,p.arm_motion.hand.finish)
		pad=is_instance_valid(c.game.field_pad) and Input.get_connected_joypads().size()>0
		age=dip.t
	veil(c)
	# A guest sees continuous motion between authoritative snapshots, but
	# never gets to advance the answer deadline or guess the hit outcome.
	age=dip.t if c.game.authority else clampf(age+delta,dip.t,dip.t+.14)
	var progress=age-dip.at if dip.choice>=0 else 0.
	stage.sample(age,desired,dip.choice,progress,delta,c.game.head_bob,pad)
	stage.sound_cues(c.game.sound,age,progress,dip.choice)
