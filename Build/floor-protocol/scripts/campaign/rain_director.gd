extends Node3D
## Private perceptions share the campaign clock, not an input lock. The two
## actual pursuers are separate and server-owned. Rejoining an old interval
## skips its opening instead of replaying a scare from the start.
const Score=preload("res://scripts/campaign/rain_score.gd")
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const Room=preload("res://scripts/campaign/rain_room.gd")
const Street=preload("res://scripts/campaign/rain_street.gd")
const Sill=preload("res://scripts/campaign/rain_sill.gd")
const Wick=preload("res://scripts/campaign/rain_wick.gd")
const Seconds=preload("res://scripts/campaign/borrowed_seconds.gd")
var c
var upstairs
var clock: Seconds
var across: Node3D
var active
var last=""
var episode=""
var wait=0.
var scan=0.
var slot=-1
var spent=false
var choices=[]
var window=Vector2.ZERO
var shared_slot=false
var scene=""
var still=0.
var deal_count=0

func install(world,listener):
	c=world.c
	upstairs=listener
	name="BorrowedRain"
	var f=c.public.five_day
	slot=floori(f.elapsed/Score.PERIOD)
	window=Score.window(int(c.public.seed),slot)
	shared_slot=Score.linked(int(c.public.seed),slot)
	spent=f.elapsed-slot*Score.PERIOD>window.x
	world.root.add_child(self)

func cancel():
	if is_instance_valid(active):
		if active is Room: active.handover()
		active.hide(); active.queue_free()
		active=null
		wait=Score.RECOVERY
	scene=""

func stable(p) -> bool:
	if c.game.phase!="playing" or not c.active or c.game.ui_block or c.failure or c.public.get("stage","")!="home": return false
	if c.life_view.sleeping or not is_instance_valid(p) or not p.camera.current or c.game.campaign_loading.busy: return false
	if p.downed or p.captured or p.hidden or p.traversing or p.lift_riding or p.monitor or p.dev_flying or p.dev_third_person: return false
	if p.restrained(): return false
	if not c.five_day.air.weather(c).is_empty(): return false
	if not c.five_day.air.procession(c).is_empty(): return false
	if not c.five_day.air.trail(c).is_empty(): return false
	if c.rides.riders.has(p.peer_id) or p.inventory.bag_open: return false
	if not c.actions.talking.is_empty() or not c.five_day.local_hold.is_empty(): return false
	if is_instance_valid(upstairs) and (upstairs.shot!=upstairs.QUIET or upstairs.rest>0.): return false
	return true

func try_card(card: String,p,inside: bool,roll):
	var trial
	match card:
		"dial","climb": trial=Room.new()
		"sill": trial=Sill.new()
		"wick": trial=Wick.new()
		_: trial=Street.new()
	add_child(trial)
	if not trial.offer(c,p,card,roll,inside):
		trial.queue_free()
		return false
	scene=card; active=trial; last=card; spent=true; deal_count+=1
	return true

func deal(f: Dictionary,p):
	var seed_value=int(c.public.seed)
	var inside=c.residential_space.inside_home(c,p.global_position)
	if not inside and shared_slot and f.elapsed-slot*Score.PERIOD<window.y-Score.FALLBACK: return
	if not inside and not Ground.road(c,p.global_position).is_finite(): return
	if not inside and p.global_position.distance_to(c.five_day.approach("home_door"))<8.: return
	# Leave the actors at the shop and the diagnostic counter alone.
	if f.event=="D1-05" and p.global_position.distance_to(c.five_day.approach("shop"))<22.: return
	if f.event=="D2-02" and p.global_position.distance_to(c.five_day.approach("laundry_counter"))<16.: return
	if inside and not c.Layout.contains_home(c,p.global_position,"HouseA"): return
	var roll=Score.Rules.random_stream(seed_value,1369+slot*7)
	choices=Score.options(seed_value,slot,inside,last)
	if inside and f.event in ["D5-02","D5-03"]: choices.erase("dial")
	for card in choices:
		if card==last or card=="borrow" and still>1.: continue
		if try_card(card,p,inside,roll): return

func pursued(f: Dictionary) -> bool:
	return Score.pursued(f)

func _process(delta: float):
	if not is_instance_valid(c) or not c.active:
		if clock: clock.cancel()
		if is_instance_valid(across): across.hush()
		cancel()
		return
	if c.paused:
		if clock: clock.air.silence()
		if is_instance_valid(across): across.hush()
		# A newly queued 3D stream may not be playing until the next
		# physics tick. Mute it now; advance restores the wetness gain.
		if (active is Sill or active is Wick) and is_instance_valid(active.guest.shower):
			active.guest.shower.volume_db=-80.
		return
	var dt=minf(delta,.1)
	var f=c.public.get("five_day",{})
	var p=c.game.local_player
	if not c.five_day.air.trail(c).is_empty():
		spent=true
		wait=Score.RECOVERY
	var free=not f.is_empty() and not f.get("failed",false) and stable(p)
	var dealing=free and Score.eligible(f)
	if not dealing:
		cancel()
	elif episode!=f.event:
		cancel()
		episode=f.event
		wait=maxf(wait,2.2)
	# The deliberate sighting shares the existing recovery, never a roll
	# in the rain deck. A real pursuit or an authored scene owns the room.
	var occupied=is_instance_valid(active)
	if free and not occupied: wait=maxf(0.,wait-dt)
	if not clock and not f.is_empty() and is_instance_valid(c.home_lighting.memory):
		clock=Seconds.new()
		add_child(clock)
		clock.fit(c)
	if clock:
		var held=clock.stop_at>=0
		clock.advance(p,f,dt,free and not occupied,wait<=0.)
		if held and clock.stop_at<0: wait=Score.RECOVERY
	if f.get("event","")=="D2-04":
		var house=c.home_lighting.memory
		if not across and is_instance_valid(house) and is_instance_valid(house.lodgings) and is_instance_valid(house.street):
			across=preload("res://scripts/campaign/opposite_call.gd").new()
			add_child(across)
			across.fit(c)
		if is_instance_valid(across): across.advance(p,dt,free and not occupied,wait<=0.)
	elif is_instance_valid(across):
		across.clear()
		across.queue_free()
		across=null
	# Peering at a detail should draw nearby room sounds into focus. This
	# follows input, not the location or identity of a hidden enemy.
	if free and p.study.phase>0.: c.game.sound.hold_breath(.32*p.study.phase)
	if is_instance_valid(upstairs) and upstairs.shot!=upstairs.QUIET:
		c.game.sound.hold_breath(.67)
	if not dealing: return
	if is_instance_valid(active):
		if pursued(f) or active.advance(p,dt): cancel()
		else: c.game.sound.hold_breath(.49)
		return
	still=still+dt if Ground.flat(p.velocity).length()<.26 else 0.
	if wait>0. or (clock and (clock.focus>0. or clock.stop_at>=0)): return
	scan-=dt
	if scan>0.: return
	scan=.31
	var index=floori(f.elapsed/Score.PERIOD)
	var beat=f.elapsed-index*Score.PERIOD
	if slot!=index:
		window=Score.window(int(c.public.seed),index)
		shared_slot=Score.linked(int(c.public.seed),index)
		spent=false
		slot=index
	if spent or beat<window.x or beat>window.y: return
	if not pursued(f): deal(f,p)
