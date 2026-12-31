extends RefCounted
## Public rooms of the ground station. Only the two dormitory doors have
## hand-operated latches. The other public thresholds have presence sensors.
const LIFT=Vector3(3.,0,-8.768)
const LOBBY=Vector3(3.,0,-7.5)
const SPAWN=Vector3(-.9,0,9.264)
const Sheet=preload("res://scripts/campaign/section_sheet.gd")
const Separation=preload("res://scripts/campaign/door_separation.gd")
const ROOMS=[Rect2(-30,-21,8,12),Rect2(-14,-21,8,12)]
const PUBLIC=[
	Rect2(-30,-21,24,15),Rect2(-6,-9,12,21),Rect2(-18,1.5,12,7.5),
	Rect2(6,1.5,24,7.5),Rect2(6,-6,24,7.5),Rect2(6,-9,24,3),
	Rect2(6,-21,15,12),Rect2(1.4,-11.97,3.2,3.)
]
const SOUTH=19
const NORTH=20
const WING=13
const SENSORS=[2,3,4,5,23,24,25,SOUTH,NORTH,WING]
const CAR=Vector3(0,0,-1.77)
var gates: Dictionary={}
var next_sample:=0.
var first:=true

static func safe_return(at: Vector3) -> Vector3:
	var xy=Vector2(at.x,at.z)
	# Never strand an old checkpoint behind the luggage grille or in staff
	# circulation. Door and furniture clearance is handled by ResidentialSpace.
	for bay in PUBLIC:
		if bay.has_point(xy): return at
	return SPAWN

static func pass_pose(map: Node3D) -> Transform3D:
	# Keep all eight hot wells, hands, the scale and the close-up in one
	# counter frame, even though that frame now looks west into the canteen.
	return map.marker("service").translated_local(Vector3.BACK*5.)

func setup(c):
	gates.clear()
	first=true; next_sample=0.
	for door in c.map.get_node("P/Doors").get_children():
		var number=int(door.get_meta("schedule"))
		if number not in SENSORS: continue
		var leaves=[]
		for leaf in door.get_children():
			if leaf is StaticBody3D:
				leaves.append([leaf,leaf.position,float(leaf.get_meta("slide")),float(leaf.get_meta("swing"))])
		gates[number]={"root":door,"leaves":leaves,"amount":0.,"goal":false,"linger":0.,"lens":Sheet.strike(door)}
	# Booting from a saved motion is never consent to passage. Restore
	# clinical progress first and reacquire the occupancy from real bodies.
	if c.game.authority:
		c.model.data.flags.erase("intake_sensors")
		c.model.data.flags.erase("intake_reverse")

func permits(c,id: int,door: int,z: float) -> bool:
	if c.public.stage!="intake": return true
	# Always allow the way back out, including after a late arrival.
	if door==WING: return z<0. or (c.public.flags.get("meal",false) and c.safe07.live_row(id).get("meal",false))
	if door==SOUTH: return z<0. or c.safe07.live_row(id).get("medical",false)
	return true

func sense(c,dt: float):
	var request={}
	var threshold={}
	var inside=0
	var preference=-1
	var nearest=INF
	for p in c.game.players.values():
		if p.hidden or p.captured or p.traversing: continue
		var pos=c.map.to_local(p.global_position)
		if absf(pos.x)<5.91 and pos.z<0. and pos.z> -6.:
			inside+=1
			var dist=minf(-pos.z,6.+pos.z)
			if dist<nearest and absf(pos.x)<1.94 and dist<2.39:
				preference=SOUTH if pos.z> -3. else NORTH
				nearest=dist
		for i in gates:
			var dr=gates[i]
			var q=dr.root.to_local(p.global_position)
			if absf(q.x)>.5*float(dr.root.get_meta("clear_width"))+.61: continue
			if absf(q.z)<.507: threshold[i]=true
			if absf(q.z)<absf(request.get(i,1.7)) and permits(c,p.peer_id,i,q.z): request[i]=q.z
	for i in gates:
		var dr=gates[i]
		dr.linger=.73 if request.has(i) else maxf(0.,dr.linger-dt)
		dr.goal=dr.linger>0. or (dr.amount>.01 and threshold.has(i))
	# Prefer the person inside the vestibule, not a queue leaning against
	# the opposite sensor. An occupied sill can never be closed on a player.
	if inside:
		for i in [SOUTH,NORTH]:
			gates[i].goal=i==preference or (gates[i].amount>.01 and threshold.has(i))
	elif gates[SOUTH].goal and gates[NORTH].goal:
		gates[NORTH if gates[SOUTH].amount>0 else SOUTH].goal=false
	if gates[SOUTH].amount>0.: gates[NORTH].goal=false
	if gates[NORTH].amount>0.: gates[SOUTH].goal=false
	# Latch the nearest visitor's side only at rest. Walking across the
	# threshold or a second visitor approaching must not flip moving leaves.
	var mask=0
	var flags=c.model.data.flags
	var previous=int(flags.get("intake_reverse",0))
	var reverse=previous
	for i in gates:
		var dr=gates[i]
		if not dr.goal: continue
		mask|=1<<i
		var swing=dr.leaves[0][3]
		if swing==0. or dr.amount>0.: continue
		if swing*request.get(i,0.)<0.: reverse|=1<<i
		else: reverse&=~(1<<i)
	if int(flags.get("intake_sensors",0))!=mask or previous!=reverse:
		flags.intake_sensors=mask
		flags.intake_reverse=reverse
		c.model.data.revision+=1
		c.public=c.model.public_view()
		c.sync_state()

func update(c,delta: float):
	if gates.is_empty(): return
	next_sample-=delta
	if next_sample<=0. and c.game.authority:
		sense(c,.083-next_sample); next_sample=.083
	var flags=c.public.get("flags",{})
	var mask=int(flags.get("intake_sensors",0))
	var reverse=int(flags.get("intake_reverse",0))
	var p=c.game.local_player
	for i in gates:
		var dr=gates[i]
		var opening=(mask&(1<<i))!=0
		if i in [SOUTH,NORTH] and gates[NORTH if i==SOUTH else SOUTH].amount>0.:
			opening=false
		var amount=move_toward(dr.amount,1. if opening else 0.,delta*1.52)
		if amount!=dr.amount and not first and (dr.amount==0. or dr.amount==1.):
			c.game.sound.spatial("lift_drive" if i in [NORTH,SOUTH,WING] else "door",dr.root.global_position,-19.)
		var moved=amount!=dr.amount
		dr.amount=amount
		if is_instance_valid(p):
			var allowed=permits(c,p.peer_id,i,dr.root.to_local(p.global_position).z)
			Sheet.signal_lens(dr.lens,allowed,amount>.92,amount>0. and amount<1.)
		for leaf in dr.leaves:
			if leaf[2]!=0.:
				if moved: leaf[0].position=leaf[1]+Vector3.RIGHT*leaf[2]*smoothstep(0.,1.,amount)
			else:
				var angle=-leaf[3] if (reverse&(1<<i))!=0 else leaf[3]
				Separation.advance(c,leaf[0],angle if opening else 0.,delta)
	first=false
