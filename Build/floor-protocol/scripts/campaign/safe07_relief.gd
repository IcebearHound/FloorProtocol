extends RefCounted
## A and W are connected to the same riser. Only the panel on the
## offending landing is energised. The wet branch is chosen once per
## shift, not on each return or when the current operator disconnects.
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

static func open(b: Dictionary,seed_value: int,leg: int,clock: float):
	var high=posmod(seed_value,3)
	var low=posmod(high+1+(absi(floori(seed_value/3.))%2),3)
	b["water"]={"leg":leg,"high":high,"empty":low,"at":clock,"count":0,"stage":0}

static func engaged(b: Dictionary) -> bool:
	return b.has("water") and not b.water.has("restored")

static func inside(b: Dictionary,pos: Vector3) -> bool:
	return engaged(b) and L.flight(Vector2(pos.x,pos.z)).get("tag",-1)==b.water.leg

func mount(map: Node3D,world):
	var fill=Water.lens(Water.COLUMN)
	var air=Water.lens(Water.BUBBLE)
	var sphere=Water.drop()
	var column=CylinderMesh.new()
	column.height=1.; column.top_radius=.051; column.bottom_radius=.051; column.radial_segments=32
	for i in 2:
		var run=L.RETURNS[0] if i==0 else L.STRAIGHTS[0]
		var at=L.corner(run,L.DEPTH-.093,-L.HALF,0.) if i==0 else L.corner(run,run.first+L.RUN+run.mid*.5,-L.HALF,-run.span+.093)
		var panel=world.checkpoint.stock.piece("check_relief",map.get_node("Staircases"),at)
		panel.rotation.y=-PI*.5 if i==0 else 0.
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
			var size=Vector3(.179,.329,.323) if i==0 else Vector3(.323,.329,.179)
			world.target(key,probe,"回水阀 "+ORDINAL[k]+" · 保压",size)
			world.targets[key]["reach"]=REACH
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
	if not inside(book,p.position) or id.x!=book.water.leg or p.focus_blocked or p.station_latched or p.monitor or p.downed:
		p.hold_progress=.0
		return true
	var w=book.water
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
		for member in game.players.values():
			if book.get("walks",{}).get(member.peer_id,-1)==id.x or L.flight(Vector2(member.position.x,member.position.z)).get("tag",-1)==id.x:
				member.safe_until=maxf(member.safe_until,s.elapsed+5.)
				game.notify_player(member.peer_id,"三根管子齐平了。水顺着台阶退下去了。",3.8)
		book["until"]=maxf(book.get("until",.0),s.elapsed+3.4)
		game.log_event("回水联锁","水准点回到 −08.40 米。交接单在这一段多记了 %d 级台阶。"%(12*w.count))
	else:
		w.stage=0
		w.erase("stilled")
		w["recoil"]=s.elapsed
		game.notify_player(p.peer_id,"阀门弹回去了。看玻璃管和上面的检修图。",3.4)
	return true

func display(game):
	var s=game.state
	var w=s.get("imprints",{}).get("water",{})
	var t=float(s.elapsed)
	for i in banks.size():
		var bank=banks[i]
		var in_use=w.get("leg",-1)==i
		var active=in_use and not w.has("restored")
		var thump=t-w.get("touch",-INF)
		bank.light.light_energy=.31 if not active else .694+.088*sin(t*2.71)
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
			for member in game.players.values():
				if active and member.hold_key==branch.key:
					travel=maxf(travel,smoothstep(.0,HOLD,member.hold_progress)*2.689)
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
