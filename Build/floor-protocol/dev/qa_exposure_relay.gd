extends "res://dev/qa_custody_relay.gd"
## One real ENet guest, one host. A guest calls out during quiet hours; both
## sides must receive the same targets, independent clocks and retirements.
const Hunt=preload("res://scripts/exposure_hunt.gd")

func play_scene():
	p=game.local_player
	if not await wait_for(func():return game.state.elapsed>3. and game.players.size()==2,"two on the floor",30.): return
	var guest=game.players[game.players.keys().filter(func(id):return id!=1)[0]]
	var owner=game.players[1]
	if not await join_at("floor"): return
	if host:
		var s=game.state
		s.elapsed=ceilf((s.elapsed-53.)/72.)*72.+53.
		s.night_phase="calm"; s.phase_until=s.elapsed+90.; s.rules=["quiet"]; s.mimic_active=false
		game.director.automatic=true; game.monsters.automatic=true
		for m in s.monsters:
			m.mode="stun"; m.until=s.elapsed+90.
		for member in [owner,guest]:
			member.exposure=0.; member.safe_until=0.; member.hurt_until=s.elapsed+90.
		guest.exposure=82.
	else:
		if not await wait_for(func():return game.state.rules.has("quiet") and guest.exposure==82.,"quiet shift armed",8.): return
		game.request_action("say_quick","0")
	if not await wait_for(func():return Hunt.seconds(game.state,guest.peer_id)>0,"guest alarm replicated",8.): return
	check(guest.quiet_rule.cue=="喊话" and owner.quiet_rule.cue.is_empty() and owner.exposure==0.,"only the guest sees a red speech warning")
	var first=Hunt.find(game.state,guest.peer_id).duplicate()
	check(first.target==guest.peer_id and guest.exposure==100. and Hunt.find(game.state,1).is_empty(),"nearby host cannot take the guest mark")
	check((Hunt.seconds(game.state,p.peer_id)>0)==(not host),"only the guest has a countdown")
	await shot("guest")
	if not await join_at("guest"): return
	if host: game.violate(owner,100.,"QA",false)
	if not await wait_for(func():return Hunt.seconds(game.state,1)>0,"host alarm replicated",8.): return
	var second=Hunt.find(game.state,1)
	var old=Hunt.find(game.state,guest.peer_id)
	if not check(not old.is_empty() and first.serial==old.serial and old.pursuit_end==first.pursuit_end,"second crossing leaves guest clock alone"): return
	check(second.target==1 and second.home!=old.home and second.serial!=old.serial and not game.state.mimic_active,"two independent targets and actors")
	await shot("both")
	if not await join_at("both"): return
	if host: old.pursuit_end=game.state.elapsed
	if not await wait_for(func():return Hunt.find(game.state,guest.peer_id).is_empty(),"guest pursuer retired",6.): return
	await step(12)
	check(Hunt.seconds(game.state,1)>0 and Hunt.find(game.state,guest.peer_id).is_empty() and guest.exposure==100.,"remaining actor survives slot removal; no repeat at 100")
	await join_at("done")
