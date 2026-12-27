extends RefCounted
## One prank per room. Only the host deals it. Cooldowns use the same
## resident identity across reconnects, never the temporary ENet peer number.
const Items=preload("res://scripts/campaign/physical_items.gd")
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const Experience=preload("res://scripts/campaign/five_day_experience.gd")
const Cue=preload("res://scripts/campaign/paper_ghost_cue.gd")
const Palm=preload("res://scripts/campaign/slap_pose.gd")
const SLAP_COST=30.
const SLAP_REACH=.80
const SLAP_REST=15.
const WINDUP=.60
const WINDOW=2.6
const DELIVERY=1.25
const STARE=.38
const REVEAL=1.65
const REST=45.
const SHIELD=30.
const REACH=2.5
const BREAK_AWAY=4.
# Keep the real second set of footsteps on D2-03, the chases, the siege
# and the final evacuation clear, even before an attack is telegraphed.
const OUTINGS=["D1-01","D1-02","D1-04","D1-05","D2-01","D2-02","D3-01","D3-02","D3-03","D3-05","D4-01","D4-02"]
var ready={}
var limits={}
var spent={}
var last_charge=-1.
var play={}
var reported=false
var last_pose=-1.
var watched_at=-1.
var cue: Cue
var palm: Palm

static func offered(c) -> bool:
	return c.active and not c.game.practice and c.five_day.enabled() and (c.game.authority or c.public.has("paper_ghost"))

static func option_label(g) -> String:
	return "退出互坑" if g.paper_pranks else "参加互坑"

static func toggle(g):
	g.paper_pranks=not g.paper_pranks
	g.save_settings()

# Compile the cutout in the existing, covered first draw. Otherwise a cold
# renderer can spend the entire turn-back window on the first visible mask.
func prepare(c,camera: Camera3D):
	if not is_instance_valid(camera) or c.game.players.size()<2 or not c.game.paper_pranks or not offered(c): return
	var sample=Cue.mount(camera)
	sample.position.z=-.48
	sample.scale=Vector3.ONE*.05
	RenderingServer.frame_post_draw.connect(sample.queue_free,CONNECT_ONE_SHOT)

func reset():
	ready.clear(); limits.clear(); spent.clear(); play={}
	last_charge=-1.
	reported=false
	if is_instance_valid(palm):
		palm.hide()
		palm.last_start=-1.
	if is_instance_valid(cue):
		cue.dismiss()
		cue.last_start=-1.

static func quiet(view: Dictionary) -> bool:
	var f=view.get("five_day",{})
	if view.get("stage")!="home" or f.get("event","") not in OUTINGS or f.get("failed",false): return false
	if Experience.pacing(view).get("cue")=="story_danger": return false
	var world=f.get("world",{})
	var invite=world.get("invitation",{})
	if int(invite.get("pending",0))>0 or int(invite.get("grabbed",0))>0: return false
	if world.get("rain",{}).get("mode","gone")!="gone": return false
	for actor in world.get("actors",{}).values():
		if actor.get("chasing",false) or actor.has("tell") or actor.get("phase")=="pursuit": return false
	return true

static func exploring(c) -> bool:
	var g=c.game
	if g.practice or g.players.size()<2 or g.phase!="playing" or not c.active or c.paused or c.failure or c.receiving_boot or g.campaign_loading.busy or c.life_view.sleeping: return false
	if not quiet(c.model.data if g.authority else c.public): return false
	# A rescue takes priority, including a helper who hasn't pressed E yet.
	for p in g.players.values():
		if p.downed: return false
	return true

static func free_to_play(c,p) -> bool:
	if not Items.live(p) or not c.survival.usable(p) or p.hurt_until>c.survival.clock(): return false
	var id=p.peer_id
	if p.carrying_cargo() or p.task_hold or p.hold_progress>0. or c.nutrition_view.effects.has(id): return false
	if c.rides.riders.has(id) or c.fence_vault.sessions.has(id) or not c.furniture.session(id).is_empty() or c.five_day.pizza.seated(id): return false
	var view=c.model.data if c.game.authority else c.public
	for hold in view.five_day.get("holds",{}).values():
		if int(hold.get("actor",0))==id: return false
	return true

# A private window visitor or upstairs sighting isn't in the host's
# threat list. Only the resident seeing it goes busy, like opening a bag.
static func local_scare(rain) -> bool:
	if not is_instance_valid(rain) or not is_instance_valid(rain.weather): return false
	var upstairs=rain.weather.upstairs
	return is_instance_valid(rain.weather.active) or (is_instance_valid(upstairs) and upstairs.shot!=upstairs.QUIET)

static func listening(c) -> bool:
	var g=c.game; var p=g.local_player
	if not g.paper_pranks or g.ui_block or not is_instance_valid(p) or not p.camera.current or not g.pointer.gameplay(): return false
	if local_scare(c.five_day.rain): return false
	if c.panel.visible or not c.actions.talking.is_empty() or not c.camera_install.key.is_empty() or not c.five_day.local_hold.is_empty(): return false
	if g.speech.is_open() or c.survival.close_call.visible or c.handbook.phone.camera_app.live or p.dev_third_person or p.dev_flying: return false
	return free_to_play(c,p)

# Presence is opt-in on the wire. A pre-mask build never sends it, and a
# new guest sends nothing to a room that doesn't advertise this live field.
func tick(c,delta: float):
	var g=c.game
	if not g.authority and (not c.public.has("paper_ghost") or c.arrival_epoch!=c.session_clock_epoch): return
	if not g.authority and is_instance_valid(g.local_player):
		collect_cost(g.local_player,c.public.paper_ghost.get("spent",{}))
	var safe=exploring(c)
	var available=safe and listening(c)
	if reported!=available:
		reported=available
		if g.authority: set_ready(1,available)
		else: c.request("paper_ghost","ready" if available else "busy")
	if not g.authority: return
	if not safe: play={}; return
	if play.is_empty(): return
	var a=g.players.get(play.actor); var b=g.players.get(play.mark)
	if not participant(c,a,DELIVERY) or not participant(c,b,DELIVERY):
		play={}; return
	var now=float(g.state.elapsed)
	if not play.result.is_empty():
		if now>=play.until: play={}
		return
	# Never spend a guest's reaction window waiting for the opening packet.
	# If their view never presents the cue, retire it without a scare.
	if play.pending:
		if now-play.start>=DELIVERY: play={}
		return
	if play.get("slap",false):
		if now<play.until: return
		# Resolve the *same* target again. A duck, turn, wall, step back or
		# intervening player beats the swing. Never hit the next person.
		if not participant(c,a,STARE) or not participant(c,b,STARE):
			play={}; return
		var hit=can_slap(a,b,Vector2(a.yaw,a.pitch)) and g.clear_line(eye(a),eye(b))
		resolve("slapped" if hit else "miss",now)
		return
	var face=eye(a); var look=eye(b)
	var distance=face.distance_to(look)
	if distance>BREAK_AWAY or distance<.5 or not g.clear_line(look,face):
		resolve("away",now)
		return
	# The existing Alt / middle-button glance changes actual network gaze.
	# A sweep through the face isn't enough. No new button or camera owner.
	if Ground.forward(b).dot(look.direction_to(face))<.94:
		play.gaze=0.; watched_at=-1.
	elif b.local:
		play.gaze+=delta
	elif b.trail_accepted_at!=last_pose:
		# One old pose repeated over several server ticks is not a stare.
		var gap=now-watched_at
		play.gaze=play.gaze+gap if watched_at>=0. and gap<=STARE else 0.
		watched_at=now
	last_pose=b.trail_accepted_at
	if play.gaze>=STARE: resolve("caught",now)
	elif now>=play.until:
		if not b.local and Time.get_ticks_msec()*.001-b.trail_accepted_at>STARE: play={}
		else: resolve("boo",now)

func resolve(result: String,now: float):
	play.result=result
	play.until=now+(Palm.SHOW_TIME if play.get("slap",false) else REVEAL)

func set_ready(id: int,value: bool):
	if value: ready[id]=true
	else:
		ready.erase(id)
		if id in [play.get("actor"),play.get("mark")]: play={}

func participant(c,p,max_age: float=.65) -> bool:
	if not is_instance_valid(p) or not ready.has(p.peer_id) or not c.member_tokens.has(p.peer_id): return false
	if p.local: return listening(c)
	if not c.ready_peers.has(p.peer_id) or p.trail_accepted_at<0. or Time.get_ticks_msec()*.001-p.trail_accepted_at>max_age: return false
	return free_to_play(c,p)

static func eye(p) -> Vector3:
	return p.global_position+Vector3.UP*(1.04 if p.crouching else 1.64)

static func behind(a,b) -> bool:
	var gap=a.global_position-b.global_position
	if gap.length_squared()>REACH*REACH or Ground.flat(gap).length_squared()<.49: return false
	return Vector3.FORWARD.rotated(Vector3.UP,b.yaw).dot(Ground.flat(gap).normalized())<-.57

static func face_to_face(a,b,look: Vector2) -> bool:
	if a.crouching or b.crouching: return false
	var gap=b.global_position-a.global_position
	if absf(gap.y)>.16 or gap.length_squared()>SLAP_REACH*SLAP_REACH or Ground.flat(gap).length_squared()<.25: return false
	var axis=Ground.flat(gap).normalized()
	if -Vector3.FORWARD.rotated(Vector3.UP,b.yaw).dot(axis)<.68: return false
	var direction=-Basis.from_euler(Vector3(clampf(look.y,-1.4,1.4),look.x,0.)).z
	return direction.dot(eye(a).direction_to(eye(b)-Vector3.UP*.065))>.93

static func can_slap(a,b,look: Vector2) -> bool:
	return face_to_face(a,b,look) and aimed(a,look)==b

static func aimed(a,look: Vector2):
	var direction=-Basis.from_euler(Vector3(clampf(look.y,-1.4,1.4),look.x,0.)).z
	# Solid walls and the first capsule win; wide pickup areas don't.
	var query=PhysicsRayQueryParameters3D.create(eye(a),eye(a)+direction*(REACH+.27),11)
	query.exclude=[a.get_rid()]
	return a.get_world_3d().direct_space_state.intersect_ray(query).get("collider")

func deadlines(c,id: int) -> Vector2:
	return limits.get(c.member_tokens.get(id,""),Vector2.ZERO)

func snapshot(c) -> Dictionary:
	var peers={}
	for id in ready:
		if c.game.players.has(id): peers[id]=deadlines(c,id)
	var result={"peers":peers,"play":play}
	if not spent.is_empty(): result.spent=spent
	return result

# As for a fence vault, both the host's avatar and its owner pay. Repeat
# the receipt past the animation so a lost live packet never grants a free
# swing. A new connection inherits the cooldown, not the old debit.
static func spend(p):
	p.stamina=maxf(0.,p.stamina-SLAP_COST)
	if p.stamina<=0.: p.sprint_exhausted=true

func collect_cost(p,receipts: Dictionary):
	var charge=float(receipts.get(p.peer_id,-1.))
	if charge<=last_charge: return
	last_charge=charge
	spend(p)

func receive(c,id: int,value: String,station: String,revision: int,look: Vector2):
	if not c.game.authority or not c.active or not c.ready_peers.has(id) or not c.game.players.has(id): return
	if value in ["ready","busy"]:
		set_ready(id,value=="ready")
		return
	var p=c.game.players[id]
	if value=="seen":
		if not play.get("pending",false) or id!=play.mark or revision!=p.trail_revision or station!=str(roundi(play.start*1000.)): return
		var now=float(c.game.state.elapsed)
		if now-play.start>=DELIVERY: return
		play.pending=false
		play.until=now+(WINDUP if play.get("slap",false) else WINDOW)
		return
	if value not in ["wear","slap"] or revision!=p.trail_revision or not look.is_finite() or not station.is_valid_int(): return
	begin_prank(c,p,int(station),look,value=="slap")

func begin_prank(c,a,to: int,look: Vector2,slap: bool=false) -> bool:
	if not c.game.authority or not play.is_empty() or not exploring(c): return false
	var b=c.game.players.get(to)
	if a==b or not participant(c,a) or not participant(c,b) or a.shoulder.applied: return false
	var now=float(c.game.state.elapsed)
	var from_limit=deadlines(c,a.peer_id); var to_limit=deadlines(c,to)
	if now<from_limit.x or now<to_limit.y: return false
	if slap:
		if a.stamina<SLAP_COST or not face_to_face(a,b,look): return false
	elif not behind(a,b): return false
	# Re-test the named body at the press. Never substitute a bystander or
	# accept a client-supplied origin, hit, result, or turn-back direction.
	if aimed(a,look)!=b or not c.game.clear_line(eye(a),eye(b)): return false
	limits[c.member_tokens[a.peer_id]]=Vector2(now+(SLAP_REST if slap else REST),from_limit.y)
	limits[c.member_tokens[to]]=Vector2(to_limit.x,now+SHIELD)
	last_pose=-1.; watched_at=-1.
	play={"actor":a.peer_id,"mark":to,"start":now,"until":now+WINDOW,"pending":not b.local,"gaze":0.,"result":""}
	if slap:
		play.slap=true
		play.until=now+(DELIVERY if play.pending else WINDUP)
		spend(a)
		if not a.local: spent[a.peer_id]=now
	return true

func current(c) -> Dictionary:
	return play if c.game.authority else c.public.get("paper_ghost",{}).get("play",{})

func target(c,slap: bool=false) -> int:
	if not reported or not current(c).is_empty() or not listening(c): return 0
	var a=c.game.local_player
	if a.shoulder.applied: return 0
	var peers=ready if c.game.authority else c.public.get("paper_ghost",{}).get("peers",{})
	var hit=null
	for id in peers:
		var b=c.game.players.get(id)
		if not is_instance_valid(b) or b==a: continue
		if slap:
			if not face_to_face(a,b,Vector2(a.yaw,a.pitch)): continue
		elif not behind(a,b): continue
		if hit==null:
			hit=aimed(a,Vector2(a.yaw,a.pitch))
			if hit==null: break
		if hit==b and c.game.clear_line(eye(a),eye(b)): return id
	return 0

func wait_time(c,id: int) -> Vector2:
	var me=c.game.local_player.peer_id
	var peers=c.public.get("paper_ghost",{}).get("peers",{})
	var mine=deadlines(c,me) if c.game.authority else peers.get(me,Vector2.ZERO)
	var theirs=deadlines(c,id) if c.game.authority else peers.get(id,Vector2.ZERO)
	return Vector2(mine.x,theirs.y)-Vector2.ONE*float(c.game.state.elapsed)

func hint(c) -> String:
	var to=target(c)
	var slap=not to
	if slap: to=target(c,true)
	if not to: return ""
	var wait=wait_time(c,to)
	if wait.x>0.: return "互坑冷却  ·  %d 秒"%ceili(wait.x)
	if wait.y>0.: return "同伴受保护  ·  %d 秒"%ceili(wait.y)
	if slap:
		if c.game.local_player.stamina<SLAP_COST: return "扇巴掌需要 %d 点体力"%int(SLAP_COST)
		return "[ Z ] 扇巴掌  ·  体力 −%d"%int(SLAP_COST)
	return "[ X ] 扮纸面鬼"

func input(c,event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo: return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code not in [KEY_X,KEY_Z]: return false
	var slap=code==KEY_Z
	var to=target(c,slap)
	if not to: return false
	var wait=wait_time(c,to)
	if wait.x>0. or wait.y>0.: return true
	var p=c.game.local_player
	if slap and p.stamina<SLAP_COST: return true
	if c.game.authority: begin_prank(c,p,to,Vector2(p.yaw,p.pitch),slap)
	else: c.request("paper_ghost","slap" if slap else "wear",str(to))
	return true

func present(c,delta: float=0.):
	var scene=current(c)
	if scene.is_empty() or not reported or not is_instance_valid(c.game.local_player) or c.game.local_player.peer_id not in [scene.actor,scene.mark] or not listening(c):
		if is_instance_valid(cue): cue.dismiss()
		if is_instance_valid(palm): palm.hide()
		return
	var slap=scene.get("slap",false)
	# A dropped idle snapshot can join the end of one prank to the start
	# of another. Retire the other display before showing the new one.
	if slap and is_instance_valid(cue) and cue.visible: cue.dismiss()
	if not slap and is_instance_valid(palm) and palm.visible: palm.hide()
	if slap and not is_instance_valid(palm):
		palm=Palm.new()
		c.crosshair.get_parent().add_child(palm)
	elif not slap and not is_instance_valid(cue):
		cue=Cue.new(); c.crosshair.get_parent().add_child(cue)
	var display=palm if slap else cue
	var acknowledge=scene.pending and c.game.local_player.peer_id==scene.mark and display.last_start!=scene.start
	if slap: palm.present(c,scene,delta,WINDUP)
	else: cue.update_scene(c,scene,WINDOW,STARE,REVEAL)
	if acknowledge and display.visible: c.request("paper_ghost","seen",str(roundi(scene.start*1000.)))
