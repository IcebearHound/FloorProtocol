extends RefCounted
const PadMotion=preload("res://scripts/pad_motion.gd")
const Passage=preload("res://scripts/campaign/bridge_passage.gd")
## Shoulder crossing. The token is the shared intent, not proof of contact:
## the original two skinned hands still have to land and stay on the patient.
var owner: WeakRef

func _init(route):
	owner=weakref(route)

func near(p) -> bool:
	var r=owner.get_ref()
	if not is_instance_valid(p): return false
	var offset=p.global_position-r.e.c.ORIGIN-r.at
	return absf(offset.x)<4. and absf(offset.z)<1.4 and absf(offset.y)<.5

func available(helper,f: Dictionary) -> bool:
	var r=owner.get_ref(); var c=r.e.c
	if c.game.players.size()<2 or f.event!="E-01" or not f.done.has("steps"): return false
	var s=f.world.evacuation.route
	var patient=r.support_patient()
	if not s.support.is_empty() or helper==patient or not near(helper) or not near(patient): return false
	var token=r.e.identity(c.public,helper.peer_id)
	if token.is_empty() or token==s.cargo.holder or not r.live_player(helper) or not r.live_player(patient): return false
	if s.crossings.get(f.injury.token,0)==3: return false
	if c.game.players.size()==2 and not s.cargo.crossed and s.cargo.mode!="held": return false
	if s.cargo.holder==f.injury.token and patient.inventory.equipped!="evac_toolbox": return false
	# Come alongside, not behind. Both hands must reach the same side.
	var gap=helper.global_position-patient.global_position
	return absf(gap.z)>.24 and absf(gap.x)<.36 and gap.length()<.80

func partner(p):
	var r=owner.get_ref()
	if r==null or r.e==null: return null
	var c=r.e.c; var f=c.public.get("five_day",{})
	if f.get("event","")!="E-01" or c.game.players.size()<2: return null
	var helper=f.world.evacuation.route.support
	if helper.is_empty() or helper==f.injury.token: return null
	var token=r.e.identity(c.public,p.peer_id)
	if token!=helper and token!=f.injury.token: return null
	var other=helper if token==f.injury.token else f.injury.token
	for id in c.game.players:
		if r.e.identity(c.public,id)==other: return c.game.players[id]
	return null

func heading(p,mate) -> float:
	# Keep the original bodies facing along the planks / into the shoulder
	# even when either player looks down at the water or checks behind them.
	var r=owner.get_ref()
	if p==r.support_patient(): return -PI*.5
	return atan2(-.30,signf(mate.global_position.z-p.global_position.z))

func steer(p,mate,axis: float) -> Vector2:
	if is_zero_approx(axis): return Vector2.ZERO
	var r=owner.get_ref()
	var gap=p.global_position-mate.global_position
	var offset=p.global_position-r.e.c.ORIGIN-r.at
	# Give a leading foot a short stride, then wait. Never drag an idle
	# partner, including when the partner is still receiving the grip.
	var pace=1.-smoothstep(.09,.22,gap.x*signf(axis))
	var lateral=clampf((signf(gap.z)*.25-offset.z)*4.,-.55,.55)
	return Vector2(axis*pace,absf(axis)*lateral).limit_length(1.)

func instruction(p,s: Dictionary,token: String) -> String:
	var r=owner.get_ref(); var patient=r.support_patient()
	if p==patient:
		if not s.support.is_empty(): return "和同伴一起走"
		if r.e.c.game.players.size()==2 and s.cargo.mode=="held" and token!=s.cargo.holder: return "接过工具箱，腾出同伴的双手"
		return "等同伴扶稳，再迈步"
	if token==s.cargo.holder:
		return "把箱子交给伤者，腾手搀扶" if r.e.c.game.players.size()==2 else "提箱走到对岸"
	if not s.support.is_empty(): return "跟在同伴后面过桥"
	if not near(patient): return "等伤者到桥头"
	if r.carrying(r.e.c.public,patient.peer_id) and patient.inventory.equipped!="evac_toolbox": return "等同伴拿出工具箱"
	return "站到伤者身侧，扶住手臂"

func balance(s: Dictionary,token: String,x: float) -> String:
	if s.crossings.get(token,0)!=2: return ""
	if s.get("steady",{}).has(token): return "灯白了，往前走"
	if x>Passage.CENTRE: return "到桥心停步"
	if x< -Passage.CENTRE: return "退到桥心停步"
	return "别动，等灯变白"

func guide(p) -> Dictionary:
	var r=owner.get_ref(); var c=r.e.c; var f=c.public.five_day
	if not f.done.has("steps") or not near(p): return {}
	var s=f.world.evacuation.route; var token=r.e.identity(c.public,p.peer_id)
	var x=p.global_position.x-c.ORIGIN.x
	var beat=balance(s,token,x-r.at.x)
	var along=clampf(inverse_lerp(r.start.x,r.end.x,x),0.,1.)
	if c.game.players.size()==1:
		if not r.solo_rail(p): return {}
		var grip={"solo":true,"linked":r.gripping_rail(p),"axis":-PadMotion.forward(),"beat":beat}
		return {"id":"rail","source":"crossing","status":"active","event":"E-01","title":"扶栏过桥","progress":along,"crossing":grip}
	var mate=partner(p)
	var helper=token!=f.injury.token
	if mate==null:
		if helper and not beat.is_empty():
			return {"id":"walk","source":"crossing","status":"active","event":"E-01","title":beat,"progress":along,"crossing":{"solo":true,"free":true,"linked":true,"beat":beat}}
		if not available(p,f): return {}
		mate=r.support_patient()
	var linked=not s.support.is_empty()
	var mine=p.global_position-c.ORIGIN
	var theirs=mate.global_position-c.ORIGIN
	var axis=-PadMotion.forward()
	var ahead=(mine.x-theirs.x)*signf(axis)>.16
	var title="扶住伤者" if not linked else "等同伴跟上" if ahead else "并肩过桥"
	if linked and not beat.is_empty():
		title=beat
		if s.get("steady",{}).has(token) and not s.steady.has(r.e.identity(c.public,mate.peer_id)) and absf(mine.x-r.at.x)<.8:
			title="等同伴站稳"
	var hand={"helper":helper,"linked":linked,"mate":clampf(inverse_lerp(r.start.x,r.end.x,theirs.x),0.,1.),"axis":axis}
	return {"id":"cross","source":"crossing","status":"active","event":"E-01","title":title,"progress":along,"crossing":hand}
