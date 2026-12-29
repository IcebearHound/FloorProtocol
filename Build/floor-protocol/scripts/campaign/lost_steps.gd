extends RefCounted
## One missing traveller. The neighbours still inhabit the original street
## and can lead them home. No private floor, movement or lock enters a save.
const Path=preload("res://scripts/campaign/lost_stride.gd")
const Motion=preload("res://scripts/pad_motion.gd")
const Street=preload("res://scripts/campaign/updraft.gd")
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const Passage=preload("res://scripts/campaign/lost_passage.gd")
const Witness=preload("res://scripts/campaign/lost_witness.gd")
const BEAM_OFFSET=Vector3.UP*1.32
const BEAM_RANGE_SQ=7.*7.
const IDLE_LIMIT=32.
var row={}
var traveller
var serial=0
var samples={}
var skipped={}
var probe=0.
var axis=Vector2.ZERO
var aim=Vector2.ZERO
var playing=false
var age=0.
var idle=0.
var idle_aim=Vector2.ZERO
var sent=0.
var projection={}
var forecast={}
var lead_left=0.
var stage: Passage
var witness: Witness
var shoes: MeshInstance3D

func clear():
	if is_instance_valid(traveller):
		traveller.lost=false
		traveller.campaign_pose_history.clear()
	traveller=null
	for set_piece in [stage,witness]:
		if is_instance_valid(set_piece):
			set_piece.hide()
			set_piece.queue_free()
	stage=null
	witness=null
	row={}
	projection={}
	forecast={}
	lead_left=0.
	samples.clear()
	axis=Vector2.ZERO
	playing=false
	age=Path.STALE
	idle=0.
	sent=0.

func reset():
	clear()
	remove_shoes()
	skipped.clear()
	probe=0.

func available(c,kind: int) -> bool:
	return not skipped.has(kind) and not c.model.has_fact("five_"+Path.FACTS[kind])

func able(c,p) -> bool:
	if not is_instance_valid(p) or p.restrained() or p.traversing or p.downed or p.hidden or p.captured or p.lift_riding: return false
	if p.monitor or p.focus_blocked or p.inventory.bag_open or p.perch.active() or p.revive_target!=0 or p.advert.active: return false
	if p.dev_flying or p.dev_noclip or p.death_until>c.game.state.elapsed: return false
	if p.local and (c.game.ui_block or not c.actions.talking.is_empty() or not c.game.pointer.gameplay()): return false
	if not p.local and not c.ready_peers.has(p.peer_id): return false
	if c.slap.stunned(c,p.peer_id) or c.rides.riders.has(p.peer_id) or c.fence_vault.sessions.has(p.peer_id): return false
	return c.furniture.session(p.peer_id).is_empty() and not c.life_view.sleeping

func observe(w,dt: float):
	var c=w.c
	var f=c.model.data.five_day
	var stairs=f.event=="D1-05" and f.done.has("store") and not f.done.has("rest")
	var road=f.event=="D3-03" and not f.done.has("gather")
	if not (stairs or road):
		if not samples.is_empty(): samples.clear()
		return
	probe-=dt
	if probe>0.: return
	probe=.065
	var kind=Path.STAIR if stairs else Path.ROAD
	if not available(c,kind): return
	for id in samples.keys():
		if not c.game.players.has(id): samples.erase(id)
	for p in c.game.players.values():
		var id=p.peer_id
		# Do not interrupt a live wet-footprint chase to start another scare.
		if not able(c,p) or w.air.stalker.runner==p:
			samples.erase(id)
			continue
		var feet=p.global_position
		if stairs:
			feet=w.seventh.house.to_local(feet)
			# The eight lower treads are on one side of the return rail.
			# Neither descending the other flight nor loading on a landing
			# counts as climbing the stairs.
			if absf(feet.z-.172)>.62 or feet.y<.37 or feet.y>2.21 or feet.x< -1.33 or feet.x>1.92:
				samples.erase(id)
				continue
		elif not Street.in_street(w,p) or Ground.flat(w.approach("pizza_table")-feet).length_squared()<100.:
			samples.erase(id)
			continue
		var old=samples.get(id,{})
		var moved=Vector3.ZERO if old.get("kind",-1)!=kind else feet-old.feet
		if moved.length_squared()>2.25: old={}; moved=Vector3.ZERO
		var distance=0.
		if stairs:
			if moved.x<.01: distance=old.get("walk",0.)-moved.x
		else:
			# Count real open-air metres, not waiting, ride time, turns in
			# the ward or a jump in position on a reconnect.
			distance=old.get("walk",0.)+Ground.flat(moved).length()
		samples[id]={"kind":kind,"feet":feet,"walk":distance}
		var crossed=(distance>.46 and feet.y>1.03 and feet.x<.41) if stairs else (distance>7.2 and moved.length()>.04)
		if crossed and p.grounded and not p.crouching:
			start(w,p,kind)
			return

# Called only after the real rail has settled on the opposite bank and
# released the lid. A false return has priority over the dawn descent.
func landing(w,p,shaft: String,down: bool):
	var c=w.c
	var f=c.model.data.five_day
	if shaft!=w.underground.SHAFT: return
	if not row.is_empty() or not available(c,Path.LADDER) or not able(c,p): return
	if down:
		if f.event!="E-01" or not f.done.has("open") or f.done.has("steps"): return
	elif f.event!="D5-05" or not f.world.get("false_platform",{}).get("opened",false): return
	start(w,p,Path.LADDER,not down)

func start(w,p,kind: int,up: bool=true):
	var c=w.c
	if not c.game.authority or not c.active or c.paused or c.failure or not row.is_empty(): return
	serial+=1
	row=Path.begin(p.peer_id,serial,kind,c.model.data.five_day.event,up)
	c.vitals.cancel(p.peer_id)
	w.inputs.erase(p.peer_id)
	attach(w,p)
	c.sync_state(true)

func attach(w,p):
	traveller=p
	p.lost=true
	if p.local or w.c.game.authority: p.impact.pin(p)
	if p.local: w.clear_hold_attempt()
	aim=Vector2(0.,[.31,-.02,.58 if row.up else -.58][row.kind])
	idle_aim=aim
	if p.local and not w.c.game.authority: predict(0.)

func receive(w):
	var c=w.c
	if c.game.authority: return
	var data=c.public.get("inbreath",{}).get("lost",{})
	var p=c.game.players.get(data.get("id",-1))
	if not is_instance_valid(p) or p.downed or p.captured or p.hidden or c.failure or data.event!=c.public.five_day.event:
		if not row.is_empty(): clear()
		return
	if traveller!=p or row.get("serial",-1)!=data.serial:
		clear()
		row=data
		attach(w,p)
	else: row=data

func turn(delta: Vector2):
	if row.is_empty() or row.out>=0.: return
	aim-=delta
	aim.x=clampf(aim.x,-1.3,1.3) if row.kind==Path.LADDER else wrapf(aim.x,-PI,PI)
	aim.y=clampf(aim.y,-1.44,1.44)

func input(c,event: InputEvent):
	if row.is_empty() or not c.game.pointer.gameplay(): return
	if event is InputEventMouseMotion: traveller.screen_look(event.screen_relative)
	elif event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode if event.physical_keycode else event.keycode)==KEY_Q:
		c.request("five_wake",str(row.serial))

func back(c,id: int,key: String):
	if not c.game.authority or not c.active or c.failure or c.paused or row.get("id",-1)!=id: return
	if str(row.serial)==key and row.t>.24: Path.finish(row,"back")

func accept(id: int,key: int,walk: Vector2,look: Vector2,enabled: bool):
	if row.get("id",-1)!=id or row.serial!=key or not walk.is_finite() or not look.is_finite(): return
	axis=walk.limit_length(1.) if enabled else Vector2.ZERO
	aim=look.clamp(Vector2(-PI,-1.44),Vector2(PI,1.44))
	playing=enabled
	age=0.

func local_tick(c,dt: float):
	if row.is_empty() or not is_instance_valid(traveller) or not traveller.local: return
	if row.out>=0.:
		if not c.game.authority: predict(dt)
		return
	var enabled=c.game.pointer.gameplay() and not c.game.ui_block and not c.paused and not c.failure
	var walk=Motion.walk() if enabled else Vector2.ZERO
	if c.game.authority:
		accept(row.id,row.serial,walk,aim,enabled)
		return
	sent-=dt
	if sent<=0. or playing!=enabled or axis.is_zero_approx()!=walk.is_zero_approx() or axis.dot(walk)<-.25:
		c._lost_stride.rpc_id(1,c.session_clock_epoch,row.serial,walk,aim,enabled)
		sent=.0625
	axis=walk; playing=enabled
	predict(dt)

func predict(dt: float):
	# Correct against a moving copy of the latest sample. Pulling the view
	# towards a stationary 10 Hz packet made every step slow down and surge.
	var locked=row.out>=0. or (row.kind==Path.ROAD and row.answer>=Path.BOARD)
	if forecast.is_empty():
		projection={"kind":row.kind,"at":row.at,"side":row.side}
		forecast={"kind":row.kind,"t":-1.,"locked":false}
	if forecast.t!=row.t or forecast.locked!=locked:
		forecast.t=row.t
		forecast.locked=locked
		forecast.at=row.at
		forecast.side=row.side
		lead_left=0. if locked else Path.MAX_LEAD
	if lead_left>0.:
		var slice=minf(dt,lead_left)
		lead_left-=slice
		if not axis.is_zero_approx():
			var stride=Path.step(row.kind,axis,aim.x)
			Path.move(forecast,stride,slice)
			Path.move(projection,stride,slice)
	var follow=1.-exp(-dt*9.)
	projection.at=forecast.at if absf(projection.at-forecast.at)<.0001 else lerpf(projection.at,forecast.at,follow)
	projection.side=forecast.side if absf(projection.side-forecast.side)<.0001 else lerpf(projection.side,forecast.side,follow)
	# The shortest line between two valid samples can cross a windbreak.
	if row.kind==Path.ROAD and projection.side>Path.LANE and not Path.shelter(projection.at):
		projection.side=Path.LANE

func beam_reaches(c,p,at: Vector3) -> bool:
	if not is_instance_valid(p) or p==traveller or p.global_position.distance_squared_to(at)>BEAM_RANGE_SQ: return false
	return p.effective_flashlight() and able(c,p) and Ground.watching(c,p,at,.936)

func lit_by(c) -> int:
	var players=c.game.players
	if row.out>=0. or row.t<1.2 or players.size()<2: return 0
	var at=traveller.global_position+BEAM_OFFSET
	# Keep the first unbroken beam, not the first name in the roster.
	# Recheck sight every tick. A replacement starts their own hold.
	if row.helper!=0 and beam_reaches(c,players.get(row.helper),at): return row.helper
	for id in players:
		if id!=row.helper and id!=row.id and beam_reaches(c,players[id],at): return id
	return 0

func tick(w,dt: float):
	var c=w.c
	var f=c.model.data.five_day
	if row.is_empty():
		observe(w,dt)
		return
	if not is_instance_valid(traveller) or c.game.players.get(row.id)!=traveller or traveller.downed or traveller.captured or traveller.hidden or traveller.impact.left>0. or f.event!=row.event or f.failed:
		clear()
		return
	age+=dt
	var live=playing and age<Path.STALE
	Path.advance(row,axis,aim,live,dt)
	Path.guide(row,lit_by(c),dt)
	# Looking around for clues counts as play. Repeated input packets
	# alone do not. Let an uninterrupted rescue finish before returning.
	if live and (axis.length_squared()>.01 or aim.distance_squared_to(idle_aim)>.0025):
		idle=0.
		idle_aim=aim
	else: idle+=dt
	if idle>IDLE_LIMIT and (row.helper==0 or idle>IDLE_LIMIT+Path.HELP): Path.finish(row,"back")
	if row.out<Path.RETURN: return
	var kind=row.kind
	var reply=row.ending
	var up=row.up
	clear()
	if reply=="back":
		skipped[kind]=true
		c.sync_state(true)
		return
	var note=[
		"每层拐角都摆着同一双红拖鞋。回来时，鞋尖转向了楼下。",
		"站牌上，本站和下一站都叫槐荫里。车过去时，每扇窗里都坐着同一个人。",
		"数到第七根横档，又摸到了那根红绳。"+("脚底下" if up else "头顶上")+"还有一双手。"
	][kind]
	if reply=="beam": note+=" 有人从另一头照了我一下，路就接上了。"
	w.Rules.evidence(c.model,Path.FACTS[kind],Path.TITLES[kind],note)
	w.commit()

func watching(c) -> bool:
	if row.is_empty() or not is_instance_valid(traveller): return false
	var p=c.game.local_player
	if not is_instance_valid(p) or p==traveller or p.global_position.distance_squared_to(traveller.global_position)>81.: return false
	return Ground.watching(c,p,traveller.global_position+BEAM_OFFSET,.78)

func guide(c) -> Array:
	if row.is_empty() or not is_instance_valid(traveller) or not is_instance_valid(c.game.local_player): return []
	var p=c.game.local_player
	if p==traveller or row.out>=0. or p.global_position.distance_squared_to(traveller.global_position)>81.: return []
	var who=str(traveller.name_tag).left(6)
	var echo=["影子还在上楼。","影子还在走。","影子还在爬。"][row.kind]
	if row.helper!=0 and row.light>.61: echo="影子快松手了。"
	# Six full-width characters leave room for only half of “没动”.
	# Keep the teammate's name intact and move the whole phrase below.
	var title=who+"没动"
	if who.length()==6:
		title=who
		echo="人没动，"+echo
	if row.helper!=0:
		var action="照稳同伴" if row.helper==p.peer_id else "队友正在接应"
		return [title,echo,action+"　%d%%"%floori(row.light*100.)]
	if p.global_position.distance_squared_to(traveller.global_position+BEAM_OFFSET)>BEAM_RANGE_SQ:
		return [title,echo,"再靠近些，用手电照住同伴"]
	return [title,echo,"用手电照稳同伴"]

func veil(c):
	if not is_instance_valid(stage): return
	var shown=not (c.paused or c.failure or c.panel.visible)
	if stage.visible==shown: return
	stage.visible=shown
	stage.room.render_target_update_mode=SubViewport.UPDATE_ALWAYS if shown else SubViewport.UPDATE_DISABLED

func remove_shoes():
	if is_instance_valid(shoes): shoes.queue_free()
	shoes=null

func fourth_tread(w):
	var view=w.c.public
	if view.five_day.event!="D1-05" or not view.five_day.done.has("store"):
		if is_instance_valid(shoes): remove_shoes()
		return
	var house=w.seventh.house
	if not is_instance_valid(house): return
	if not is_instance_valid(shoes):
		var felt=Passage.Bay.new()
		felt.slippers()
		shoes=felt.mount(house,"ReturningSlippers",1,13.)
		# Match the real stair nosings in home_memory. No collision, and
		# the same mesh turns around on the fourth tread when we return.
		shoes.position=Vector3(.891-3.5*Path.GOING,.474+4.*Path.RISE+.032,-.137)
	var heading=PI*.5 if view.evidence.has("five_borrowed_floor") else -PI*.5
	if not is_equal_approx(shoes.rotation.y,heading): shoes.rotation.y=heading

func present(w,dt: float):
	fourth_tread(w)
	if row.is_empty() or not is_instance_valid(traveller): return
	var c=w.c
	if not traveller.local:
		if row.t<=.25 or row.out>=.92 or c.game.local_player.global_position.distance_squared_to(traveller.global_position)>=225.:
			if is_instance_valid(witness): witness.hide()
			return
		if not is_instance_valid(witness):
			witness=Witness.new()
			traveller.add_child(witness)
			witness.fit()
		witness.play(c,row,dt)
		return
	if not is_instance_valid(stage):
		stage=Passage.new()
		traveller.add_child(stage)
		stage.install(row.kind,traveller.camera.fov,shoes.mesh if is_instance_valid(shoes) else null)
	veil(c)
	if stage.visible: stage.play(c,row,row if c.game.authority else projection,aim,dt)
