extends RefCounted
## An actual shoe print, not an ambient loop. The second stride on the
## forecourt must repeat the particular heel that touched the ground.
const FLOORS=["board","tile","tarmac","soil","water","vault"]
const PREFIX="step_"
const Listener=preload("res://scripts/player_hearing.gd")
var recent=""
var last_variant=-1
var last_at=Vector3.INF
var phase=.32
var contacts=0
var rng=RandomNumberGenerator.new()

static func paths() -> Dictionary:
	var files={}
	for kind in FLOORS:
		for variant in 4:
			var code=kind+"_"+str(variant)
			files[PREFIX+code]="res://assets/treads/"+code+".wav"
	return files

static func bank(samples: Dictionary):
	var files=paths()
	for key in files: samples[key]=load(files[key])

static func pavement(c,at: Vector3) -> bool:
	if not is_instance_valid(c.map): return false
	var ground=c.map.to_local(at)
	if absf(ground.y)>.42: return false
	var here=Vector2(ground.x,ground.z)
	for strip in c.map.get_meta("road_bounds",[]):
		if strip.grow(2.42).has_point(here): return true
	return false

static func surface(p,c) -> String:
	var at=p.global_position
	var ray=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.16,at-Vector3.UP*.38,9,[p.get_rid()])
	var hit=p.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y<.5: return ""
	if hit.collider.get_meta("forecourt_water",false): return "water"
	if c.map_kind=="intake": return "tile"
	if hit.position.y-c.ORIGIN.y< -1.5: return "vault"
	if not is_instance_valid(c.map) or not c.map.is_ancestor_of(hit.collider): return "tile"
	var path=str(c.map.get_path_to(hit.collider)).to_lower()
	if "underground/" in path or "/shaft" in path: return "vault"
	if "/garage" in path or "hospital" in path or "/bath" in path: return "tile"
	if path.begins_with("buildings/"):
		# The visual A02 floors and stairs and the logical HouseA markers
		# are siblings. Read the authored volumes, not a mesh's parent name.
		if c.Layout.active(c):
			for house in c.Layout.HOUSES:
				if c.Layout.contains_home(c,at+Vector3.UP*.08,house):
					return "tile" if c.Layout.in_bathroom(c,at,house) else "board"
		return "tile"
	if (pavement(c,at) or "paving" in path or "sidewalk" in path or "walkway" in path or "/roads/" in path
			or "servicemaintenancewell" in path or "gate" in path):
		var shower=c.neighborhood_environment.weather
		if is_instance_valid(shower) and shower.outside(at) and (shower.forecast().y>.54 or shower.rain>.25): return "water"
		return "tarmac"
	if path.begins_with("ground/") or "garden" in path: return "soil"
	return "tile"

func choose(p,c) -> String:
	var kind=surface(p,c)
	if kind.is_empty(): return ""
	var n=rng.randi_range(0,3) if last_variant<0 else (last_variant+rng.randi_range(1,3))%4
	recent=kind; last_variant=n; contacts+=1
	return PREFIX+kind+"_"+str(n)

# Advance by travel, not key-down time. A sliding packet, a teleport or
# running against a jamb is not a row of boot prints.
func tread(distance: float,crouching: bool,fast: bool) -> bool:
	if not is_finite(distance) or distance>1.1:
		phase=.32
		return false
	if distance<.001: return false
	var stride=1.22 if crouching else (1.67 if fast else 1.48)
	phase+=distance/stride
	if phase<1.: return false
	phase-=1.
	return true

func local(p,c,distance: float,drop: float,running: bool):
	if c.paused or c.failure or not p.grounded: return
	var landing=drop< -3.75
	if landing: phase=0.
	elif not tread(distance,p.crouching,running): return
	var cue=choose(p,c)
	if cue.is_empty(): return
	# The delayed visitor copies this take at its original pitch.
	var db=-33. if p.crouching else (-20.5 if running else -23.)
	c.game.sound.effect(cue,db+4. if landing else db)
	var story=c.public.get("five_day",{})
	if (story.get("event","")=="D2-03" and not story.done.has("register")) or (story.get("event","")=="D2-02" and story.done.has("latch")):
		c.five_day.laundry.stride.footfall(p,float(c.public.total_time),cue)

func peer(p,c):
	var at=p.global_position
	var distance=Vector2(at.x-last_at.x,at.z-last_at.z).length()
	last_at=at
	if not p.grounded or p.lift_riding or p.hidden or p.captured or p.traversing or p.downed or not p.visible or c.paused or c.failure or p.position.distance_squared_to(p.target_pos)>9.:
		phase=.32
		return
	if not is_instance_valid(c.game.local_player): return
	var origin=Listener.spatial_origin(c.game.local_player)
	if origin.distance_squared_to(at)>256.: return
	var fast=p.avatar.locomotion=="run"
	if not tread(distance,p.crouching,fast): return
	var cue=choose(p,c)
	if cue.is_empty(): return
	var db=-34. if p.crouching else (-19. if fast else -23.)
	if not c.game.clear_line(at+Vector3.UP,origin): db-=9.
	c.game.sound.spatial(cue,at+Vector3.UP*.08,db)
