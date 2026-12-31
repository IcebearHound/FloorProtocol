extends RefCounted
## A and W: real switchbacks in two identical concrete wells. The next
## landing may be the same one again. Neither walking nor time frees it.
const Walk=preload("res://scripts/campaign/safe07_walk.gd")
const L=preload("res://scripts/campaign/safe07_levels.gd")
const Cues=preload("res://scripts/campaign/safe07_imprints.gd")
const Seam=preload("res://scripts/campaign/safe07_seam.gd")
const Water=preload("res://scripts/campaign/safe07_relief.gd")
const Flow=preload("res://scripts/campaign/safe07_backflow.gd")
const SILL=Vector3(0.,-4.73,-25.624)
const Avatar=preload("res://scripts/staff_avatar.gd")
var flows=[]
var twin
var manifold=Water.new()

func fit(map: Node3D,world):
	var field=Flow.eddies()
	for id in 2:
		var well=L.WELLS[id]
		var riser=Node3D.new()
		riser.name="WaterPan"+L.LETTERS[id]
		riser.position=L.corner(well,2.358,-L.HALF,.135)
		map.get_node("Staircases").add_child(riser)
		world.depth.risers[id]=riser
		var flow=Flow.new()
		flow.fit(riser,id,field)
		flows.append(flow)
	manifold.mount(map,world)

static func leg(at: Vector3) -> int:
	return L.flight(at).get("tag",-1)

static func entry(p,id: int) -> bool:
	# Cross a whole tread, not a floor-number boundary; a person on
	# the second descent below us shares X and Z but not our water.
	var uv=L.local(L.WELLS[id],p.position)
	if uv.x<.2 or uv.y<L.MID or uv.y>L.EDGE-.84: return false
	var y=p.position.y+L.drop(uv)
	return y>-.43 and y<1.37 and p.velocity.z<-.025

func landing(game,p,b: Dictionary,id: int):
	var at=p.position
	var w=b.water
	var uv=L.local(L.WELLS[id],at)
	if uv.y>L.MID+.025 and uv.y<L.EDGE-.025: return
	var index=roundi(Walk.phase(id,at))
	if absf(at.y+index*L.HALF)>.28: return
	if not w.has("landings"): w["landings"]={}
	if w.landings.get(p.peer_id,1)==index: return
	w.landings[p.peer_id]=index
	w.count+=1
	var now=game.state.elapsed
	w["crossed"]=now
	if not b.has("folded"):
		b["folded"]=now
		game.log_event("水准复测",L.LETTERS[id]+" 梯  /  上行 −08.40，下行 −08.40。两块牌子写着同一个数。")
		game.notify_player(p.peer_id,"又是这扇门。回头看，水正沿着台阶往上爬。",3.7)
	elif w.count==3:
		game.notify_player(p.peer_id,"阀箱上钉着检修图。哪一根管子在倒灌？",4.1)

func tick(game):
	var s=game.state
	var b=s.imprints
	Seam.clear(b,game)
	for p in game.players.values():
		if not Seam.member(game,p): continue
		var id=Walk.lane(s,p)
		if id<0: id=leg(p.position)
		if id!=0 and id!=1: continue
		if not b.has("water") and not b.has("extra") and (not p.focus_blocked or p.monitor):
			if entry(p,id) and s.elapsed>=b.get("until",.0) and Cues.calm(s,p):
				b["flight"]=id
				Water.open(b,s.seed,id,s.elapsed)
				Cues.enter(s,p,"extra",4.29)
		if Water.engaged(b) and id==b.water.leg and (Walk.lane(s,p)==id or Walk.common(id,p.position)):
			Walk.enter(s,p,id)
			p.safe_until=maxf(p.safe_until,s.elapsed+2.13)
			landing(game,p,b,id)
	if s.get("elevator_called",false) or s.elapsed<b.get("until",.0): return
	for p in game.players.values():
		if not Cues.awake(s,p): continue
		if b.has("ahead") or p.focus_blocked: continue
		# The fire screen is one continuous two-storey pane. Meet the
		# visitor in the other well exactly at the turn of the stairs.
		var at=p.position
		var i=leg(at)
		if i not in [2,3] or absf(at.z-SILL.z)>2.31 or absf(at.x)>3.49: continue
		var eye=at+Vector3.UP*(1.04 if p.crouching else 1.64)
		var yaw=p.yaw if p.local else p.target_yaw
		var dir=Vector3(-sin(yaw)*cos(p.pitch),sin(p.pitch),-cos(yaw)*cos(p.pitch))
		if absf(eye.y-SILL.y)>1.04 or absf(eye.x)<.68 or dir.dot(eye.direction_to(SILL))<.682: continue
		if not Cues.calm(s,p): continue
		b["other"]=3 if i==2 else 2
		b["owner"]=p.avatar.appearance
		b["ascending"]=i==2
		Cues.enter(s,p,"ahead",4.7)
		game.log_event("防火玻璃","C / D  另一跑的脚步先到了平台。")
		return

func display(game,_depth):
	var b=game.state.get("imprints",{})
	var now=game.state.elapsed
	manifold.display(game)
	for flow in flows: flow.display(now,b.get("water",{}))
	if b.has("extra") and b.get("flight",-1) in [0,1]:
		var sound=game.world.imprint
		var id=b.flight
		var at=manifold.banks[id].sheet.global_position+Vector3.UP*1.1
		var foot=L.corner(L.WELLS[id],-1.484,-L.RISE+L.HALF/6.+Flow.CHANNEL_DEPTH,L.EDGE-L.RUN/6.)
		sound.play(game,b.extra+.34,"lung_wash",foot,-8.)
		sound.play(game,b.extra,"case_clasp",at,-7.)
		sound.play(game,b.extra+.427,"step_wet",at-Vector3.UP,-6.)
		sound.play(game,b.extra+1.217,"desk_knock",at,-9.)
		var state=b.get("water",{})
		# Each barred door gives back the last footfall, followed by a
		# single answering knock on the side of the original platform.
		var p=Walk.viewer(game)
		if is_instance_valid(p) and Walk.lane(game.state,p)==id and state.has("crossed"):
			var landing_no=state.get("landings",{}).get(p.peer_id,1)
			var behind=L.corner(L.WELLS[id],-.22,-landing_no*L.HALF+1.32,8.872 if landing_no%2==0 else .103)
			sound.play(game,state.crossed+.34,"step_wet",behind,-8.)
			sound.play(game,state.crossed+.89,"door_knock",behind+(Vector3.UP if landing_no>1 else Vector3.DOWN),-6.)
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
	var r=L.WELLS[b.other]
	var side=-1. if b.ascending else 1.
	var enter=1.-smoothstep(.0,1.13,t)
	var cross=smoothstep(1.97,3.28,t)
	var leave=smoothstep(3.28,4.47,t)
	var uv=Vector2(side*1.48*(1.-2.*cross),2.172+1.917*enter+3.147*leave)
	twin.position=L.corner(r,uv.x,L.datum(2)-L.drop(uv),uv.y)
	# Staff avatars face local +Z. Approach the pane looking north;
	# pause facing the witness before crossing to the opposite flight.
	var look=PI*.5*side
	var yaw=lerp_angle(PI,look,smoothstep(.68,1.15,t))
	yaw=lerp_angle(yaw,-look,smoothstep(1.91,2.39,t))
	twin.rotation.y=lerp_angle(yaw,.0,smoothstep(3.09,3.56,t))
	twin.moving=t<1.12 or t>1.98
	twin.show()
	var audio=game.world.imprint
	for dt in [.04,.46,.89,2.07,2.46,2.85,3.24,3.63,4.02]:
		audio.play(game,b.ahead+dt,"step_wet",twin.position,-9.)
	audio.play(game,b.ahead+1.37,"desk_knock",SILL,-4.)
