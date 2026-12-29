extends RefCounted
## Only the host pairs two consenting residents. Positions stay at floor
## level for save, rescue and motion validation; the seat is a visual pose.
const Prompt=preload("res://scripts/field_prompt.gd")
const Social=preload("res://scripts/campaign/team_slap.gd")
const REACH=1.45
const OFFER_TIME=6.
const RIDER_COST=8.
const BEARER_COST=12.
var offers={}
var pairs={}
var reserve={}
var serial=0
var collected=0
var shortcut: Prompt
var suggested=false
var overhead=PhysicsShapeQueryParameters3D.new()

func _init():
	var shape=CapsuleShape3D.new()
	shape.radius=.30; shape.height=1.06
	overhead.shape=shape; overhead.collision_mask=9

func reset(c):
	for p in c.game.players.values():
		if p.perch.active() or p.perch.amount>0.: p.perch.reset(p)
	offers={}; pairs={}; reserve={}
	serial=0; collected=0; suggested=false
	if is_instance_valid(shortcut): shortcut.hide()

func snapshot() -> Dictionary:
	return {"offers":offers,"pairs":pairs,"reserve":reserve}

func invitation(id: int) -> int:
	if offers.has(id): return id
	for who in offers:
		if offers[who].base==id: return who
	return 0

static func available(c,p) -> bool:
	if not is_instance_valid(p) or not Social.free_to_play(c,p) or p.crouching or not p.grounded: return false
	if p.perch.amount>0. or p.perch.active(): return false
	if (p.local or c.game.authority) and (p.sprint_exhausted or p.stamina<=0.): return false
	var swing=c.slap.current(c)
	if p.peer_id in [swing.get("actor"),swing.get("mark")]: return false
	if p.local:
		if c.game.ui_block or not c.game.pointer.gameplay() or not p.camera.current or p.shoulder.applied: return false
		if c.panel.visible or not c.actions.talking.is_empty() or not c.five_day.local_hold.is_empty() or not c.camera_install.key.is_empty(): return false
		if p.advert.active or p.dev_third_person or p.dev_flying or c.game.speech.is_open() or Social.local_scare(c.five_day.rain): return false
	elif c.game.authority:
		if not c.ready_peers.has(p.peer_id) or Time.get_ticks_msec()*.001-p.trail_accepted_at>1.: return false
	return true

static func near(a,b) -> bool:
	var gap=b.global_position-a.global_position
	if absf(gap.y)>.24 or gap.length_squared()>REACH*REACH or gap.length_squared()<.09: return false
	var ray=PhysicsRayQueryParameters3D.create(Social.eye(a),Social.eye(b),11)
	ray.exclude=[a.get_rid()]
	ray.hit_from_inside=true
	return a.get_world_3d().direct_space_state.intersect_ray(ray).get("collider")==b

static func aimed(a,b,look: Vector2) -> bool:
	var gap=b.global_position-a.global_position
	var facing=Vector3.FORWARD.rotated(Vector3.UP,look.x)
	return facing.dot(gap.normalized())>.83 and look.y>-.86 and look.y<.48 and near(a,b)

func target(c) -> int:
	var a=c.game.local_player
	if not c.game.authority and not c.public.has("shoulder_ride"): return 0
	if not Social.exploring(c) or not available(c,a): return 0
	var best=-INF; var found=0
	for b in c.game.players.values():
		if b==a or invitation(b.peer_id) or a.position.distance_squared_to(b.position)>REACH*REACH: continue
		if not available(c,b) or not aimed(a,b,Vector2(a.yaw,a.pitch)): continue
		var gap=b.global_position-a.global_position
		var score=Vector3.FORWARD.rotated(Vector3.UP,a.yaw).dot(gap.normalized())-.06*gap.length()
		if score>best: best=score; found=b.peer_id
	return found

# The upper capsule covers the seated head as well as the approach to a
# lintel. Never let a short doorway become a way to inspect the floor above.
func headroom(p,at: Vector3) -> bool:
	overhead.transform.origin=at+Vector3.UP*2.03
	return p.get_world_3d().direct_space_state.intersect_shape(overhead,1).is_empty()

static func landing(c,rider,base) -> Vector3:
	var space=base.get_world_3d().direct_space_state
	var at=base.global_position
	var body=c.residential_space.query(at)
	body.exclude=[rider.get_rid(),base.get_rid()]
	for turn in [2,-2,3,-3,4,1,-1,0]:
		var step=Vector3.BACK.rotated(Vector3.UP,base.yaw+turn*PI*.25)*.81
		var floor_hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(at+step+Vector3.UP*.32,at+step-Vector3.UP*.46,9))
		if floor_hit.is_empty() or floor_hit.normal.y<.72: continue
		var foot=floor_hit.position+Vector3.UP*.02
		if not c.residential_space.contains(c,foot): continue
		body.collision_mask=11; body.motion=Vector3.ZERO
		body.transform.origin=foot+Vector3.UP*.89
		if not space.intersect_shape(body,1).is_empty(): continue
		body.transform.origin=at+Vector3.UP*.89
		body.motion=foot-at
		var sweep=space.cast_motion(body)
		if sweep.size()==2 and sweep[0]>.995: return foot
	# Players do not block one another. Prefer sharing known ground in a
	# tight corner to teleporting through a wall or onto a lower storey.
	return at

func send(c,verb: String,token: int):
	var p=c.game.local_player
	# Ordinary sprint energy is local. A guest can lower the host's
	# estimate on entry, never award themselves a refill.
	var value=str(token)+":"+str(p.stamina)
	if c.game.authority: receive(c,p.peer_id,verb,value,p.trail_revision,Vector2(p.yaw,p.pitch))
	else: c.request("shoulder_ride",verb,value)

func receive(c,id: int,verb: String,value: String,revision: int,look: Vector2):
	var g=c.game; var p=g.players.get(id)
	if not g.authority or not c.active or not is_instance_valid(p) or revision!=p.trail_revision or not look.is_finite(): return
	if not p.local and not c.ready_peers.has(id): return
	var fields=value.split(":")
	if fields.size()!=2 or not fields[0].is_valid_int() or not fields[1].is_valid_float(): return
	var token=int(fields[0]); var energy=float(fields[1])
	if not is_finite(energy) or energy<0.: return
	if p.perch.active():
		if token!=p.perch.serial: return
		if verb=="cap":
			p.stamina=minf(p.stamina,energy)
		elif verb=="off":
			finish(c,id if p.perch.rider else p.perch.other)
			c.sync_state()
		return
	var who=invitation(id)
	if verb=="cancel" and who and offers[who].serial==token:
		offers.erase(who); c.sync_state(); return
	if not Social.exploring(c) or not available(c,p) or energy<=0.: return
	if verb=="ask" and not who:
		var base=g.players.get(token)
		if token==id or invitation(token) or not available(c,base) or not aimed(p,base,look): return
		if not headroom(base,base.global_position):
			c.send_message(id,"头顶太低，换个开阔的地方再骑肩。"); return
		serial+=1
		offers[id]={"base":token,"until":g.state.elapsed+OFFER_TIME,"serial":serial}
		p.stamina=minf(p.stamina,energy)
		c.sync_state()
	elif verb=="accept" and who and offers[who].base==id and offers[who].serial==token:
		var a=g.players.get(who)
		if g.state.elapsed>=offers[who].until or not available(c,a) or not near(a,p) or not headroom(p,p.global_position): return
		offers.erase(who)
		p.stamina=minf(p.stamina,energy)
		pairs[who]={"base":id,"serial":token}
		a.perch.start(a,p,true,token)
		p.perch.start(p,a,false,token)
		record(a); record(p)
		c.sync_state()

func record(p):
	reserve[p.peer_id]=Vector2(p.perch.serial,p.stamina)

func finish(c,who: int,reason: String=""):
	if not pairs.has(who): return
	var a=c.game.players.get(who); var b=c.game.players.get(pairs[who].base)
	pairs.erase(who)
	if is_instance_valid(a):
		var at=landing(c,a,b) if is_instance_valid(b) and not b.traversing and not b.hidden else a.position
		a.trail_revision+=1
		a.perch.stop(a,at)
		if not a.local and c.ready_peers.has(who):
			c._correct_trail.rpc_id(who,c.session_clock_epoch,a.trail_revision,at)
	if is_instance_valid(b): b.perch.stop(b,b.position)
	for p in [a,b]:
		if not is_instance_valid(p): continue
		record(p)
		if not reason.is_empty() and (p.local or c.ready_peers.has(p.peer_id)):
			c.send_message(p.peer_id,reason)

func leave(c,id: int):
	offers.erase(invitation(id))
	for who in pairs.keys():
		if who==id or pairs[who].base==id: finish(c,who)
	reserve.erase(id)

static func usable(c,p) -> bool:
	return is_instance_valid(p) and Social.free_to_play(c,p) and not p.crouching and (p.local or c.ready_peers.has(p.peer_id))

func tick(c,dt: float) -> bool:
	if not c.game.authority or (pairs.is_empty() and offers.is_empty()) or c.paused: return false
	var g=c.game
	var safe=Social.exploring(c)
	var changed=false
	for who in offers.keys():
		var a=g.players.get(who); var b=g.players.get(offers[who].base)
		if not safe or g.state.elapsed>=offers[who].until or not available(c,a) or not available(c,b) or not near(a,b) or not headroom(b,b.global_position):
			offers.erase(who); changed=true
	for who in pairs.keys():
		var a=g.players.get(who); var b=g.players.get(pairs[who].base)
		if not safe or not usable(c,a) or not usable(c,b):
			finish(c,who); changed=true; continue
		if not headroom(b,b.global_position):
			finish(c,who,"前方太低，已自动下肩。"); changed=true; continue
		var running=Vector2(b.velocity.x,b.velocity.z).length()>3.25*b.speed_multiplier()
		a.perch.spend(a,dt*(RIDER_COST+(12. if running else 0.)))
		b.perch.spend(b,dt*(BEARER_COST+(16. if running else 0.)))
		record(a); record(b)
		if a.stamina<=0. or b.stamina<=0.:
			finish(c,who,"体力耗尽，已自动下肩。"); changed=true
	return changed

# A live frame can overtake the reliable baseline. Carry the last debit
# after release, and collect it once, so subsequent recovery is not erased.
func apply_snapshot(c,positions: Dictionary):
	if c.game.authority or positions.is_empty(): return
	var state=c.public.get("shoulder_ride",{})
	offers=state.get("offers",{})
	pairs=state.get("pairs",{})
	reserve=state.get("reserve",{})
	var players=c.game.players
	for p in players.values():
		if not p.perch.active(): continue
		var who=p.peer_id if p.perch.rider else p.perch.other
		if pairs.get(who,{}).get("serial")==p.perch.serial: continue
		var at=p.position
		if p.perch.rider and positions.has(who):
			at=positions[who][0]
			p.trail_revision=maxi(p.trail_revision,positions[who][23])
		p.perch.stop(p,at)
	for who in pairs:
		var row=pairs[who]
		var a=players.get(who); var b=players.get(row.base)
		if not is_instance_valid(a) or not is_instance_valid(b) or a.perch.active(): continue
		a.perch.start(a,b,true,row.serial)
		b.perch.start(b,a,false,row.serial)
		for p in [a,b]:
			if p.local and p.stamina<reserve[p.peer_id].y: send(c,"cap",row.serial)
	var local=c.game.local_player
	if not is_instance_valid(local) or not reserve.has(local.peer_id): return
	var bill=reserve[local.peer_id]
	if local.perch.active() or collected<int(bill.x):
		local.perch.spend(local,maxf(0.,local.stamina-bill.y))
		if not local.perch.active(): collected=int(bill.x)

func input(c,event: InputEvent) -> bool:
	var p=c.game.local_player
	if not is_instance_valid(p) or c.game.ui_block or not c.game.pointer.gameplay(): return false
	if not event is InputEventKey: return p.perch.active() and event is InputEventMouseButton and event.pressed
	if not event.pressed or event.is_action("pause") or event.is_action("fullscreen") or event.physical_keycode==KEY_F1: return false
	var k=event.physical_keycode if event.physical_keycode else event.keycode
	if p.perch.active():
		if not event.echo and k in [KEY_K,KEY_SPACE]:
			send(c,"off",p.perch.serial)
			p.consume_jump()
		return true
	if k!=KEY_K or event.echo: return false
	var who=invitation(p.peer_id)
	if who:
		if who==p.peer_id: send(c,"cancel",offers[who].serial)
		elif available(c,p): send(c,"accept",offers[who].serial)
		return true
	var to=target(c)
	if to: send(c,"ask",to)
	return to!=0

func present(c):
	suggested=false
	var g=c.game; var p=g.local_player
	var words=""
	if is_instance_valid(p) and not g.ui_block and g.pointer.gameplay() and not c.paused and not c.failure:
		var who=invitation(p.peer_id)
		if p.perch.active():
			var other=g.players.get(p.perch.other)
			if is_instance_valid(other):
				var left=ceili(reserve.get(other.peer_id,Vector2.ZERO).y)
				words=("下肩" if p.perch.rider else "放下同伴")+"  ·  同伴体力 %d"%left
		elif who and g.players.has(who):
			var seconds=clampi(ceili(offers[who].until-g.state.elapsed),1,6)
			if who==p.peer_id: words="取消骑肩邀请  ·  %d 秒"%seconds
			elif available(c,p): words="接住 %s  ·  双方消耗体力  ·  %d 秒"%[g.players[who].name_tag,seconds]
		elif target(c): words="邀请骑肩"
	if words.is_empty():
		if is_instance_valid(shortcut): shortcut.hide()
		return
	suggested=true
	var key="空格" if p.perch.active() and Prompt.Pad.active else "K"
	if Prompt.Pad.active and not p.perch.active(): words+="  ·  View → 扩展键"
	if not is_instance_valid(shortcut):
		shortcut=Prompt.new(); shortcut.name="ShoulderShortcut"
		c.crosshair.get_parent().add_child(shortcut)
	if shortcut.text!=words or shortcut.binding!=key:
		shortcut.configure(key,words,true)
		shortcut.reset_size(); shortcut.queue_redraw()
	var screen=shortcut.get_parent().size
	if p.perch.active():
		# Group the two reserves without obscuring the bearer's stride.
		shortcut.position=Vector2(50.,screen.y-172.)
	else:
		var offset=72. if is_instance_valid(c.slap.shortcut) and c.slap.shortcut.visible else 22.
		shortcut.position=(screen*.5+Vector2(-shortcut.size.x*.5,offset)).round()
	shortcut.show()
