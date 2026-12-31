extends RefCounted
## Shared fittings, personal readings. The host advances only the visitor's own valve.
const Walk=preload("res://scripts/campaign/safe07_walk.gd")
const L=preload("res://scripts/campaign/safe07_levels.gd")
const Hands=preload("res://scripts/campaign/physical_items.gd")
const HOLD=.66
const REACH=2.09
const PITCH=.379
const TAP="bleed_"
const ORDINAL=["Ⅰ","Ⅱ","Ⅲ"]
const Water=preload("res://scripts/campaign/safe07_water.gd")
const LIGHT=Color("fff1d1")
const CLEAR=Color("86c3ff")
const HOT=Color("ff5626")
var banks=[]
var indices={}

static func open(b: Dictionary,peer: int,seed_value: int,leg: int,upper: int,clock: float) -> Dictionary:
	var w=Walk.water(b,peer)
	if w.is_empty():
		var high=posmod(seed_value,3)
		var low=posmod(high+1+(absi(floori(seed_value/3.))%2),3)
		b["riser_serial"]=b.get("riser_serial",0)+1
		w={"serial":b.riser_serial,"high":high,"empty":low,"at":clock,"count":0,"stage":0}
		Walk.bind_water(b,peer,w)
	# A refuge retry can lead back via the other well. Keep the strokes,
	# but bind the return trip to the run the visitor actually took.
	w["leg"]=leg
	w["upper"]=upper
	w["landing"]=1
	return w

static func inside(s: Dictionary,p) -> bool:
	var id=Walk.lane(s,p)
	if id not in [Walk.MAIN,Walk.WEST]: return false
	var w=Walk.water(s.imprints,p.peer_id)
	return w.get("leg",-1)==id and not w.has("restored") and L.flight(p.position).get("tag",-1)==id and absf(p.position.y+L.HALF)<1.06

func mount(map: Node3D,world):
	var fill=Water.lens(Water.COLUMN)
	var air=Water.lens(Water.BUBBLE)
	var sphere=Water.drop()
	var column=CylinderMesh.new()
	column.height=1.; column.top_radius=.051; column.bottom_radius=.051; column.radial_segments=32
	for i in 2:
		var at=L.corner(L.WELLS[i],.0,-L.HALF,.203)
		var panel=world.checkpoint.stock.piece("check_relief",map.get_node("Staircases"),at)
		world.depth.notices.pin("valve",panel.transform*Vector3(0,2.229,.064),panel.basis.z)
		var lamp=OmniLight3D.new()
		lamp.position=Vector3(0,2.09,.442); lamp.omni_range=2.47
		lamp.light_color=Color("fff3de")
		lamp.distance_fade_enabled=true; lamp.distance_fade_begin=6.; lamp.distance_fade_length=4.
		panel.add_child(lamp)
		var valves=[]
		for k in 3:
			var anchor=Vector3((k-1)*PITCH,.982,.286)
			var key=TAP+str(i)+"_"+str(k)
			indices[key]=Vector2i(i,k)
			var probe=panel.transform*anchor
			var size=Vector3(.323,.329,.179)
			world.target(key,probe,"回水阀 "+ORDINAL[k]+" · 保压",size)
			world.targets[key]["reach"]=REACH
			world.targets[key].area.collision_layer|=preload("res://scripts/campaign/safe07_walk.gd").mask(i)
			world.targets[key]["front"]=panel.basis.z
			var wheel=world.checkpoint.stock.piece("check_handwheel",panel,anchor)
			var gauge=glass(panel,Vector3(anchor.x,1.206,.221),column,fill)
			var dot=flag(panel,Vector3(anchor.x,1.82,.203),Vector3(.123,.049,.018),LIGHT)
			var bubbles=[]
			for n in 3:
				var bubble=glass(panel,Vector3(anchor.x,1.232,.25),sphere,air)
				bubble.hide()
				bubbles.append(bubble)
			valves.append({"key":key,"gauge":gauge,"wheel":wheel,"fish":bubbles,"led":dot})
		banks.append({"sheet":panel,"valves":valves,"light":lamp})

static func glass(parent: Node3D,at: Vector3,mesh: Mesh,mat: Material) -> MeshInstance3D:
	var part=MeshInstance3D.new()
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.mesh=mesh; part.material_override=mat; part.position=at
	part.visibility_range_end=12.
	parent.add_child(part)
	return part

static func flag(parent: Node3D,at: Vector3,dims: Vector3,tint: Color) -> MeshInstance3D:
	var shape=BoxMesh.new(); shape.size=dims
	var mat=StandardMaterial3D.new()
	mat.albedo_color=tint; mat.roughness=.21
	mat.emission_enabled=true; mat.emission=tint
	return glass(parent,at,shape,mat)

func hold(game,p,key: String,delta: float) -> bool:
	if not indices.has(key): return false
	var s=game.state
	var book=s.get("imprints",{})
	var id=indices[key]
	if not inside(s,p) or Walk.lane(s,p)!=id.x or p.focus_blocked or p.station_latched or p.monitor or p.downed:
		p.hold_progress=.0
		return true
	var w=Walk.water(book,p.peer_id)
	if s.elapsed-w.get("touch",-INF)<.43 or not game._near(p,key,REACH) or not Hands.aimed(p,game.world.targets[key].area,REACH+.39):
		p.hold_progress=.0
		return true
	p.hold_progress+=delta
	if p.hold_progress<HOLD: return true
	p.station_latched=true; p.hold_progress=.0
	w["tap"]=id.y
	w["touch"]=s.elapsed
	if w.stage==0 and id.y==w.high:
		w.stage=1
		w["stilled"]=s.elapsed
		game.notify_player(p.peer_id,"倒灌停了。还有一根管子没水。",2.7)
	elif w.stage==1 and id.y==w.empty:
		w.stage=2
		w["restored"]=s.elapsed
		p.safe_until=maxf(p.safe_until,s.elapsed+5.)
		game.notify_player(p.peer_id,"三根管子齐平了。水顺着台阶退下去了。",3.8)
		var mark="−12.60" if w.upper==2 else "−08.40"
		game.log_event("回水联锁","水准点回到 %s 米。交接单在这一段多记了 %d 级台阶。"%[mark,L.TREADS*w.count])
	else:
		w.stage=0
		w.erase("stilled")
		w["recoil"]=s.elapsed
		game.notify_player(p.peer_id,"阀门弹回去了。看玻璃管和上面的检修图。",3.4)
	return true

func display(game,viewer,w: Dictionary):
	var s=game.state
	var t=float(s.elapsed)
	for i in banks.size():
		var bank=banks[i]
		var in_use=w.get("leg",-1)==i
		var active=in_use and not w.has("restored")
		var thump=t-w.get("touch",-INF)
		bank.light.light_energy=lerpf(.043,.31,game.world.display.feed) if not active else .694+.088*sin(t*2.71)
		var recoil=t-w.get("recoil",-INF)
		var settle=t-w.get("restored",-INF)
		for k in 3:
			var branch=bank.valves[k]
			var high=k==w.get("high",-1)
			var shut=high and active and w.stage==1
			var empty=k==w.get("empty",-1)
			var reverse=high and active and not shut
			var wave=sin(t*3.87+k)
			var len=.195
			if active:
				if empty: len=.001
				elif shut: len=.204+.184*(1.-smoothstep(0.,.57,thump))
				elif high: len=.386+wave*.017
			elif in_use and empty: len*=smoothstep(0.,.832,settle)
			branch.gauge.visible=len>.004
			branch.gauge.scale.y=maxf(.001,len)
			branch.gauge.position.y=1.206+.5*len
			var cap=branch.led.material_override
			cap.emission=HOT if active and recoil<.42 else CLEAR if shut or (in_use and not active) else LIGHT
			cap.emission_energy_multiplier=.13 if not in_use else 1.56 if shut or not active or recoil<.42 else .73
			var travel=.0
			if in_use and k==w.get("tap",-1):
				travel=(smoothstep(.0,.317,thump)-smoothstep(.374,.696,thump))*2.69
			if shut: travel=3.65*smoothstep(0.,.45,thump)
			if active and viewer.hold_key==branch.key:
				travel=maxf(travel,smoothstep(.0,HOLD,viewer.hold_progress)*2.689)
			branch.wheel.rotation.z=-travel
			for j in 3:
				var glint=branch.fish[j]
				glint.visible=reverse
				if reverse:
					var rise=fposmod(t*(.77+.102*j)+j*.34,1.)
					var width=(.014+.004*j)*(.76+.24*smoothstep(.0,.39,rise))
					glint.position.x=branch.gauge.position.x+.013*sin(j*4.7+rise*8.6)
					glint.position.y=1.222+(len-.032)*rise
					glint.scale=Vector3(width*1.16,width*(.88+.13*sin(rise*19.)),width)
			var status="按住 E 转动" if active else "已复位" if in_use else "保压"
			game.world.targets[branch.key].title="回水阀 "+ORDINAL[k]+" · "+status
		if not in_use: continue
		var sound=game.world.imprint
		var pos=bank.sheet.position+Vector3.UP*1.16
		if w.has("touch"): sound.play(game,w.touch,"switch",pos,-4.)
		if w.has("recoil"): sound.play(game,w.recoil+.272,"case_clasp",pos,-2.)
		if w.has("restored"):
			sound.play(game,w.restored+.217,"safe07_bleed",pos,-2.)
			sound.play(game,w.restored+1.384,"desk_knock",pos-Vector3.UP,-7.)
