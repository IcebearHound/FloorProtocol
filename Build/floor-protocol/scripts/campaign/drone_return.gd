extends RefCounted
## Only the host flies. Waypoints are disposable: a saved return is planned
## again from the actual pose after loading, never from the operator's phone.
const Power=preload("res://scripts/campaign/drone_power.gd")
const Dock=preload("res://scripts/campaign/drone_dock.gd")
const SAFE_ALTITUDE=20.
var paths={}

func clear(link,token: String):
	paths.erase(token)
	link.commands.erase(token)
	link.velocities.erase(token)
	link.turns.erase(token)
	link.impacts.erase(token)

func begin(link,token: String,row: Dictionary,phase: String):
	if link.impacts.has(token): link.impacts[token].settle(row)
	clear(link,token)
	row.phase=phase

func corridor(link,a: Vector3,b: Vector3) -> bool:
	var space=link.c.game.get_world_3d().direct_space_state
	var test=link.query(link.c.ORIGIN+a)
	test.motion=b-a
	if space.cast_motion(test)[0]<1.: return false
	test.transform.origin=link.c.ORIGIN+b; test.motion=Vector3.ZERO
	return space.intersect_shape(test,1).is_empty()

func plan(link,pos: Vector3,pad: Vector3) -> Array:
	var over=Vector3(pad.x,pos.y,pad.z)
	var length=pos.distance_to(over)
	if length<.05: return [pad]
	var high=maxf(pos.y,clampf(length+2.,3.5,SAFE_ALTITUDE))
	var final=Vector3(pad.x,high,pad.z)
	var above=Vector3(pos.x,high,pos.z)
	if corridor(link,pos,above) and corridor(link,above,final): return [above,final,pad]
	# If a canopy prevents climbing, first try the straight corridor under
	# it, then probe a small fixed fan. Never warp through a roof or a gate.
	if corridor(link,pos,over): return [over,pad]
	var heading=over-pos
	for radius in [1.6,4.5,8.]:
		for angle in [0,1,-1,2,-2,3,-3,4]:
			var side=pos+heading.normalized().rotated(Vector3.UP,angle*PI*.25)*radius
			if maxf(absf(side.x),absf(side.z))>190.: continue
			var up=Vector3(side.x,high,side.z)
			if corridor(link,pos,side) and corridor(link,side,up) and corridor(link,up,final):
				return [side,up,final,pad]
	return []

func tell(link,id,text: String):
	if id!=null and link.c.game.players.has(id): link.c.send_message(id,text,"activity")

func landed(link,token: String,row: Dictionary,id):
	var pad=Dock.touchdown(row.unit)
	var docked=link.point(row).distance_to(pad)<.29
	if docked:
		row.at=[pad.x,pad.y,pad.z]
		var powered=link.c.phone_power.chargers_powered(link.c.model.data)
		tell(link,id,"无人机已着陆 · 正在充电" if powered else "无人机已着陆 · 底座停电，接通住宅备用电源后自动充电")
	else:
		tell(link,id,"无人机已就地降落 · 可在手机里换电或回收")
	begin(link,token,row,"docked" if docked else "grounded")

func guide(link,token: String,row: Dictionary,dt: float,id):
	var pos=link.point(row)
	var pad=Dock.touchdown(row.unit)
	if row.phase=="return":
		if not paths.has(token): paths[token]=plan(link,pos,pad)
		var route=paths[token]
		while not route.is_empty() and pos.distance_to(route.front())<.025: route.pop_front()
		if route.is_empty():
			if pos.distance_to(pad)<.05: landed(link,token,row,id); return
			begin(link,token,row,"emergency")
			tell(link,id,"返航路线受阻 · 正在就地降落")
	if row.phase=="emergency":
		# Keep the craft and its parcel retrievable even if it runs flat.
		row.pitch=move_toward(row.pitch,-PI*.5,dt*1.6)
		link.slide(token,row,Vector3.DOWN*clampf(pos.y*1.7,1.,5.),dt)
		if pos.y-link.point(row).y<.0001: landed(link,token,row,id)
		return
	var route=paths[token]
	var final=route.size()==1
	var delta=route.front()-pos
	var gap=delta.length()
	var speed=minf(6. if final else 16.,sqrt(42.*gap))
	if final: speed=minf(speed,clampf(gap*1.8,.5,6.))
	if absf(delta.x)+absf(delta.z)>.1:
		row.yaw=wrapf(rotate_toward(row.yaw,atan2(-delta.x,-delta.z),dt*2.5),-PI,PI)
	row.pitch=move_toward(row.pitch,-PI*.5 if final else -.34,dt*1.6)
	var current=link.velocities.get(token,Vector3.ZERO).length()
	speed=move_toward(current,speed,dt*32.)
	var motion=delta.normalized()*minf(speed,gap/dt)
	link.slide(token,row,motion,dt)
	if link.point(row).distance_to(pos)<.0001:
		begin(link,token,row,"emergency")
		tell(link,id,"返航路线受阻 · 正在就地降落")

func advance(link,token: String,row: Dictionary,dt: float):
	var c=link.c
	if row.phase=="docked":
		if row.unit.charge<100.:
			row.unit.charge=minf(100.,float(row.unit.charge)+dt*Power.rate(c.phone_power,c.model.data))
		return
	if row.phase=="grounded" or dt<=0.: return
	var id=c.member_tokens.find_key(token)
	var old=float(row.unit.charge)
	var speed=link.velocities.get(token,Vector3.ZERO).length()
	row.unit.charge=maxf(0.,old-dt*Power.drain(speed,row.load!=""))
	if row.unit.charge<=Power.CRITICAL and row.phase!="emergency":
		begin(link,token,row,"emergency")
		tell(link,id,"无人机电量已到 3% · 正在紧急降落")
	elif row.phase=="manual":
		var contact=id!=null and c.game.players.has(id) and c.phone_power.carried(id) and c.phone_power.level_for(id)>0.
		if not contact or row.unit.charge<=Power.RETURN:
			begin(link,token,row,"return")
			tell(link,id,"遥控连接中断 · 无人机自动返航" if not contact else "无人机电量已到 10% · 自动返航")
		elif old>Power.WARNING and row.unit.charge<=Power.WARNING:
			tell(link,id,"无人机剩余 20% · 请返航或换电")
	if row.phase=="manual":
		link.move(token,row,dt)
		if link.velocities.get(token,Vector3.ZERO).y<0. and link.point(row).distance_to(Dock.touchdown(row.unit))<.22:
			landed(link,token,row,id)
	else: guide(link,token,row,dt,id)
