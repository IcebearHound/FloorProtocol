extends RefCounted
## The landing happens twice. A body can only transfer to the conjugate
## point on the open run. Everything else (height, gait and encounter
## protection) is ordinary host state. Witnesses never run a local warp.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const Cues=preload("res://scripts/campaign/safe07_imprints.gd")
const Guard=preload("res://scripts/player_motion_guard.gd")
const Stair=preload("res://scripts/campaign/safe07_stairs.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const MID=.213
const PERIOD=1.673
const SILL=Vector3(.5,-4.69,-43.94)
const Avatar=preload("res://scripts/staff_avatar.gd")
var wet: MeshInstance3D
var bead: MeshInstance3D
var twin
var current_plate=-1
var levels={}
var last_drip=-INF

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
	if game.phase!="playing" or not is_instance_valid(game.local_player): return 0.
	var book=game.state.get("imprints",{})
	if not book.has("extra") or book.get("crossing",0)!=game.local_player.peer_id: return 0.
	if game.campaign.active or game.subway.active(): return 0.
	var t=game.state.elapsed-book.extra
	return smoothstep(.012,.162,t)-smoothstep(.275,.483,t)

static func align(s: Dictionary,p,packet: Dictionary):
	var b=s.get("imprints",{})
	if not b.has("folded") or b.get("crossing",0)!=p.peer_id: return
	if packet.get("revision",-1)!=b.get("revision",-2) or s.elapsed-b.folded>1.75: return
	p.yaw=packet.yaw; p.target_yaw=p.yaw
	p.face_yaw(p.yaw)
	if p.camera: p.camera.rotation=Vector3(p.pitch,0.,0.)
	p.reset_physics_interpolation()

static func clear_passage(s: Dictionary,p) -> bool:
	return Cues.awake(s,p) and p.grounded and not (p.dev_flying or p.dev_noclip or p.focus_blocked or p.task_hold)

static func descending(p) -> int:
	var at=p.position
	if absf(at.y-L.height(at.x,at.z))>.18: return -1
	# Measure beyond the midpoint before handing the runner back to
	# the first leg. No trigger on ascent or an idle player on the turn.
	if Rect2(3.62,-19.91,1.484,2.102).has_point(Vector2(at.x,at.z)) and p.velocity.x<-.26: return 0
	if Rect2(-9.207,-23.26,1.556,2.52).has_point(Vector2(at.x,at.z)) and p.velocity.x>.26: return 1
	return -1

static func conjugate(at: Vector3,id: int) -> Vector3:
	if id==0:
		var r=L.RETURNS[0]
		at.x=2.*r.x+L.RUN-at.x
		at.z=2.*r.z-at.z
	else: at.x-=L.RUN+L.STRAIGHTS[0].mid
	return L.seated(at)+Vector3.UP*.063

static func fold(game,p,b: Dictionary):
	var s=game.state
	if not is_instance_valid(p) or not clear_passage(s,p) or not Cues.calm(s,p): return
	var at=p.position
	var run=L.flight(Vector2(at.x,at.z))
	var tag=b.flight
	if run.get("tag",-1)!=tag or absf(at.y-L.height(at.x,at.z))>.18: return
	if tag==0 and (at.z>run.z-.24 or at.x>run.x+L.RUN or p.velocity.x>.28): return
	if tag==1 and (at.x<run.x+run.first+L.RUN+run.mid or at.x>run.x+run.first+2.*L.RUN+run.mid or p.velocity.x<-.28): return
	var next=conjugate(at,tag)
	for other in game.players.values():
		if other!=p and not other.captured and other.position.distance_squared_to(next)<.89: return
	var query=p.motion_guard.motion_query(next,p,true)
	if not p.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): return
	var turn=PI if tag==0 else .0
	var velocity=p.velocity.rotated(Vector3.UP,turn)
	Guard.place(p,next,wrapf(p.yaw+turn,-PI,PI))
	p.face_yaw(p.yaw); p.velocity=velocity
	if p.local: p.camera.rotation=Vector3(p.pitch,0.,0.)
	p.position_revision+=1
	b["revision"]=p.position_revision
	b["folded"]=s.elapsed
	game.log_event("水准复测","中间平台  /  −08.40 → −10.50  /  下行多出十二级")

func tick(game):
	var s=game.state
	var b=s.imprints
	if b.has("extra") and not b.has("examined") and s.elapsed>=b.extra+MID:
		b["examined"]=true
		fold(game,game.players.get(b.crossing),b)
	if b.has("folded") and not b.has("reading") and s.elapsed>=b.folded+1.43:
		b["reading"]=true
		var p=game.players.get(b.get("crossing",0))
		if p and Cues.awake(s,p): game.notify_player(p.peer_id,"又是中间平台。水准点已经到 B2 了。",3.7)
	if s.get("elevator_called",false) or s.elapsed<b.get("until",.0): return
	for p in game.players.values():
		if not Cues.awake(s,p): continue
		if not b.has("extra") and clear_passage(s,p):
			var id=descending(p)
			if id>=0 and Cues.calm(s,p):
				b["flight"]=id; b["crossing"]=p.peer_id
				Cues.enter(s,p,"extra",4.29)
				return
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
	var active=int(b.get("flight",-1)) if b.has("folded") else -1
	if active!=current_plate:
		if current_plate>=0: Press.change(depth.datums[current_plate],"section",Stair.crop(3,1),.32)
		if active>=0: Press.change(depth.datums[active],"section",Stair.crop(3,2),.43)
		current_plate=active
	water(game,active==0)
	for id in [0,1]:
		var blink_t=now-b.get("extra",INF)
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
