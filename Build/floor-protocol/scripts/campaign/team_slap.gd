extends RefCounted
## One swing per room. Only the host resolves it. Cooldowns use the same
## resident identity across reconnects, never the temporary ENet peer number.
const Items=preload("res://scripts/campaign/physical_items.gd")
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const Experience=preload("res://scripts/campaign/five_day_experience.gd")
const Prompt=preload("res://scripts/field_prompt.gd")
const Palm=preload("res://scripts/campaign/slap_pose.gd")
const SLAP_COST=30.
const SLAP_REACH=1.25
const APPROACH=1.85
const SLAP_REST=15.
const WINDUP=.60
const DELIVERY=1.25
const FRESH=.45
const SHIELD=30.
# Keep the real second set of footsteps on D2-03, the chases, the siege
# and the final evacuation clear, even before an attack is telegraphed.
const OUTINGS=["D1-01","D1-02","D1-04","D1-05","D2-01","D2-02","D3-01","D3-02","D3-03","D3-05","D4-01","D4-02"]
var ready={}
var limits={}
var spent={}
var last_charge=-1.
var play={}
var reported=false
var shortcut: Prompt
var suggested=false
var palm: Palm

static func offered(c) -> bool:
	return c.active and not c.game.practice and c.five_day.enabled() and (c.game.authority or c.public.has("team_slap"))

static func option_label(g) -> String:
	return "退出互坑" if g.team_slaps else "参加互坑"

static func toggle(g):
	g.team_slaps=not g.team_slaps
	g.save_settings()

func reset():
	ready.clear(); limits.clear(); spent.clear(); play={}
	last_charge=-1.
	reported=false
	suggested=false
	if is_instance_valid(shortcut): shortcut.hide()
	if is_instance_valid(palm):
		palm.hide()
		palm.last_start=-1.

static func quiet(view: Dictionary) -> bool:
	var f=view.get("five_day",{})
	if view.get("stage")!="home" or f.get("event","") not in OUTINGS or f.get("failed",false): return false
	return Experience.undisturbed(view)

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

# A private window, clock or upstairs sighting isn't in the host's
# threat list. Only the resident seeing it goes busy, like opening a bag.
static func local_scare(rain) -> bool:
	if not is_instance_valid(rain) or not is_instance_valid(rain.weather): return false
	var clock=rain.weather.clock
	if is_instance_valid(clock) and clock.stop_at>=0: return true
	var upstairs=rain.weather.upstairs
	return is_instance_valid(rain.weather.active) or (is_instance_valid(upstairs) and upstairs.shot!=upstairs.QUIET)

static func listening(c) -> bool:
	var g=c.game; var p=g.local_player
	if not g.team_slaps or g.ui_block or not is_instance_valid(p) or not p.camera.current or not g.pointer.gameplay(): return false
	if p.advert.active or local_scare(c.five_day.rain): return false
	if c.panel.visible or not c.actions.talking.is_empty() or not c.camera_install.key.is_empty() or not c.five_day.local_hold.is_empty(): return false
	if g.speech.is_open() or c.survival.close_call.visible or c.handbook.phone.camera_app.live or p.dev_third_person or p.dev_flying: return false
	return free_to_play(c,p)

# Only advertise readiness to compatible rooms. Return true once per
# result so the regular reliable baseline delivers it even on a lossy link.
func tick(c) -> bool:
	var g=c.game
	if not g.authority and (not c.public.has("team_slap") or c.arrival_epoch!=c.session_clock_epoch): return false
	if not g.authority and is_instance_valid(g.local_player):
		collect_cost(g.local_player,c.public.team_slap.get("spent",{}))
	var safe=exploring(c)
	var available=safe and listening(c)
	if reported!=available:
		reported=available
		if g.authority: set_ready(1,available)
		else: c.request("team_slap","ready" if available else "busy")
	if not g.authority or play.is_empty(): return false
	if not safe:
		play={}
		return false
	var now=float(g.state.elapsed)
	if not play.result.is_empty():
		if now>=play.until: play={}
		return false
	var a=g.players.get(play.actor); var b=g.players.get(play.mark)
	if not participant(c,a,DELIVERY) or not participant(c,b,DELIVERY):
		play={}
		return false
	# Begin a guest's reaction window when they actually see the windup.
	if play.pending:
		if now-play.start>=DELIVERY: play={}
		return false
	if now<play.until: return false
	if not participant(c,a,FRESH) or not participant(c,b,FRESH):
		play={}
		return false
	# Resolve the named body again, never substitute another resident.
	play.result="slapped" if reachable(a,b,Vector2(a.yaw,a.pitch),SLAP_REACH) else "miss"
	play.until=now+Palm.SHOW_TIME
	return true

func set_ready(id: int,value: bool):
	if value: ready[id]=true
	else:
		ready.erase(id)
		if id==play.get("mark") or (id==play.get("actor") and play.result.is_empty()): play={}

func participant(c,p,max_age: float=.65) -> bool:
	if not is_instance_valid(p) or not ready.has(p.peer_id) or not c.member_tokens.has(p.peer_id): return false
	if p.perch.active() or c.shoulders.invitation(p.peer_id): return false
	if p.local: return listening(c)
	if not c.ready_peers.has(p.peer_id) or p.trail_accepted_at<0. or Time.get_ticks_msec()*.001-p.trail_accepted_at>max_age: return false
	return free_to_play(c,p)

static func eye(p) -> Vector3:
	return p.global_position+Vector3.UP*(1.04 if p.crouching else 1.64)

static func reachable(a,b,look: Vector2,reach: float) -> bool:
	if a.crouching or b.crouching: return false
	var gap=b.global_position-a.global_position
	var flat=Ground.flat(gap)
	if absf(gap.y)>.24 or flat.length_squared()>reach*reach or flat.length_squared()<.04: return false
	# Allow a natural gaze at the chest or head, including a shallow step.
	var axis=flat.normalized()
	if Vector3.FORWARD.rotated(Vector3.UP,look.x).dot(axis)<.77: return false
	if Vector3.FORWARD.rotated(Vector3.UP,b.yaw).dot(-axis)<.25: return false
	var pitch=look.y-atan2(gap.y,maxf(.6,flat.length()))
	if pitch<-.80 or pitch>.46: return false
	# Aim assist must not reach through walls or a bystander. Cast toward
	# the candidate, even when the crosshair itself would miss the capsule.
	var query=PhysicsRayQueryParameters3D.create(eye(a),eye(b),11)
	query.exclude=[a.get_rid()]
	query.hit_from_inside=true
	return a.get_world_3d().direct_space_state.intersect_ray(query).get("collider")==b and a.game.clear_line(eye(a),eye(b))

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
		play.until=now+WINDUP
		return
	if value!="swing" or revision!=p.trail_revision or not look.is_finite() or not station.is_valid_int(): return
	begin(c,p,int(station),look)

func begin(c,a,to: int,look: Vector2) -> bool:
	if not c.game.authority or not play.is_empty() or not exploring(c): return false
	var b=c.game.players.get(to)
	if a==b or not participant(c,a) or not participant(c,b) or a.shoulder.applied: return false
	var now=float(c.game.state.elapsed)
	var from_limit=deadlines(c,a.peer_id); var to_limit=deadlines(c,to)
	if now<from_limit.x or now<to_limit.y: return false
	if a.stamina<SLAP_COST or not reachable(a,b,look,SLAP_REACH): return false
	limits[c.member_tokens[a.peer_id]]=Vector2(now+SLAP_REST,from_limit.y)
	limits[c.member_tokens[to]]=Vector2(to_limit.x,now+SHIELD)
	play={"actor":a.peer_id,"mark":to,"start":now,"until":now+(WINDUP if b.local else DELIVERY),"pending":not b.local,"result":""}
	spend(a)
	if not a.local: spent[a.peer_id]=now
	return true

func current(c) -> Dictionary:
	return play if c.game.authority else c.public.get("team_slap",{}).get("play",{})

func target(c,reach: float=SLAP_REACH) -> int:
	if not reported or not current(c).is_empty() or not listening(c): return 0
	var a=c.game.local_player
	if a.perch.active() or c.shoulders.invitation(a.peer_id): return 0
	if a.shoulder.applied: return 0
	var peers=ready if c.game.authority else c.public.get("team_slap",{}).get("peers",{})
	var chosen=0
	var best=-INF
	var forward=Vector3.FORWARD.rotated(Vector3.UP,a.yaw)
	for id in peers:
		var b=c.game.players.get(id)
		if not is_instance_valid(b) or b==a: continue
		if b.perch.active() or c.shoulders.invitation(id): continue
		if not reachable(a,b,Vector2(a.yaw,a.pitch),reach): continue
		if c.game.authority and not participant(c,b): continue
		var gap=Ground.flat(b.global_position-a.global_position)
		var score=forward.dot(gap.normalized())-.08*gap.length()
		if gap.length_squared()>SLAP_REACH*SLAP_REACH: score-=1.
		if score>best:
			chosen=id
			best=score
	return chosen

func wait_time(c,id: int) -> Vector2:
	var me=c.game.local_player.peer_id
	var peers=c.public.get("team_slap",{}).get("peers",{})
	var mine=deadlines(c,me) if c.game.authority else peers.get(me,Vector2.ZERO)
	var theirs=deadlines(c,id) if c.game.authority else peers.get(id,Vector2.ZERO)
	return Vector2(mine.x,theirs.y)-Vector2.ONE*float(c.game.state.elapsed)

func blocked(c,to: int) -> String:
	var gap=Ground.flat(c.game.players[to].global_position-c.game.local_player.global_position)
	if gap.length_squared()>SLAP_REACH*SLAP_REACH: return "再靠近一点"
	var wait=wait_time(c,to)
	if wait.x>0.: return "冷却 %d 秒"%ceili(wait.x)
	if wait.y>0.: return "同伴受保护 %d 秒"%ceili(wait.y)
	if c.game.local_player.stamina<SLAP_COST: return "需要 %d 点体力"%int(SLAP_COST)
	return ""

# A separate row above normal world prompts survives a door, an E hold
# indicator or a multi-line furniture hint behind the other player.
func show_shortcut(c):
	var to=target(c,APPROACH)
	suggested=false
	if not to:
		if is_instance_valid(shortcut): shortcut.hide()
		return
	var reason=blocked(c,to)
	suggested=reason.is_empty()
	var words="扇巴掌  ·  "+("体力 −%d"%int(SLAP_COST) if suggested else reason)
	if suggested and Prompt.Pad.active: words="View → A  ·  "+words
	if not is_instance_valid(shortcut):
		shortcut=Prompt.new()
		shortcut.name="SlapShortcut"
		c.crosshair.get_parent().add_child(shortcut)
	if shortcut.text!=words:
		shortcut.configure("Z",words,suggested)
		shortcut.reset_size()
		shortcut.queue_redraw()
	shortcut.position=(shortcut.get_parent().size*.5+Vector2(-shortcut.size.x*.5,22.)).round()
	shortcut.show()

func input(c,event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo: return false
	if not event.is_action_pressed("team_slap") and not (event.physical_keycode==0 and event.keycode==KEY_Z): return false
	var to=target(c)
	if not to: return false
	if not blocked(c,to).is_empty(): return true
	var p=c.game.local_player
	if c.game.authority: begin(c,p,to,Vector2(p.yaw,p.pitch))
	else: c.request("team_slap","swing",str(to))
	return true

func stunned(c,id: int) -> bool:
	# Local feedback begins on the actual contact frame. The host also
	# enforces the same interval for a remote player's actions and motion.
	if is_instance_valid(c.game.local_player) and id==c.game.local_player.peer_id:
		return reported and is_instance_valid(palm) and palm.stunned()
	if play.get("mark")!=id or play.result!="slapped": return false
	var age=float(c.game.state.elapsed)-(play.until-Palm.SHOW_TIME+Palm.STRIKE)
	return age>=0. and age<Palm.STUN

func present(c,delta: float=0.):
	show_shortcut(c)
	var scene=current(c)
	if scene.is_empty() or not reported or not is_instance_valid(c.game.local_player) or c.game.local_player.peer_id not in [scene.actor,scene.mark] or not listening(c):
		if is_instance_valid(palm): palm.hide()
		return
	if not is_instance_valid(palm):
		palm=Palm.new()
		c.crosshair.get_parent().add_child(palm)
	var acknowledge=scene.pending and c.game.local_player.peer_id==scene.mark and palm.last_start!=scene.start
	palm.present(c,scene,delta,WINDUP)
	if acknowledge and palm.visible: c.request("team_slap","seen",str(roundi(scene.start*1000.)))
