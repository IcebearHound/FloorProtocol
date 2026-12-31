extends RefCounted
## The rolling save owns progress and inventory. Only a failed shift's
## explicit death retry uses these muster points, never Continue or a revive.
const Levels=preload("res://scripts/campaign/safe07_levels.gd")
const GRACE=8.
const ENTRANCES={
	"power_done":"door_power_south",
	"relay_office":"door_office_east",
	"relay_ward":"door_b2_64",
	"relay_pump":"door_b3_46",
	"archive_done":"door_archive",
	"case_delivered":""
}

# The three relays can be thrown in any order. Record that order at the
# actual task boundary; older saves have flags but no chronology.
static func record(s: Dictionary):
	var history=s.get("refuges",[])
	var relays=s.get("wing_relays",{})
	for key in ENTRANCES:
		if not s.get(key,relays.get(key,false)): history.erase(key)
		elif key not in history: history.append(key)
	s["refuges"]=history

static func formation(layout,door: Dictionary,count: int,side: float=-1.) -> Array[Vector3]:
	var slots: Array[Vector3]=[]
	var room=door.positive if side>0 else door.negative
	var axis=Vector3(door.normal.x,0.,door.normal.y)
	var across=Vector3(axis.z,0.,-axis.x)
	for row in range(4,13):
		for column in [0.,-1.,1.,-2.,2.,-3.,3.]:
			var at=door.pos+axis*(row*.5*side)+across*column
			var cell=Levels.cell(at)
			if layout.world.game.nav.is_point_solid(cell): continue
			var pos=Levels.point(cell)
			if layout.at(pos).id!=room.id or not Levels.flight(pos).is_empty(): continue
			if slots.any(func(slot):return slot.distance_squared_to(pos)<.82): continue
			slots.append(pos)
			if slots.size()==count: return slots
	return []

static func destination(layout,s: Dictionary,count: int) -> Dictionary:
	record(s)
	var history=s.refuges
	for i in range(history.size()-1,-1,-1):
		var key=history[i]
		if key=="case_delivered": break
		if not ENTRANCES.has(key): continue
		for door in layout.portals:
			if door.key!=ENTRANCES[key]: continue
			var side=1. if key in ["relay_ward","relay_pump"] else -1.
			var slots=formation(layout,door,count,side)
			if not slots.is_empty():
				return {"slots":slots,"title":layout.at(slots[0]).title,"yaw":atan2(door.normal.x*side,door.normal.y*side)}
	# Same footprint used by ChapterDirector.enter_facility outside car 07.
	var entry=[]
	for i in count:
		entry.append(layout.SPAWN+Vector3((i%4-1.5)*.65,0,floorf(i/4.)))
	return {"slots":entry,"title":layout.named("elevator").title,"yaw":0.}

static func stand_down(game,slots: Array):
	var s=game.state
	preload("res://scripts/exposure_hunt.gd").retire(game,true)
	s.night_phase="recovery"; s.phase_until=s.refuge_until
	s.blackout=false; s.mimic_active=false; s.mimic_target=0; s.mimic_watched=false
	s.mimic_repel_until=s.phase_until
	s["grip"]={}; s["stare"]=0.; s["recoil_until"]=0.
	for key in ["mimic_execute_until","mimic_execution_started","mimic_execution_target","mimic_reveal_until","surge_until"]:
		s.erase(key)
	s.noise_at=0.; s.noise_active=false; s.noise_until=0.
	s.erase("noise_owner"); s.erase("noise_counted")
	s.hide_spots.clear(); game.lockers.reset()
	# Preserve the encounter deck and the actors' identities. A patrol
	# camping the new doorway goes back to a distant patrol waypoint.
	var routes=game.world.layout.routes
	for m in s.monsters:
		m.target=0; m.mode="recover"; m.until=s.phase_until
		m.hit=false; m.heading=Vector3.ZERO; m.erase("recoil")
		if not slots.any(func(at): return at.distance_to(m.pos)<9.): continue
		for i in routes.size():
			var index=(int(m.get("patrol",0))+i)%routes.size()
			var pos=Levels.seated(routes[index])
			if slots.any(func(at): return at.distance_to(pos)<14.): continue
			if s.monsters.any(func(other): return other.pos.distance_to(pos)<2.): continue
			if not Levels.survey(pos) or not Levels.flight(pos).is_empty() or game.nav.is_point_solid(Levels.cell(pos)): continue
			m.pos=pos; m.patrol=index
			break

static func regroup(game) -> String:
	var s=game.state
	s["refuge_until"]=s.elapsed+GRACE
	# A death retry explicitly leaves all private stair and corridor
	# sections. The puzzles themselves remain at the last checkpoint.
	s.get("imprints",{}).erase("walks")
	var place=destination(game.world.layout,s,game.players.size())
	var slot=0
	for p in game.players.values():
		if p.hidden: game.expedition.exit_hiding(p)
		p.captured=false; p.death_until=0.; p.hide_pressure=0.; p.hide_check_after=0.
		p.position=place.slots[slot]; slot+=1
		p.last_safe=p.position; p.target_pos=p.position; p.velocity=Vector3.ZERO
		p.yaw=place.yaw; p.target_yaw=p.yaw; p.pitch=0.; p.face_yaw(p.yaw)
		p.position_revision+=1; p.reset_physics_interpolation()
		p.safe_until=s.refuge_until; p.hurt_until=p.safe_until
		# A pre-combat save can hold 100 just before its alarm was dispatched.
		# A death retry cancels that alarm as well as the active hunt.
		p.exposure_spent=p.exposure>=100.
		if s.case_carrier==p.peer_id: s.case_pos=p.position
	stand_down(game,place.slots)
	return place.title
