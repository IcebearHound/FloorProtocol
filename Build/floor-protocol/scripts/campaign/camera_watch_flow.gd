extends RefCounted
## Local cuts on an ordinary handset. No votes, clocks or chapter progress
## live here. A cut is consumed once, including when the player declines it.
const Shift=preload("res://scripts/campaign/camera_watch_shift.gd")
const Posts=preload("res://scripts/campaign/camera_watch_posts.gd")
var previous=""
var cut_at=-1.
var follow_at=-1.

static func open_alarm(c):
	# Keep the normal offline/locked phone flow if the live shortcut fails.
	if not open(c): c.handbook.open("monitor")

static func destination(c) -> String:
	var f=c.public.five_day
	if f.event not in Shift.Relay.TITLES: return ""
	var post=Shift.assigned(c)
	if not post.is_empty(): return post
	if Shift.needs_record(f):
		return "garage" if f.world.intrusion.shutter_broken else "yard"
	if f.event=="D4-02" and f.done.has("power") and not Shift.pending(f,c.game.players.size()):
		return "" if "garage" in f.world.get("preparation",{}).get("viewed",[]) else "garage"
	var rest=Shift.unchecked(c)
	if not rest.is_empty(): return rest[0]
	# Solo residents and older saves have no cooperative watch award.
	if Shift.alarm_shortcut(f) or (f.event=="D4-03" and f.done.has("record") and not f.done.has("live")):
		return "room"+str(int(c.Layout.assignment(c,c.game.multiplayer.get_unique_id()).room))
	return ""

static func open(c) -> bool:
	var key=destination(c)
	if key.is_empty() or not c.public.cameras.has(key): return false
	if not c.handbook.phone.device_online("monitor") or c.phone_power.level()<=0: return false
	c.channel=key
	c.handbook.open("monitor")
	return true

static func hands_free(c) -> bool:
	var p=c.game.local_player
	if not is_instance_valid(p) or p.downed or p.captured or p.hidden or p.traversing or p.lift_riding or p.revive_target!=0 or p.health<=0: return false
	if not c.game.pointer.gameplay() or c.game.ui_block or c.life_view.sleeping or c.in_conversation(): return false
	if not c.phone_power.carried() or p.carrying_cargo() or p.inventory.equipped not in ["none","phone"]: return false
	if not c.five_day.local_hold.is_empty() or not c.camera_install.key.is_empty() or not c.furniture.session(p.peer_id).is_empty(): return false
	return p.velocity.length_squared()<.5 and c.Layout.contains_home(c,p.global_position) and not c.five_day.Hunt.replaces_objective(c.public,p.peer_id)

func present(c):
	var f=c.public.five_day
	if f.event not in Shift.Relay.TITLES:
		previous=""; cut_at=-1.; follow_at=-1.; return
	var post=Shift.assigned(c)
	var entry=Shift.needs_record(f)
	var cut=entry and (f.world.intrusion.inner_broken or f.world.intrusion.phase=="inner") and c.five_day.intrusion.Evidence.recordable(f.world.intrusion)
	var garage=entry and f.world.intrusion.shutter_broken
	var current=f.event+("/cut" if cut else "/live" if not post.is_empty() else "/garage" if garage else "/entry" if entry else "")
	var changed=not previous.is_empty() and previous!=current
	previous=current
	var viewing=c.modal_key=="handbook" and c.handbook.page=="monitor" and is_instance_valid(c.switchboard) and c.switchboard.is_visible_in_tree()
	var replay=is_instance_valid(c.optical_archive) and c.optical_archive.selected>=0
	if not viewing or not cut or replay or c.channel not in ["yard","garage"]: cut_at=-1.
	var crossed=f.event=="D4-03" and f.done.has("record") and c.channel=="garage"
	if not viewing or not crossed or replay or is_instance_valid(c.switchboard.tape): follow_at=-1.
	if c.paused or c.failure or c.game.campaign_loading.busy or c.receiving_boot: return
	if not viewing:
		# Only a live team shift can call a resident to the handset.
		# Solo players choose when to watch, including after a reload.
		var called=not post.is_empty() or (cut and Shift.pending(f,c.game.players.size()))
		if changed and called and not c.panel.visible and hands_free(c): open(c)
		return
	if replay or is_instance_valid(c.switchboard.tape) or not c.handbook.phone.device_online("monitor"): return
	# Credit is immediate. Give the player a beat to see and click the
	# crossing before the automatic cut; a manual seek/switch cancels it.
	if crossed and changed and follow_at<0: follow_at=float(c.public.total_time)+1.2
	if follow_at>=0:
		if float(c.public.total_time)<follow_at: return
		follow_at=-1.
		if not post.is_empty() or not Shift.pending(f,c.game.players.size()): c.switchboard.follow(destination(c))
		return
	if changed and not post.is_empty():
		c.switchboard.follow(post)
		return
	if not entry or c.channel not in ["yard","garage"]: return
	if changed and garage and c.channel=="yard": c.switchboard.follow("garage")
	if not cut: return
	# A resident who missed the crossing can see it as soon as the
	# visitors reach the inner door. Never play over a deliberate DVR seek.
	if cut_at<0: cut_at=float(c.public.total_time)+.7
	if float(c.public.total_time)>=cut_at:
		cut_at=-1.
		c.five_day.intrusion.play_on_monitor()

# The next glass already exists. Divide unseen tests in the same order
# as the posts. At night only street observers take an uncovered bedroom;
# the other residents keep seeing what is happening at their own door.
static func sweep(c,event: String,posts: Dictionary,peer: String) -> Array:
	if event!=c.public.five_day.event or not posts.has(peer): return []
	var options=[]
	if event=="D4-02":
		options=c.five_day.preparation.surveillance.required()
	else:
		for room in c.public.five_day.world.intrusion.rooms: options.append("room"+str(int(room)))
	return distribute(event,posts,peer,options)

static func distribute(event: String,posts: Dictionary,peer: String,options: Array) -> Array:
	var readers=posts.keys()
	if event!="D4-02": readers=readers.filter(func(id): return not posts[id].begins_with("room"))
	if peer not in readers: return []
	var occupied=posts.values()
	var loose=options.filter(func(site): return site not in occupied)
	var result=[]
	for i in range(readers.find(peer),loose.size(),readers.size()): result.append(loose[i])
	return result
