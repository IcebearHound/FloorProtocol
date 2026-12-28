extends RefCounted
## The last thing to move in the west bedroom isn't on the CCTV. The light
## response uses the host's player poses, not a local camera, key or timer.
## Once free, this is an ordinary ground cell: the usual G/E custody, saves,
## owner checks and battery uses apply even if the room has gone quiet.
const Ground=preload("res://scripts/ground_items.gd")
const START=1.35
const REACH=3.42
const STEADY=1.2
const PLANK=3.801636
const RAIL=-4.884
const CELL=.427
const SLOTS=[.341,1.472,.728,1.087]

static func valid(value:Variant) -> bool:
	if not value is Dictionary: return false
	for k in ["at","place","lit","released"]:
		var v=value.get(k)
		if not (v is float or v is int) or not is_finite(v): return false
	if value.place!=floor(value.place) or value.place<0 or value.place>=SLOTS.size(): return false
	return value.at>=0 and value.lit>=0 and value.lit<=STEADY and (value.released==-1. or value.released>=value.at)

static func anchor(c,place:int) -> Vector3:
	return c.Layout.house_node(c).to_global(Vector3(RAIL,PLANK+.001,SLOTS[place]))

static func spot(c,place:int) -> Vector3:
	return anchor(c,place)+Vector3.RIGHT*CELL

static func empty(rows:Dictionary,at:Vector3) -> bool:
	if rows.size()>=Ground.LIMIT: return false
	for row in rows.values():
		if row.region!="home": continue
		if Ground.position(row).distance_to(at)<.16+.5*Ground.span(row.item): return false
	return true

static func watching(c,p,at:Vector3) -> bool:
	if not Ground.Physical.live(p) or p.monitor or p.lift_riding or p.inventory.bag_open or not p.effective_flashlight(): return false
	if p.global_position.distance_squared_to(at)>6.25 or absf(p.global_position.y-at.y)>.6: return false
	var eye=p.global_position+Vector3.UP*(1.04 if p.crouching else 1.64)
	var axis=Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	var to=at-eye
	if to.cross(axis).length_squared()>.094 or to.normalized().dot(axis)<.939: return false
	return c.game.clear_line(eye,at)

static func tick(w,s:Dictionary,delta:float):
	var c=w.c
	var data=c.model.data
	if not data.five_day.done.has("wake"): return
	var now=float(data.total_time)
	if not s.has("palm"):
		# Only in the furnished A02 bedroom. Don't reach through an older
		# floor plan, or over something the players already put down.
		if c.map.get_meta("layout_revision","")!=c.Layout.REVISION or not s.rooms.any(func(i): return int(i)==0): return
		var place=-1
		var rows=data.get("physical_items",{}).get("ground",{})
		for i in SLOTS.size():
			if empty(rows,spot(c,i)):
				place=i; break
		if place<0: return
		s["palm"]={"at":now,"place":place,"lit":0.,"released":-1.}
	var palm=s.palm
	if palm.released>=0 or now-palm.at<REACH: return
	var landing=spot(c,int(palm.place))
	var lit=false
	for p in c.game.players.values():
		if watching(c,p,landing+Vector3(-.064,.095,0.)):
			lit=true
			break
	# Multiple lamps may take over from one another but never stack.
	# A glance is not a solve. A nearby plank can break the line of sight.
	palm.lit=move_toward(float(palm.lit),STEADY if lit else 0.,minf(delta,.08)*(1. if lit else 2.7))
	if palm.lit<STEADY: return
	var store=c.game.ground.ledger(true)
	var loose=store.get("ground",{})
	if not empty(loose,landing): return
	var serial=int(store.get("ground_serial",0))+1
	loose[str(serial)]={"at":[landing.x,landing.y,landing.z],"region":"home","item":"battery","yaw":-PI*.5}
	store["ground"]=loose
	store["ground_serial"]=serial
	palm.released=now
	w.commit()
