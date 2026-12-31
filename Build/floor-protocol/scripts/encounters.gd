extends Node
const Levels=preload("res://scripts/campaign/safe07_levels.gd")
const Passage=preload("res://scripts/campaign/safe07_walk.gd")

const Timeline=preload("res://scripts/execution_timeline.gd")
var game: Node
var automatic=true
var views={}
var paths={}
var path_clocks={}
var deck: Array=[]
var cursor=0
var patrol_roster: Array=[]
var old_modes={}
var round_id=-1
const Porter=preload("res://scripts/campaign/night_porter.gd")
const MELEE_REACH=1.65
const Rush=preload("res://scripts/campaign/rush_line.gd")
const SPAWNS=preload("res://scripts/floor_plan.gd").MONSTER_SPAWNS
const HINTS={"borrower":"它借用了同事的脸。用监控雷达核对登记身份，别只相信外貌。","listener":"它在听。松开 Shift，低姿离开；诱饵能转移它。", "watcher":"它朝着光走来。关闭手电，离开视线。", "brute":"它正在蓄力。躲到侧面或墙后。", "stalker":"它盯上了落单者。与同事会合，或用感应仪争取时间。"}

func kind_for(key: String) -> String:
	if "wrapper" in key: return "listener"
	if "watcher" in key: return "watcher"
	if "frankie" in key or "juggernaut" in key: return "brute"
	if "Monster" in key: return "listener" if key.hash()%2==0 else "watcher"
	return "stalker"

func reset():
	deck=game.cast.pool("threat").map(func(e): return e.key)
	# Every source monster is in the encounter deck, without repeating until exhausted.
	for i in range(deck.size()-1,0,-1):
		var j=game.rng.randi_range(0,i)
		var tmp=deck[i]; deck[i]=deck[j]; deck[j]=tmp
	cursor=0
	paths.clear(); path_clocks.clear(); old_modes.clear()
	game.state["monsters"]=[]
	game.state["monster_seen"]=[]
	game.state["monster_rotation_at"]=85.0
	for slot in range(3): spawn_slot(slot)
	spawn_borrower()

func forget_inspection(serial: int):
	var id="monster_"+str(serial)
	game.lockers.cancel(id)
	game.lockers.passes.erase(id)

func next_patrol_serial() -> int:
	# The appearance deck restarts when the scene loads, not the saved
	# patrols. Borrowers and personal pursuers own separate serial ranges.
	var serial=0
	for m in game.state.monsters:
		if m.kind!="borrower" and not m.has("pursuing"): serial=maxi(serial,m.serial)
	return serial+1

func adopt_patrols():
	var roster=game.state.monsters
	if is_same(patrol_roster,roster): return
	patrol_roster=roster
	var seen={}
	for m in roster:
		if m.kind=="borrower" or m.has("pursuing"): continue
		if seen.has(m.serial):
			# Older resumed shifts could assign one serial to two guards.
			# Neither may inherit a partly forced door of uncertain ownership.
			forget_inspection(m.serial)
			m.serial=next_patrol_serial()
		seen[m.serial]=true

func spawn_slot(slot: int):
	var s=game.state
	adopt_patrols()
	var key=deck[cursor%deck.size()]
	cursor+=1
	var pos=Levels.seated(SPAWNS[slot])
	if game.nav_ready:
		var c=game.reachable_cell(pos); pos=Levels.point(c)
	var item={"key":key,"kind":kind_for(key),"pos":pos,"yaw":0.0,"mode":"idle","until":s.elapsed+5,"target":0,"home":slot,"spawned":s.elapsed,"seen":s.elapsed,"serial":next_patrol_serial(),"heading":Vector3.ZERO,"hit":false,"patrol":slot*17,"patrol_until":s.elapsed+25}
	if s.monsters.size()<=slot: s.monsters.append(item)
	else:
		forget_inspection(s.monsters[slot].serial)
		s.monsters[slot]=item
	if key not in s.monster_seen: s.monster_seen.append(key)
	paths.erase(slot); path_clocks.erase(slot)

func spawn_borrower():
	var pool=game.cast.pool("staff")
	var item={"key":pool[game.rng.randi_range(0,pool.size()-1)].key,"kind":"borrower","pos":Vector3(-30,0,-7),"yaw":0.0,"mode":"idle","until":game.state.elapsed+5,"target":0,"home":3,"spawned":game.state.elapsed,"seen":game.state.elapsed,"serial":100000,"heading":Vector3.ZERO,"hit":false,"patrol":42,"patrol_until":game.state.elapsed+25,"copied_peer":0,"disguise_target":-1}
	game.state.monsters.append(item)

func borrow_face(m,victim):
	if m.get("disguise_target",-1)==victim.peer_id: return
	var allies=[]
	for ally in game.players.values():
		if ally.peer_id!=victim.peer_id and not ally.captured and game.cast.allowed(ally.skin): allies.append(ally)
	if not allies.is_empty():
		var ally=allies[game.rng.randi_range(0,allies.size()-1)]
		m.key=ally.skin; m.copied_peer=ally.peer_id
	else:
		var pool=game.cast.pool("staff")
		m.key=pool[game.rng.randi_range(0,pool.size()-1)].key; m.copied_peer=0
	m.disguise_target=victim.peer_id

# The repeating walks overlap the patrol grid in world space, not in
# play. A body there cannot strike or be struck across the two sections.
func on_patrol_floor(p) -> bool:
	return Passage.lane(game.state,p)<0 and not Levels.private_floor(p.position)

func eligible(p) -> bool:
	if game.director.Car.aboard(game.state,p) or not on_patrol_floor(p): return false
	return not p.downed and not p.captured and not p.hidden and p.death_until<=game.state.elapsed and p.safe_until<=game.state.elapsed

func visible_to(m,p) -> bool:
	return eligible(p) and p.position.distance_to(m.pos)<14 and game.clear_line(m.pos+Vector3(0,1.4,0),p.position+Vector3(0,1.3,0))

func sees(p) -> bool:
	for m in game.state.get("monsters",[]):
		if visible_to(m,p) and p.position.distance_to(m.pos)<10: return true
	return false

func nearest_distance(pos: Vector3) -> float:
	var d=100.0
	for m in game.state.get("monsters",[]): d=minf(d,pos.distance_to(m.pos))
	return d

func select_target(m):
	if m.has("pursuing"):
		# The alarm gives away a position, not permission to hit through
		# a wall. Windup and contact still require real sight and reach.
		var marked=game.players.get(m.pursuing)
		return marked if is_instance_valid(marked) and eligible(marked) else null
	var best=null
	var score=0.0
	for p in game.players.values():
		if not eligible(p): continue
		var distance=p.position.distance_to(m.pos)
		if distance>17: continue
		var visible=visible_to(m,p)
		var value=30.0 if visible and distance<MELEE_REACH else 0.0
		match m.kind:
			"listener":
				var speed=Vector2(p.velocity.x,p.velocity.z).length()
				if not p.crouching and speed>1.8 and distance<12: value=20-distance
				if game.state.elapsed<p.quiet_rule.heard_until: value=24-distance
				if distance<2.2 and visible: value=25
			"watcher":
				if p.effective_flashlight() and visible: value=22-distance
				if distance<1.8 and visible: value=25
			"borrower":
				if visible: value=20-distance
			"brute":
				if visible: value=20-distance
			"stalker":
				var alone=true
				for ally in game.players.values():
					if ally!=p and eligible(ally) and ally.position.distance_to(p.position)<4: alone=false
				if visible and (alone or distance<3): value=18-distance
		if value>score: score=value; best=p
	return best

func move_actor(slot: int,m,destination: Vector3,speed: float,delta: float):
	path_clocks[slot]=float(path_clocks.get(slot,1.0))+delta
	if path_clocks[slot]>.45:
		path_clocks[slot]=0.0
		var start=game.reachable_cell(m.pos); var goal=game.reachable_cell(destination)
		if not game.nav.is_in_boundsv(start) or not game.nav.is_in_boundsv(goal): return
		paths[slot]=game.nav.get_point_path(start,goal,true)
	var path=paths.get(slot,PackedVector3Array())
	if path.size()<2: return
	var target=path[1]
	if not game.try_ai_door(m.pos,target): return
	var next=m.pos.move_toward(target,speed*delta)
	if game.clear_line(m.pos+Vector3(0,.9,0),next+Vector3(0,.9,0)):
		var direction=target-m.pos
		if direction.length()>.02: m.yaw=atan2(direction.x,direction.z)
		m.pos=next
	if m.pos.distance_to(target)<.08: path.remove_at(0)
	paths[slot]=path

func begin_execution(p,source: Vector3,attacker: Dictionary={}) -> bool:
	if not eligible(p): return false
	# A patrol and the stare can occupy the same patch of floor. Only
	# the stare has no patrol record; never guess by nearest position.
	var is_mimic=attacker.is_empty()
	if is_instance_valid(game.campaign) and game.campaign.enabled:
		var hit={"kind":"borrower","skin":game.world.mimic.appearance} if is_mimic else {"kind":attacker.kind,"skin":attacker.get("key","")}
		game.campaign.vitals.down(p,hit)
		return true
	p.death_started=game.state.elapsed
	p.death_until=p.death_started+Timeline.DURATION
	p.death_source=source+Vector3(0,1.65,0)
	p.death_actor=game.world.mimic.appearance if is_mimic else attacker.key
	p.death_style="grab" if is_mimic else Timeline.style(attacker.kind)
	p.death_serial=-1 if is_mimic else attacker.serial
	p.monitor=false; p.stationary_monitor=false; p.badge=false; p.task_hold=false; p.hold_progress=0; p.velocity=Vector3.ZERO
	game.storage.close(p)
	p.inventory.bag_open=false; p.inventory.action_until=0.0; p.inventory.action=""; p.badge_until=0
	if not is_mimic:
		attacker.mode="kill"; attacker.until=p.death_until; attacker.target=p.peer_id; attacker.hit=true
		var facing=p.position-source
		attacker.yaw=atan2(facing.x,facing.z)
	else:
		game.state.mimic_active=false
		game.state.mimic_repel_until=p.death_until+10
		game.state["mimic_execute_until"]=p.death_until
		game.state["mimic_execution_started"]=p.death_started
		game.state["mimic_execution_target"]=p.peer_id
		game.state["mimic_reveal_until"]=p.death_until
	game.director.drop_case(p)
	game.broadcast_sound("attack_grab",source)
	if p.local: game.hud.close_modal()
	return true

func stagger(m: Dictionary,p):
	var away=m.pos-p.position
	away.y=0.
	if away.length()>.01: m["recoil"]=away.normalized()*.86

func recoil(m: Dictionary,delta: float):
	# Stay on this corridor's walk grid. A closed door or the wall behind
	# the actor catches the shove, without shortening the stagger.
	var step=m.recoil.limit_length(4.2*delta)
	var to=Levels.seated(m.pos+step)
	var cell=Levels.cell(to)
	if game.nav.is_in_boundsv(cell) and not game.nav.is_point_solid(cell) and game.clear_line(m.pos+Vector3.UP,to+Vector3.UP+step.normalized()*.25):
		m.pos=to
		m.recoil-=step
		if m.recoil.length()>.001: return
	m.erase("recoil")

func tick(delta: float):
	var s=game.state
	adopt_patrols()
	for p in game.players.values():
		if p.death_until>0 and s.elapsed>=p.death_until:
			p.death_until=0
			# A lethal execution leaves the body where the attack ended.
			# Administrative detention is a separate, non-lethal state.
			game.campaign.vitals.down(p)
	if not automatic or not game.nav_ready: return
	preload("res://scripts/exposure_hunt.gd").tick(game)
	var forced_still=s.rules.has("bell") and fmod(s.elapsed,48)>=40 and fmod(s.elapsed,48)<44
	for slot in range(s.monsters.size()):
		var m=s.monsters[slot]
		for p in game.players.values():
			if on_patrol_floor(p) and game.director.observing(p,m.pos): m.seen=s.elapsed
		var locker_id="monster_"+str(m.serial)
		if forced_still:
			game.lockers.review(locker_id,m.pos,delta,true)
			continue
		if m.mode in ["kill","stun","recover"]:
			if m.mode=="stun" and m.has("recoil"): recoil(m,delta)
			game.lockers.cancel(locker_id)
			if s.elapsed<m.until: continue
			m.mode="idle"
		if m.mode=="windup":
			if s.elapsed<m.until: continue
			m.mode="charge" if m.kind=="brute" else "attack"
			m.until=s.elapsed+(1.25 if m.kind=="brute" else .42)
			m.hit=false
		if m.mode in ["attack","charge"]:
			if m.mode=="charge":
				var next=Levels.seated(m.pos+m.heading*7.0*delta)
				var c=Levels.cell(next)
				if not game.nav.is_in_boundsv(c) or game.nav.is_point_solid(c) or not game.clear_line(m.pos+Vector3(0,1,0),next+Vector3(0,1,0)):
					m.mode="recover"; m.until=s.elapsed+3
					game.broadcast_sound("door",m.pos)
					continue
				m.pos=next
			var p=game.players.get(m.target)
			if p and eligible(p) and not m.hit and contact_range(m,p) and visible_to(m,p) and (m.mode=="charge" or m.until-s.elapsed<=.42-Timeline.HIT_DELAY):
				if is_instance_valid(game.campaign) and game.campaign.enabled:
					# A blocked swing has spent its contact, too. Never keep
					# a charge live inside a just-released victim's capsule.
					if not game.campaign.survival.contact(p,m):
						m.mode="recover"; m.until=s.elapsed+2.3
				else: begin_execution(p,m.pos,m)
			elif s.elapsed>=m.until:
				m.mode="recover"; m.until=s.elapsed+2.3
			continue
		var p=select_target(m)
		var inspection=game.lockers.review(locker_id,m.pos,delta,false,p!=null,m.get("pursuing",0))
		if not inspection.is_empty():
			m.target=inspection.peer; m.mode="inspect"
			var facing=inspection.door-m.pos; m.yaw=atan2(facing.x,facing.z)
			if inspection.stage=="approach":
				# Grid points never coincide with some cabinet fronts. Close
				# the last step on the real aisle, not a rounded nav cell.
				var pace=1.7 if inspection.get("witness",false) else .9
				if m.pos.distance_to(inspection.front)<1.35 and game.clear_line(m.pos+Vector3.UP,inspection.front+Vector3.UP):
					m.pos=m.pos.move_toward(inspection.front,pace*delta)
				else: move_actor(slot,m,inspection.front,pace,delta)
			continue
		if m.mode=="kill": continue # A locker inspection can start an execution above.
		if p:
			if m.kind=="borrower": borrow_face(m,p)
			if m.target!=p.peer_id:
				if s.get("campaign_mode",false) and Porter.Uniform.DYES.has(m.kind):
					# Don't run the previous patrol path for another .45s
					# while the lens is already fixed on a new light.
					path_clocks.erase(slot)
					paths.erase(slot)
				if not m.has("pursuing"): _announce_acquisition(p.peer_id,m.kind)
			m.target=p.peer_id
			var distance=p.position.distance_to(m.pos)
			if distance<(8.0 if m.kind=="brute" else MELEE_REACH) and visible_to(m,p):
				m.mode="windup"; m.until=s.elapsed+windup(m)
				m.heading=(p.position-m.pos).normalized(); m.yaw=atan2(m.heading.x,m.heading.z)
				if s.get("campaign_mode",false) and Porter.Uniform.DYES.has(m.kind):
					game.broadcast_sound("porter_"+m.kind,m.pos+Vector3.UP*1.4)
				else:
					var call_key="enemy_brute_draw" if m.kind=="brute" else "enemy_"+m.kind+"_strike"
					game.broadcast_sound(call_key,m.pos+Vector3.UP*1.47)
			else:
				m.mode="run"
				move_actor(slot,m,p.position,3.5 if m.kind=="listener" or m.has("pursuing") else 2.7,delta)
		else:
			if m.target!=0 and s.get("campaign_mode",false) and Porter.Uniform.DYES.has(m.kind):
				path_clocks.erase(slot)
				paths.erase(slot)
			m.target=0; m.mode="walk"
			var route=game.world.layout.routes
			if not m.has("patrol"): m.patrol=slot*17; m.patrol_until=s.elapsed+25
			var destination=route[int(m.patrol)%route.size()]
			if m.pos.distance_to(destination)<1.1 or s.elapsed>m.patrol_until:
				m.patrol=(int(m.patrol)+7)%route.size(); m.patrol_until=s.elapsed+35
				destination=route[m.patrol]
			if s.get("noise_active",false) and m.kind=="listener" and m.pos.distance_to(s.noise_pos)<26: destination=s.noise_pos
			move_actor(slot,m,destination,1.0,delta)
	# Replace only unseen, unengaged entities, away from every player.
	if s.elapsed>s.monster_rotation_at:
		for slot in range(mini(3,s.monsters.size())):
			var m=s.monsters[slot]
			if m.target!=0 or m.mode not in ["walk","idle"] or s.elapsed-m.seen<12: continue
			var safe=true
			for p in game.players.values():
				if p.position.distance_to(SPAWNS[slot])<10 or p.position.distance_to(m.pos)<8: safe=false
			if safe: spawn_slot(slot); s.monster_rotation_at=s.elapsed+40; break

func contact_range(m: Dictionary,p) -> bool:
	if m.mode=="charge" and game.state.get("campaign_mode",false): return Rush.touches(m,p.position)
	return p.position.distance_to(m.pos)<MELEE_REACH

func windup(m: Dictionary) -> float:
	if game.state.get("campaign_mode",false): return 1.06 if m.kind=="brute" else .62
	return Timeline.BRUTE_WINDUP if m.kind=="brute" else Timeline.WINDUP

func _announce_acquisition(peer: int,kind: String):
	if not game.state.get("campaign_mode",false): game.notify_player(peer,HINTS[kind],4)

func repel(p) -> bool:
	var hit=false
	for m in game.state.get("monsters",[]):
		if p.position.distance_to(m.pos)<7 and visible_to(m,p):
			m.mode="stun"; m.until=game.state.elapsed+4; m.target=0
			m["pulse_owner"]=p.peer_id
			m["pulse_end"]=m.until
			hit=true
	return hit

func _process(delta):
	# Residential/convoy/intake scenes own their cast. Do not build the hidden
	# facility's monsters from the generated round state during campaign entry.
	if is_instance_valid(game.campaign) and game.campaign.active:
		for v in views.values(): v.visible=false
		return
	var s=game.state
	if s.is_empty():
		for v in views.values(): v.visible=false
		return
	var live=[]
	var still=s.has("rules") and preload("res://scripts/night_director.gd").second_bell_active(s)
	for m in s.get("monsters",[]):
		var id=str(m.home)
		live.append(id)
		var uniform=s.get("campaign_mode",false) and Porter.Uniform.DYES.has(m.kind)
		var v=views.get(id)
		# A patrol slot can change roles on rotation, or be reused after a
		# campaign ends. Do not leave its old silhouette or animation attached.
		if v and ((v is Porter)!=uniform or (uniform and v.kind!=m.kind)):
			v.hide(); v.queue_free()
			old_modes.erase(id)
			v=null
		if not v:
			v=Porter.new() if uniform else load("res://scripts/staff_avatar.gd").new()
			game.world.add_child(v)
			if uniform: v.fit(m)
			else: v.build(true,3,m.key)
			views[id]=v
			v.position=m.pos
		if (uniform or m.has("pursuing")) and not v.visible:
			if uniform: v.last=-1.
			v.position=m.pos
			v.rotation.y=m.yaw
		if v.appearance!=m.key:
			if uniform: v.appearance=m.key
			else: v.change_appearance(m.key,true)
			v.position=m.pos
		v.visible=game.phase!="menu"
		if is_instance_valid(game.local_player):
			var victim=game.local_player
			if victim.death_until>s.elapsed and victim.death_serial==m.serial: v.visible=false
		if uniform and v.serial!=m.serial:
			v.serial=m.serial
			v.last=-1.; v.phase=0.; v.landings=0
			v.position=m.pos; v.rotation.y=m.yaw
		if uniform and v.position.distance_squared_to(m.pos)>2.25:
			v.last=-1.
			v.position=m.pos
			v.rotation.y=m.yaw
		v.position=v.position.lerp(m.pos,minf(1,delta*16))
		v.rotation.y=lerp_angle(v.rotation.y,m.yaw,minf(1,delta*9))
		if uniform:
			var now=s.elapsed
			# Remote snapshots do not advance between packets. Interpolate the
			# body but never predict a second attack or a hit.
			if not game.authority and v.last>=now and v.last-now<.16:
				now=minf(v.last+delta,now+.09)
			if v.pose(m,now,windup(m),still) and game.phase=="playing" and v.is_visible_in_tree():
				game.sound.treads.porter(game.sound,v,m)
			continue
		v.locomotion="run" if m.mode in ["run","charge"] else "walk" if m.mode=="walk" else "inspect" if m.mode=="inspect" else "idle"
		if m.mode=="kill":
			var victim=game.players.get(m.target)
			if victim and victim.death_until>s.elapsed:
				var clip="motion/kill_"+victim.death_style
				v.action="kill_"+victim.death_style; v.action_until=v.clock+maxf(.01,victim.death_until-s.elapsed)
				if v.animation.current_animation!=clip: v.animation.play(clip,.035)
				v.animation.speed_scale=1
				v.animation.seek(clampf(s.elapsed-victim.death_started,0,Timeline.DURATION),true)
				v.weapon.sync(); v.weapon.execution_time(s.elapsed-victim.death_started)
				continue
		var token=str(m.serial)+m.mode+str(m.until)
		if old_modes.get(id,"")!=token:
			old_modes[id]=token
			if m.mode in ["windup","attack","kill","stun","recover"]:
				v.play_action("hurt" if m.mode=="recover" else m.mode,maxf(.05,m.until-s.elapsed))
	for id in views: if id not in live: views[id].visible=false
