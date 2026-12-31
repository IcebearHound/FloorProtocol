extends RefCounted
## A live hit belongs to this body only. Nothing about a pending grab is
## serialised into a save, a public snapshot or a reconnect identity.
const Portrait=preload("res://scripts/campaign/impact_portrait.gd")
var left=0.
var shot: Portrait
var kind=""

func release():
	left=0.
	kind=""
	if is_instance_valid(shot):
		shot.hide()
		shot.queue_free()
	shot=null

func begin(p,hit: Dictionary):
	if left>0. or hit.is_empty(): return
	# The same grab packet carries a borrowed staff face or the large
	# reverse peephole of a stare encounter. Only the latter has a bezel.
	kind=Portrait.contact_style(hit.kind,str(hit.get("skin","")))
	left=Portrait.duration(kind)
	pin(p)
	# Keep the short restraint and remote motion correction. The hatch
	# already has a real attacker under the player's hands.
	if kind=="hatch": return
	if not p.local or DisplayServer.get_name()=="headless": return
	shot=Portrait.new()
	p.add_child(shot)
	shot.fit(kind,str(hit.get("skin","")))
	shot.advance(p.game,0.)

func pin(p):
	p.velocity.x=0.
	p.velocity.z=0.
	p.target_pos=p.position
	p.view_running=false
	p.turn_phase=1.
	p.task_hold=false
	p.hold_progress=0.
	p.badge=false
	p.remote_walk.reset()
	if not p.local:
		if p.game.authority and not p.traversing and not p.lift_riding:
			# Retire pre-contact motion datagrams. Correct only this guest's
			# capsule, not their view, nor the walking stream for other peers.
			var c=p.game.campaign
			p.motion_guard.travel_credit=0.
			if c.active:
				p.trail_revision+=1
				p.trail_accepted_at=-1.
				if c.ready_peers.has(p.peer_id):
					c._correct_trail.rpc_id(p.peer_id,c.session_clock_epoch,p.trail_revision,p.position)
			else:
				p.position_revision+=1
				p.last_safe=p.position
		return
	if p.advert.active:
		p.advert.unwind(p)
		p.advert.release()
	p.shoulder.unwind(p)
	p.shoulder.reset()
	if p.study.held or p.study.phase>0.: p.study.unwind(p)
	p.study.reset()
	p.pace.reset()
	p.free_look_presented=false
	p.consume_jump()

func tick(p,delta: float):
	if left<=0.: return
	left=maxf(0.,left-delta)
	if left<=0.:
		release()
	elif is_instance_valid(shot):
		shot.advance(p.game,shot.length-left)
