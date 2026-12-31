extends RefCounted
## The mixer reads public poses on each peer. No extra packets, AI rolls,
## timers in saves, or player-relative "ghost" sounds from an empty corridor.
const ROLES=["brute","listener","watcher","stalker","borrower","visitor","alley","gaze"]
const MOMENTS=["brute_draw","attic_lintel","attic_slit","attic_draw","attic_dart","attic_flee",
	"wick_draw","umbrella_hold","umbrella_draw","umbrella_rush","keeper_listen","keeper_rush"]
const Voice=preload("res://scripts/dialogue/qwen_voice.gd")
var Chapter: Script:
	get:
		if Chapter==null: Chapter=load("res://scripts/campaign/five_day_rules.gd")
		return Chapter
const HEIGHT=Vector3(0,1.47,0)
const Listener=preload("res://scripts/player_hearing.gd")
var cast={}
var attached={}
var best={}
var next_breath=0.
var next_call=0.
var next_strike=0.

static func paths() -> Dictionary:
	var files={}
	var names=MOMENTS.duplicate()
	for role in ROLES:
		for cue in ["breath","find","strike"]: names.append(role+"_"+cue)
	for name in names: files["enemy_"+name]="res://assets/audio/enemy/"+name+".wav"
	return files

static func urgent(key: String) -> bool:
	return key.ends_with("_strike") or key.ends_with("_rush") or key.ends_with("_dart") or key.ends_with("_draw") or key in ["enemy_keeper_listen","enemy_gaze_find"]

# Only the actual sound follows the moving mouth. The hearing ring retains
# the original bearing. finish_effect_voice unbinds before any pool reuse.
func attach(fx,player,source: Node3D):
	if source!=null:
		for old in attached.keys():
			if attached[old].source==source: release(fx,old)
	attached[player]={"source":source,"offset":player.global_position-source.global_position if source!=null else Vector3.ZERO,"fixed":source==null}

func release(fx,player):
	player.stop()
	fx.finish_effect_voice(player)

func follow(fx,live: bool):
	for player in attached.keys():
		var link=attached[player]
		if not live:
			release(fx,player)
		elif not link.fixed:
			if not is_instance_valid(link.source) or not link.source.is_visible_in_tree():
				release(fx,player)
			else: player.global_position=link.source.global_position+link.offset

func update(fx):
	var g=fx.game
	var c=g.campaign
	var chapter=is_instance_valid(c) and c.active
	var loading=g.get("campaign_loading")
	var in_round=g.phase=="playing" and is_instance_valid(g.local_player) and not (loading and loading.busy)
	var live=in_round
	if chapter: live=live and not c.paused and not c.failure and not c.public.get("five_day",{}).get("failed",false)
	follow(fx,live)
	if not live:
		if not in_round:
			cast.clear()
			next_breath=0.; next_call=0.; next_strike=0.
		return
	best.clear()
	if chapter:
		if Chapter.active(c.public): residents(fx,c)
	else: facility(fx,g)
	for id in cast.keys():
		if cast[id].seen!=fx.clock: cast.erase(id)
	if best.is_empty(): return
	var b=best
	var gain=-16. if b.rank==0 else -10.
	var at=b.actor.global_position+HEIGHT
	# One obstruction query on onset, never a ray for every actor or frame.
	# Keep committed attacks clear even during a last-second dodge.
	if b.rank<2 and not g.clear_line(Listener.spatial_origin(g.local_player),at): gain-=5.
	fx.spatial("enemy_"+b.role+"_"+b.cue,at,gain,b.actor)
	next_breath=fx.clock+3.1
	if b.rank>0: next_call=fx.clock+1.08
	if b.rank==2: next_strike=fx.clock+.38

func residents(fx,c):
	var actors=c.public.five_day.get("world",{}).get("actors",{})
	var now=float(c.public.total_time)
	for key in actors:
		var row=actors[key]
		if row.phase=="left": continue
		var alley=key=="alley_figure"
		var hostile=row.chasing or (alley and row.phase=="pursuit")
		if not hostile and not row.has("tell"): continue
		var tell=row.get("tell",{})
		var swing=tell.get("phase","")=="windup" and float(tell.end)>now
		if not hostile and not swing: continue
		var role="alley" if alley else "borrower" if key in ["fake_courier","optional_courier"] else "visitor"
		# The ordinary resident and the disguised courier are silent until
		# they turn hostile. Lost trails whisper after the existing shoe scrape.
		var mode="seek" if row.get("listening",false) else "run"
		if swing: mode="strike" if float(tell.end)-now>.16 else "quiet"
		elif not tell.is_empty(): mode="quiet"
		observe(fx,c.five_day.actors.get(key),role,mode,now,int(tell.get("id",row.get("target",0))))

func facility(fx,g):
	var s=g.state
	if s.is_empty(): return
	var now=float(s.elapsed)
	if s.has("rules") and preload("res://scripts/night_bell.gd").active(s): return
	for m in s.get("monsters",[]):
		# The borrowed face gets a voice only on the reveal (windup RPC).
		if m.kind=="borrower": continue
		var actor=g.monsters.views.get(str(m.home))
		var mode="quiet"
		match m.mode:
			"idle","walk": mode="patrol"
			"inspect": mode="seek"
			"run": mode="run"
			"charge": mode="strike"
			"attack":
				# Uniformed porters keep their mechanical windup untouched.
				# Other melee voices already travelled with the windup RPC.
				if s.get("campaign_mode",false): mode="strike"
		observe(fx,actor,m.kind,mode,now,m.target,m.serial)
	if s.get("mimic_active",false) and not g.monitoring.mimic_cloaked():
		var mode="quiet"
		if not s.get("grip",{}).is_empty(): mode="strike"
		elif s.get("mimic_watched",false): mode="seek"
		observe(fx,g.world.mimic,"gaze",mode,now,int(s.get("mimic_target",0)))

# A phase edge can speak once. Spacing uses mixer time; a held snapshot
# cannot advance a patrol breath. Never queue a stale shout for later.
func observe(fx,actor,role: String,mode: String,now: float,target: int,generation: int=0):
	if not is_instance_valid(actor) or not actor.is_visible_in_tree(): return
	var id=actor.get_instance_id()
	var part=cast.get(id)
	if part==null or part.generation!=generation or now<part.time:
		part={"generation":generation,"mode":"","breathe":0.,"find":0.,"strike":0.,"time":now}
		cast[id]=part
	part.seen=fx.clock; part.time=now
	var changed=part.mode!=mode
	part.mode=mode
	if changed: part.breathe=now+(.32 if mode=="seek" else 1.25 if mode=="patrol" else 5.4)
	var rank=0
	if changed and mode=="strike" and fx.clock>=part.strike:
		part.strike=fx.clock+1.42
		if fx.clock<next_strike: return
		rank=2
	elif changed and mode=="run" and fx.clock>=part.find:
		part.find=fx.clock+6.3
		if fx.clock<next_call: return
		rank=1
	elif mode in ["run","patrol","seek"] and now>=part.breathe:
		if fx.clock<next_breath or Voice.active_players>0:
			part.breathe=now+maxf(.5,next_breath-fx.clock)
			return
		part.breathe=now+9.8+float(id%7)*.71
	else: return
	var listener=fx.game.local_player
	var distance=Listener.spatial_origin(listener).distance_to(actor.global_position+HEIGHT)
	if distance>(10.5 if rank==0 else 21.): return
	# Among a group prefer the swing aimed at this peer, then the closest.
	var score=rank*50.+(24. if target==listener.peer_id else 0.)-distance
	if not best.is_empty() and best.score>=score: return
	best={"actor":actor,"role":role,"rank":rank,"score":score,"cue":["breath","find","strike"][rank]}
