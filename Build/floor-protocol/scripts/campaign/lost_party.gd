extends RefCounted
## One anomaly can follow several residents. Their bodies stay in the street;
## the live roster, inputs and cameras never enter a campaign save.
const Steps=preload("res://scripts/campaign/lost_steps.gd")
const Path=Steps.Path
const Street=preload("res://scripts/campaign/updraft.gd")
const Ground=preload("res://scripts/campaign/rain_ground.gd")
var paths: Dictionary[int,Steps]={}
var mine: Steps
var event=""
var serial=0
var samples={}
var skipped={}
var returning={}
var footprints: Dictionary[int,Vector3]={}
var probe=0.
var shoes: MeshInstance3D
var waiting: Steps.Passage

func discard_street():
	if is_instance_valid(waiting): waiting.queue_free()
	waiting=null

func clear():
	discard_street()
	for path in paths.values(): path.clear()
	paths.clear()
	mine=null
	event=""
	returning.clear()
	footprints.clear()
	samples.clear()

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
	if not paths.is_empty() or not available(c,Path.LADDER) or not able(c,p): return
	if down:
		if f.event!="E-01" or not f.done.has("open") or f.done.has("steps"): return
	elif f.event!="D5-05" or not f.world.get("false_platform",{}).get("opened",false): return
	start(w,p,Path.LADDER,not down)

func start(w,p,kind: int,up: bool=true):
	var c=w.c
	if not c.game.authority or not c.active or c.paused or c.failure or not paths.is_empty(): return
	samples.clear()
	enter(w,p,kind,up,false)
	spread(w)
	c.sync_state(true)

func enter(w,p,kind: int,up: bool,touched: bool):
	serial+=1
	var row=Path.begin(p.peer_id,serial,kind,w.c.model.data.five_day.event,up)
	if touched: row["touched"]=true
	w.c.vitals.cancel(p.peer_id)
	w.inputs.erase(p.peer_id)
	attach(w,p,row)

func attach(w,p,row: Dictionary):
	var path=Steps.new()
	paths[p.peer_id]=path
	event=row.event
	path.row=row
	path.attach(w,p)
	if p.local:
		mine=path
		for other in paths.values(): other.conceal(true)
	elif mine: path.conceal(true)

func detach(id: int):
	var path=paths[id]
	paths.erase(id)
	if path==mine:
		mine=null
		for other in paths.values(): other.conceal(false)
	path.clear()
	if paths.is_empty():
		event=""
		returning.clear()
		footprints.clear()

func snapshot() -> Dictionary:
	var live={}
	for id in paths: live[id]=paths[id].row
	return live

func receive(w):
	var c=w.c
	if c.game.authority: return
	var live=c.public.get("inbreath",{}).get("lost",{})
	if live.is_empty():
		if not paths.is_empty(): clear()
		return
	for id in paths.keys():
		if not live.has(id): detach(id)
	for id in live:
		var p=c.game.players.get(id)
		var row=live[id]
		if not is_instance_valid(p) or p.downed or p.captured or p.hidden or c.failure or row.event!=c.public.five_day.event:
			if paths.has(id): detach(id)
			continue
		var path=paths.get(id)
		if path and path.traveller==p and path.row.serial==row.serial:
			path.row=row
		else:
			if path: detach(id)
			attach(w,p,row)

func turn(delta: Vector2):
	if mine: mine.turn(delta)

func accept(id: int,key: int,walk: Vector2,look: Vector2,enabled: bool):
	if paths.has(id): paths[id].accept(id,key,walk,look,enabled)

func local_tick(c,dt: float):
	if mine: mine.local_tick(c,dt)

# The walking mask deliberately excludes other players. Compare the two
# upright capsules at their authoritative positions without making them solid.
static func contact(game,p,other,previous: Vector3,margin: float) -> bool:
	var a: CollisionShape3D=p.collider
	var b: CollisionShape3D=other.collider
	if a.disabled or b.disabled: return false
	var here=a.global_position
	var there=b.global_position
	var shape: CapsuleShape3D=a.shape
	var target: CapsuleShape3D=b.shape
	var radii=shape.radius+target.radius
	var reach=radii+margin
	var half_axis=(shape.height+target.height)*.5-radii
	var d=here-there
	d.y=maxf(0.,absf(d.y)-half_axis)
	if d.length_squared()<=reach*reach:
		return game.clear_line(here,there)
	# A short accepted peer step can graze a shoulder between snapshots.
	# Do not bridge a relocation, a blocked move or the step out after rescue.
	if margin>0. or previous==here or previous.distance_squared_to(here)>2.25: return false
	if absf(d.x)>reach+1.5 or absf(d.z)>reach+1.5: return false
	var extent=Vector3.UP*half_axis
	var pair=Geometry3D.get_closest_points_between_segments(previous,here,there-extent,there+extent)
	return pair[0].distance_squared_to(pair[1])<=reach*reach and game.clear_line(previous,here) and game.clear_line(pair[0],there)

func spread(w) -> bool:
	var c=w.c
	if paths.size()>=c.game.players.size(): return false
	# Only bodies already caught at the start of this tick can pass it on.
	# Every new traveller starts at the first tread, not at the leader's answer.
	var sources=paths.values()
	var changed=false
	for id in c.game.players:
		if paths.has(id): continue
		var p=c.game.players[id]
		if not able(c,p) or p.collision_mask==0 or w.air.stalker.runner==p:
			footprints.erase(id)
			continue
		var from: Vector3=footprints.get(id,p.collider.global_position)
		var released=returning.has(id)
		var source: Steps=null
		for path in sources:
			if path.row.out<0. and contact(c.game,p,path.traveller,from,.08 if released else 0.):
				source=path
				break
		if not source:
			footprints[id]=p.collider.global_position
			returning.erase(id)
			continue
		# Waking up shoulder to shoulder is not a second touch.
		if released: continue
		footprints.erase(id)
		enter(w,p,source.row.kind,source.row.up,true)
		changed=true
	return changed

# One beam can hold one shadow. Preserve an uninterrupted hold even if a
# different neighbour comes into the same cone.
func aimed(c,p,torch: bool) -> Steps:
	var eye=p.global_position+Vector3.UP*(1.04 if p.crouching else 1.64)
	var forward=Ground.forward(p)
	var threshold=.936 if torch else .78
	var best=threshold
	var nearest=INF
	var selected: Steps
	for path in paths.values():
		if path.row.out>=0. or not is_instance_valid(path.traveller): continue
		if torch and path.row.t<1.2: continue
		var feet=path.traveller.global_position
		var at=feet+Steps.BEAM_OFFSET
		var distance=p.global_position.distance_squared_to(at if torch else feet)
		if distance>(Steps.BEAM_RANGE_SQ if torch else 81.): continue
		var alignment=forward.dot(eye.direction_to(at))
		if alignment<=threshold or alignment<best or (alignment==best and distance>=nearest): continue
		if not c.game.clear_line(eye,at): continue
		selected=path
		best=alignment
		nearest=distance
	return selected

func lights(c) -> Dictionary:
	var beams={}
	var players=c.game.players
	if paths.is_empty() or paths.size()>=players.size(): return beams
	for path in paths.values():
		var id=path.row.helper
		if id==0 or path.row.out>=0. or paths.has(id): continue
		var p=players.get(id)
		if not is_instance_valid(p) or not p.effective_flashlight() or not able(c,p): continue
		var at=path.traveller.global_position+Steps.BEAM_OFFSET
		if p.global_position.distance_squared_to(at)<=Steps.BEAM_RANGE_SQ and Ground.watching(c,p,at,.936):
			beams[path.row.id]=id
	for id in players:
		if beams.size()==paths.size(): break
		if paths.has(id) or id in beams.values(): continue
		var p=players[id]
		if not is_instance_valid(p) or not p.effective_flashlight() or not able(c,p): continue
		var path=aimed(c,p,true)
		if path and not beams.has(path.row.id): beams[path.row.id]=id
	return beams

func watching(c) -> bool:
	if mine or paths.is_empty() or not is_instance_valid(c.game.local_player): return false
	return aimed(c,c.game.local_player,false)!=null

func guide(c) -> Array:
	var p=c.game.local_player
	if mine or paths.is_empty() or not is_instance_valid(p): return []
	var nearest: Steps
	var distance=INF
	for path in paths.values():
		if path.row.out>=0. or not is_instance_valid(path.traveller): continue
		if path.row.helper==p.peer_id: return path.guide(c)
		var gap=p.global_position.distance_squared_to(path.traveller.global_position)
		if gap<distance:
			nearest=path
			distance=gap
	if distance>81.: return []
	var focus=aimed(c,p,false) if paths.size()>1 else null
	return focus.guide(c) if focus else nearest.guide(c)

func record(w,row: Dictionary) -> bool:
	var kind=row.kind
	if row.ending=="back":
		skipped[kind]=true
		return false
	if w.c.model.has_fact("five_"+Path.FACTS[kind]): return false
	var note=[
		"每层拐角都摆着同一双红拖鞋。回来时，鞋尖转向了楼下。",
		"站牌上，本站和下一站都叫槐荫里。车过去时，每扇窗里都坐着同一个人。",
		"数到第七根横档，又摸到了那根红绳。"+("脚底下" if row.up else "头顶上")+"还有一双手。"
	][kind]
	if row.ending=="beam": note+=" 有人从另一头照了我一下，路就接上了。"
	w.Rules.evidence(w.c.model,Path.FACTS[kind],Path.TITLES[kind],note)
	return true

func tick(w,dt: float):
	var c=w.c
	if not c.game.authority or not c.active or c.paused: return
	var f=c.model.data.five_day
	if c.failure or f.failed or (not paths.is_empty() and event!=f.event):
		clear()
		return
	if paths.is_empty():
		observe(w,dt)
		return
	var changed=false
	for id in paths.keys():
		var p=paths[id].traveller
		if not is_instance_valid(p) or c.game.players.get(id)!=p or p.downed or p.captured or p.hidden or p.impact.left>0.:
			detach(id)
			changed=true
	if not paths.is_empty() and spread(w): changed=true
	var beams=lights(c)
	var discovered=false
	for id in paths.keys():
		var path=paths[id]
		path.advance(dt,beams.get(id,0))
		if path.row.out<Path.RETURN: continue
		if record(w,path.row): discovered=true
		returning[id]=true
		detach(id)
		changed=true
	# At most one durable record and one reliable publish, even if two
	# people stepped off the same rung on the same physics tick.
	if discovered: w.commit()
	elif changed: c.sync_state(true)

func veil(c):
	if mine: mine.veil(c)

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
		var felt=Steps.Passage.Bay.new()
		felt.slippers()
		shoes=felt.mount(house,"ReturningSlippers",1,13.)
		# Match the real stair nosings in home_memory. No collision, and
		# the same mesh turns around on the fourth tread when we return.
		shoes.position=Vector3(.891-3.5*Path.GOING,.474+4.*Path.RISE+.032,-.137)
	var heading=PI*.5 if view.evidence.has("five_borrowed_floor") else -PI*.5
	if not is_equal_approx(shoes.rotation.y,heading): shoes.rotation.y=heading

# Build only the local, silent scenery during the walk from the ward.
# This never advances the host's distance sample or creates a traveller.
func prepare_street(c):
	var p=c.game.local_player
	var f=c.public.five_day
	var missed=skipped.has(Path.ROAD) or c.public.get("inbreath",{}).get("road_skipped",false)
	if f.event!="D3-03" or f.done.has("gather") or missed or c.public.evidence.has("five_"+Path.FACTS[Path.ROAD]):
		discard_street()
		return
	if is_instance_valid(waiting) and waiting.get_parent()!=p: discard_street()
	if is_instance_valid(waiting):
		waiting.fit_more()
	elif is_instance_valid(p.camera):
		waiting=Steps.Passage.new()
		waiting.loading=c.game.campaign_loading
		p.add_child(waiting)
		waiting.prepare_street(p.camera.fov)

func present(w,dt: float):
	fourth_tread(w)
	if mine:
		if is_instance_valid(waiting):
			if mine.row.kind==Path.ROAD and waiting.get_parent()==mine.traveller and not is_instance_valid(mine.stage):
				mine.stage=waiting
				waiting=null
				mine.stage.finish_street(mine.traveller.camera.fov)
			else: discard_street()
		mine.present(w.c,dt,shoes)
		return
	if waiting or w.c.public.five_day.event=="D3-03": prepare_street(w.c)
	for path in paths.values(): path.present(w.c,dt,shoes)
