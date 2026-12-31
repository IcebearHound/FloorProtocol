extends RefCounted
## Saved positions pre-dating the stacked survey belong to a different
## building. Move them ONCE, by department. Items, original IDs, signed
## decisions and the day clock are not reissued. The member row has its own
## revision: its owner may be absent for several more checkpoints.
const G=preload("res://scripts/campaign/section_grade.gd")
const W=preload("res://scripts/campaign/safe07_walk.gd")
const Car=preload("res://scripts/campaign/safe07_freight.gd")
const V=3
const PINS={
	"forecourt":Vector3(.0,.0,16.),"registration":Vector3(-4.,.0,14.),
	"security":Vector3(-7.,.0,-17.5),"hub":Vector3(.0,.0,.5),
	"staff":Vector3(21.,.0,2.),"office":Vector3(30.,.0,-13.),
	"archive":Vector3(-30.,.0,-7.),"storage":Vector3(-37.,.0,-17.5),
	"exchange":Vector3(-6.,-8.4,-17.5),"supply":Vector3(-39.,-8.4,-17.5),
	"power":Vector3(-30.,-8.4,-7.),"pump":Vector3(30.,-8.4,-11.),
	"ward":Vector3(28.5,-4.2,-6.),"medicine":Vector3(-21.,-4.2,-5.5),
	"records":Vector3(-26.,.0,2.),"survey":Vector3(-27.,-8.4,-17.5),
	"lower":Vector3(-27.,-12.6,-17.5),"receipt":Vector3(-10.,-12.6,-4.)
}

static func old(at: Vector3) -> Vector3:
	if at.y< -10.5 and at.x< -23.: return PINS.receipt if at.z> -36. else PINS.lower
	if at.z< -57. and at.x>16.: return PINS.exchange
	if at.z< -54. and at.x< -19.: return PINS.survey
	if at.z< -42.:
		if at.x< -7.: return PINS.storage
		if at.x>=19. and at.z>= -47.: return PINS.ward
		return PINS.pump
	if at.z< -23.:
		if at.x>16.: return PINS.ward
		return PINS.office if at.x< -4. else PINS.medicine
	if at.z>10.:
		return PINS.staff if at.x>=6. else PINS.forecourt
	if at.x>=16. and at.z>=-3.: return PINS.supply
	if at.x>=9. and at.z< -3.: return PINS.power
	if at.x<=-10. and at.z< -2.: return PINS.archive
	if at.x<=-14.: return PINS.records
	if at.x>=5.: return PINS.security
	return PINS.registration if at.z>1. else PINS.hub

static func in_loop(id: int) -> Vector3:
	match id:
		W.MAIN,W.WEST: return G.corner(G.WELLS[id],.0,-G.HALF,1.498)
		W.RETURN: return W.QUEUE+Vector3(3.,.0,3.)
		W.STAFF: return G.LIP+Vector3(.0,-G.HALF,-4.74)
		_: return W.INLET+Vector3(W.GLASS*.5,.0,3.)

# In pre-personal checkpoints the water was shared. Keep completed access
# for the recorded party, and give each trapped owner an independent copy
# of the current stroke. A future late joiner gets no inherited clearance.
static func split_water(s: Dictionary,people: Dictionary):
	var book=s.get("imprints",{})
	if not book.has("water"): return
	var old_water=book.water
	for owner in people.values():
		if owner.is_empty() or owner.has("riser"): continue
		if not old_water.has("restored") and owner.get("walk",-1)!=old_water.leg: continue
		var w=old_water.duplicate()
		book["riser_serial"]=book.get("riser_serial",0)+1
		w["serial"]=book.riser_serial
		w["upper"]=1
		if book.has("folded"): w["folded"]=book.folded
		owner["riser"]=w
	for key in ["water","extra","flight","folded"]: book.erase(key)

static func relocate(s: Dictionary):
	if s.get("section_revision",0)>=V: return
	s["section_revision"]=V
	# Presence of section_file is a contract, not a property of this floor plan.
	if s.get("metro",{}).get("stage","floor")!="floor": return
	# A relay cycle, live scan and door poses refer to the old jambs.
	for key in ["airlock","outlock","transfer_lock","patient_1","patient_2","reserve_lock"]: s.erase(key)
	for key in ["doors","locker_checks","monitor_marks","radar_scans"]: s[key]={}
	s["replay_entities"]=[]
	var book=s.get("imprints",{})
	var negative=book.get("negative",{})
	if not negative.is_empty():
		negative.index=posmod(int(negative.index),W.BLOCKS)
		negative.erase("source")
		negative.erase("sample")
	var count=0
	for actor in s.get("monsters",[]):
		actor.pos=old(actor.pos)
		if actor.pos.y< -8.5: actor.pos=PINS.survey
		actor.pos.x+=.61*((count+1)%3-1)
		count+=1
	for key in ["case_pos","mimic","noise_pos"]:
		if s.get(key) is Vector3: s[key]=old(s[key])
	var deposits={}
	for row in s.get("ground",{}).values():
		if row.region!="facility": continue
		var at=old(Vector3(row.at[0],row.at[1],row.at[2]))
		var lane=int(row.get("walk",-1))
		var mark={}
		if lane in [W.MAIN,W.WEST]: mark=book.get("water",{})
		elif lane>=0 and lane<W.BOOKS.size(): mark=book.get(W.BOOKS[lane],{})
		if not mark.is_empty() and mark.get("leg",lane)==lane and not mark.has(W.CLOSED[lane]): at=in_loop(lane)
		else: row.erase("walk")
		var slot=deposits.get(at,0)
		deposits[at]=slot+1
		var pos=at+Vector3((slot%3-1)*.61,.017,(floori(slot/3.)%3-1)*.61)
		row.at=[pos.x,pos.y,pos.z]
	if not deposits.is_empty(): s.ground_serial=int(s.get("ground_serial",0))+1

static func retained(record: Dictionary,at: Vector3) -> Vector3:
	return old(at) if record.get("section_revision",0)<V else Car.safe_landing(at)

static func missing_carrier(game,record: Dictionary,at: Vector3) -> Vector3:
	if record.get("hidden",false):
		var rig=game.world.dressing.lockers.get(record.get("hide_key",""))
		var outside=record.get("hide_return",[])
		if is_instance_valid(rig) and (record.get("section_revision",0)<V or outside.size()!=3):
			return rig.exit_position()
		if outside.size()==3: at=Vector3(outside[0],outside[1],outside[2])
	return retained(record,at)

# Older rolling snapshots may already have released the carrier and saved
# the binder inside a closed locker. Move only a target in the actual cavity.
static func outside_locker(game,at: Vector3) -> Vector3:
	for rig in game.world.dressing.lockers.values():
		if rig.inner.has_point(rig.to_local(at+Vector3.UP*.48)): return rig.exit_position()
	return at

static func restore(game,p,record: Dictionary):
	var s=game.state
	W.restore_water(s,p.peer_id,record)
	var book=s.get("imprints",{})
	var lane=int(record.get("walk",-1))
	var prior=record.get("section_revision",0)<V
	if p.captured:
		p.position=game.world.layout.CUSTODY
		return
	if p.hidden:
		var rig=game.world.dressing.lockers.get(p.hide_key)
		p.hide_return=rig.exit_position() if prior and is_instance_valid(rig) else retained(record,p.hide_return)
		p.position=p.hide_return
		return
	if lane>=0 and lane<W.BOOKS.size() and not W.record(book,lane,p.peer_id).is_empty():
		if prior: p.position=in_loop(lane)
		W.enter(s,p,lane)
		return
	p.position=retained(record,p.position)
	if prior and p.position==PINS.exchange and book.has("ring") and not book.ring.has("closed"):
		# The first false operator's desk, inside the concealed exchange.
		p.position=G.EXCHANGE+G.CORD+Vector3(0.,0.,-4.57)
	if G.unlisted(p.position) and not s.get("section_file",{}).has("opened"): p.position=PINS.survey
	# A disconnected guest may have been standing between leaves when a
	# partner closed them. Settle on the same side, not in a steel panel.
	for portal in game.world.layout.portals:
		if absf(p.position.y-portal.pos.y)>1.82 or game.world.doors[portal.key].opened: continue
		var jamb=game.world.doors[portal.key].root
		var local=jamb.to_local(p.position)
		if absf(local.z)>.48 or absf(local.x)>portal.width*.5+.18: continue
		local.z=.63 if local.z>=0. else -.63
		p.position=jamb.to_global(local)
