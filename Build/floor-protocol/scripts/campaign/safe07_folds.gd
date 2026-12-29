extends RefCounted
## Both ends return to the landing until the water is released. A body
## can only transfer to the conjugate point on the open run.
## Everything else (height, gait and encounter
## protection) is ordinary host state. Witnesses never run a local warp.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const Cues=preload("res://scripts/campaign/safe07_imprints.gd")
const Seam=preload("res://scripts/campaign/safe07_seam.gd")
const Water=preload("res://scripts/campaign/safe07_relief.gd")
const Stair=preload("res://scripts/campaign/safe07_stairs.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const MID=Seam.MID
const PERIOD=1.673
const SILL=Vector3(.5,-4.69,-43.94)
const Avatar=preload("res://scripts/staff_avatar.gd")
var wet: MeshInstance3D
var bead: MeshInstance3D
var twin
var current_plate=-1
var levels={}
var last_drip=-INF
var manifold=Water.new()

func fit(depth):
	for id in depth.lamps: levels[id]=depth.lamps[id].light_energy
	var surface=StandardMaterial3D.new()
	surface.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	surface.roughness=.056; surface.metallic_specular=.95
	surface.albedo_color=Color(.41,.49,.62,.63)
	surface.emission_enabled=true; surface.emission=Color("7083a9"); surface.emission_energy_multiplier=.23
	wet=MeshInstance3D.new()
	var disc=CylinderMesh.new()
	disc.height=.001; disc.top_radius=.1; disc.bottom_radius=.1; disc.radial_segments=22
	wet.mesh=disc; wet.material_override=surface
	wet.position=Vector3(-.115,.024,.353)
	wet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	depth.riser.add_child(wet)
	bead=MeshInstance3D.new()
	var droplet=SphereMesh.new(); droplet.height=.061; droplet.radius=.013
	droplet.radial_segments=10; droplet.rings=5
	bead.mesh=droplet; bead.material_override=surface
	bead.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	depth.riser.add_child(bead)

static func blink(game) -> float:
	return Seam.blink(game)

static func align(s: Dictionary,p,packet: Dictionary) -> bool:
	return Seam.align(s,p,packet)

static func leg(at: Vector3) -> int:
	return L.flight(Vector2(at.x,at.z)).get("tag",-1)

static func edge(at: Vector3,id: int) -> float:
	# Distance to the outside sill. Exclude the flat part of W.
	if id==0: return at.x-L.RETURNS[0].x
	var r=L.STRAIGHTS[0]
	var u=at.x-r.x-r.first
	return minf(u,2.*L.RUN+r.mid-u)

static func direction(at: Vector3,id: int) -> int:
	if id==0: return 1 if at.z<L.RETURNS[0].z else -1
	var r=L.STRAIGHTS[0]
	return 1 if at.x>r.x+r.first+L.RUN else -1

static func conjugate(at: Vector3,id: int,way:=1) -> Vector3:
	if id==0:
		var r=L.RETURNS[0]
		at.x=2.*r.x+L.RUN-clampf(at.x,r.x+.31,r.x+L.RUN-.31)
		at.z=2.*r.z-at.z
	else:
		var r=L.STRAIGHTS[0]
		var first=r.x+r.first
		var low=first+(L.RUN+r.mid if way>0 else .0)
		at.x=clampf(at.x,low+.31,low+L.RUN-.31)-way*(L.RUN+r.mid)
	return L.seated(at)+Vector3.UP*.063

static func fold(game,p,b: Dictionary,id: int,way: int):
	var next=conjugate(p.position,id,way)
	# Do not skip a seam if another visitor is standing in the reflected
	# lane. Offer actual free treads on the same leg before sharing space.
	if not Seam.free_landing(game,p,next):
		var r=L.RETURNS[0] if id==0 else L.STRAIGHTS[0]
		var center=r.z+(way*r.span*.5 if id==0 else .0)
		var fallback=next
		for dx in [.0,.65,-.65]:
			for dz in [.0,.69,-.69]:
				var test=L.ground(next.x+dx,center+dz)+Vector3.UP*.074
				if leg(test)!=id or direction(test,id)==way or edge(test,id)<.28 or edge(test,id)>3.37: continue
				if not Seam.free_landing(game,p,test): continue
				fallback=test
				break
			if fallback!=next: break
		# Players don't collide with each other. The landing centreline
		# remains a valid solution even in a completely full session.
		if fallback==next:
			fallback=next; fallback.z=center
		next=fallback
	Seam.relocate(game,p,next,id==0,true)
	var now=game.state.elapsed
	var w=b.water
	w.count+=1
	w["crossed"]=now
	if not b.has("folded"):
		b["folded"]=now
		game.log_event("水准复测","中间平台  /  −08.40 → −10.50  /  下行多出十二级")
		game.notify_player(p.peer_id,"又是这个平台。接水盘里的水正在往上滴。",3.7)
	elif w.count==3:
		game.notify_player(p.peer_id,"阀箱上钉着检修图。哪一根管子在倒灌？",4.1)

static func turns(game,p,b: Dictionary,id: int):
	var s=game.state
	p.safe_until=maxf(p.safe_until,s.elapsed+2.13)
	var at=p.position
	var span=edge(at,id)
	var way=direction(at,id)
	var outward=p.velocity.x*(way if id==1 else -1)
	var bounce=b.get("seams",{}).get(p.peer_id,{})
	if bounce.has("rev") or not bounce.get("iris",false): bounce={}
	if span>=3.12 or outward<-.02:
		if not bounce.is_empty(): b.seams.erase(p.peer_id)
		return
	if bounce.is_empty():
		if outward<=.0 and span>.39: return
		bounce=Seam.reserve(s,p,true)
	# The seam covers jumping, running backwards and very slow crouches
	# alike. Never rely on a single round timer or a one-frame Area signal.
	if s.elapsed-bounce.at>=MID or span<.75:
		fold(game,p,b,id,way)

func tick(game):
	var s=game.state
	var b=s.imprints
	Seam.clear(b,game)
	for p in game.players.values():
		if not Seam.member(game,p): continue
		var id=leg(p.position)
		if id!=0 and id!=1: continue
		if not b.has("water") and not b.has("extra") and (not p.focus_blocked or p.monitor):
			var d=edge(p.position,id)
			if d<3.12 and d>.0 and direction(p.position,id)==1 and p.velocity.x*(1 if id else -1)>.0 and s.elapsed>=b.get("until",.0) and Cues.calm(s,p):
				b["flight"]=id
				Water.open(b,s.seed,id,s.elapsed)
				Cues.enter(s,p,"extra",4.29)
		if Water.engaged(b) and id==b.water.leg: turns(game,p,b,id)
	if s.get("elevator_called",false) or s.elapsed<b.get("until",.0): return
	for p in game.players.values():
		if not Cues.awake(s,p): continue
		if b.has("ahead") or p.focus_blocked: continue
		# Sight through two panes can't use an ordinary ray against their
		# collision. Project both sightlines through the actual apertures.
		var at=p.position
		if absf(at.z-SILL.z)>1.83 or absf(at.x-SILL.x)>3.85: continue
		var eye=at+Vector3.UP*(1.04 if p.crouching else 1.64)
		var dir=Vector3(-sin(p.yaw)*cos(p.pitch),sin(p.pitch),-cos(p.yaw)*cos(p.pitch))
		var side=signf(eye.x-SILL.x)
		if absf(eye.y-SILL.y)>.95 or dir.dot(eye.direction_to(SILL))<.634: continue
		if absf(eye.x-SILL.x)<.78: continue
		var mark=eye.lerp(SILL,1.-.74/absf(eye.x-SILL.x))
		if absf(mark.z-SILL.z)>.81 or absf(mark.y-SILL.y)>.75: continue
		if not Cues.calm(s,p): continue
		b["other"]=3 if side<0 else 2
		b["owner"]=p.avatar.appearance
		b["ascending"]=at.z<SILL.z
		Cues.enter(s,p,"ahead",4.7)
		game.log_event("防火玻璃","C / D  另一跑的脚步先到了平台。")
		return

func water(game,backward: bool):
	var now=game.state.elapsed
	var phase=fposmod(now,PERIOD)
	var t=clampf(phase/.501,0.,1.)
	if backward: t=1.-t
	bead.position=Vector3(-.115,1.257-1.228*t*t,.353)
	bead.visible=phase<.501
	var ring=smoothstep(.46,1.31,phase)
	if backward: ring=1.-ring
	wet.scale=Vector3(.55+ring*.93,1.,.51+ring*.61)
	var sound=now-phase+(.091 if backward else .51)
	if sound>last_drip and now>=sound:
		last_drip=sound
		if game.local_player and game.local_player.position.distance_squared_to(bead.global_position)<96.:
			game.world.imprint.play(game,sound,"bed_drip",bead.global_position,-14.)
	elif last_drip>now+PERIOD: last_drip=-INF

func display(game,depth):
	var b=game.state.get("imprints",{})
	var now=game.state.elapsed
	manifold.display(game)
	var active=int(b.get("flight",-1)) if Water.engaged(b) else -1
	if active!=current_plate:
		if current_plate>=0: Press.change(depth.datums[current_plate],"section",Stair.crop(3,1),.32)
		if active>=0: Press.change(depth.datums[active],"section",Stair.crop(3,2),.43)
		current_plate=active
	water(game,active==0)
	for id in [0,1]:
		var blink_t=now-b.get("water",{}).get("crossed",b.get("extra",INF))
		var dark=smoothstep(.015,.129,blink_t)-smoothstep(.36,.854,blink_t) if b.get("flight",-1)==id else 0.
		depth.lamps[id].light_energy=levels[id]*(1.-dark*.95)
	if b.has("extra"):
		var sound=game.world.imprint
		var at=depth.datums[b.flight].global_position
		sound.play(game,b.extra,"case_clasp",at,-7.)
		sound.play(game,b.extra+.427,"step_wet",at-Vector3.UP,-6.)
		sound.play(game,b.extra+1.217,"desk_knock",at,-9.)
	mirror(game,b,now)

func mirror(game,b: Dictionary,now: float):
	var t=now-b.get("ahead",INF)
	if t<0. or t>4.47 or DisplayServer.get_name()=="headless":
		if is_instance_valid(twin): twin.hide()
		return
	if not is_instance_valid(twin):
		twin=Avatar.new(); twin.name="OtherLanding"; game.world.add_child(twin)
		twin.build(false,0,b.owner)
	elif twin.appearance!=b.owner: twin.change_appearance(b.owner)
	var r=L.RETURNS[1 if b.other==2 else 2]
	var side=-1. if b.ascending else 1.
	var head=clampf(t/1.14,0.,1.)
	var tail=clampf((t-1.99)/1.04,0.,1.)
	var leave=clampf((t-3.03)/1.37,0.,1.)
	var u=(1.-head-tail)*side
	var at=L.corner(r,4.29-3.13*leave,0.,u*r.span*.52)
	twin.position=L.seated(at)
	var yaw=PI if side>0 else 0.
	var look=PI*.5*r.sign
	yaw=lerp_angle(yaw,look,smoothstep(.68,1.15,t)-smoothstep(1.84,2.27,t))
	twin.rotation.y=lerp_angle(yaw,-look,smoothstep(2.58,3.12,t))
	twin.moving=t<1.12 or t>1.98
	twin.show()
	var audio=game.world.imprint
	for dt in [.04,.46,.89,2.07,2.46,2.85,3.24,3.63,4.02]:
		audio.play(game,b.ahead+dt,"step_wet",twin.position,-9.)
	audio.play(game,b.ahead+1.37,"desk_knock",SILL,-4.)
